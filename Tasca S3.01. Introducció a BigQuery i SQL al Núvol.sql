-- 1.1


CREATE SCHEMA IF NOT EXISTS `sprint3-analytics-aleixisern.sprint3_silver`
OPTIONS (
  location = 'EU'
);



-- 1.2

CREATE OR REPLACE EXTERNAL TABLE `sprint3-analytics-aleixisern.sprint3_bronze.transactions_raw`
OPTIONS (
  format = 'CSV',
  uris = ['gs://bootcamp-data-analytics-public/ERP/transactions.csv'],
  field_delimiter = ';',
  skip_leading_rows = 1
);


CREATE OR REPLACE EXTERNAL TABLE `sprint3-analytics-aleixisern.sprint3_bronze.american_users_raw`
OPTIONS (
  format = 'CSV',
  uris = ['gs://bootcamp-data-analytics-public/CRM/american_users.csv'],
  skip_leading_rows = 1
);


CREATE OR REPLACE EXTERNAL TABLE `sprint3-analytics-aleixisern.sprint3_bronze.european_users_raw`
OPTIONS (
  format = 'CSV',
  uris = ['gs://bootcamp-data-analytics-public/CRM/european_users.csv'],
  skip_leading_rows = 1
);


CREATE OR REPLACE EXTERNAL TABLE `sprint3-analytics-aleixisern.sprint3_bronze.credit_cards_raw`
OPTIONS (
  format = 'CSV',
  uris = ['gs://bootcamp-data-analytics-public/CRM/credit_cards.csv'],
  skip_leading_rows = 1
);


CREATE OR REPLACE EXTERNAL TABLE `sprint3-analytics-aleixisern.sprint3_bronze.companies_raw` (
  company_id STRING,
  company_name STRING,
  phone STRING,
  email STRING,
  country STRING,
  website STRING
)
OPTIONS (
  format = 'CSV',
  uris = ['gs://bootcamp-data-analytics-public/ERP/companies.csv'],
  skip_leading_rows = 1
);




-- 1.4

CREATE OR REPLACE TABLE `sprint3-analytics-aleixisern.sprint3_bronze.transactions_raw_native` AS
SELECT *
FROM `sprint3-analytics-aleixisern.sprint3_bronze.transactions_raw`;

SELECT id
FROM `sprint3-analytics-aleixisern.sprint3_bronze.transactions_raw_native`;


SELECT id
FROM `sprint3-analytics-aleixisern.sprint3_bronze.transactions_raw`;



SELECT id
FROM `sprint3-analytics-aleixisern.sprint3_bronze.transactions_raw`;



-- 1.5


SELECT
  DATE(PARSE_TIMESTAMP('%Y-%m-%d %H:%M:%S%Ez', CAST(timestamp AS STRING))) AS dia,
  ROUND(SUM(amount), 2) AS total_ingressos
FROM
  `sprint3-analytics-aleixisern.sprint3_bronze.transactions_raw_native`
WHERE
  EXTRACT(YEAR FROM PARSE_TIMESTAMP('%Y-%m-%d %H:%M:%S%Ez', CAST(timestamp AS STRING))) = 2021
  AND declined = 0
GROUP BY
  dia
ORDER BY
  total_ingressos DESC
LIMIT 5;


-- 1.6


SELECT
  c.company_name AS nom_companyia,
  c.country AS pais,
  DATE(PARSE_TIMESTAMP('%Y-%m-%d %H:%M:%S%Ez', CAST(t.timestamp AS STRING)))
    AS data_transaccio
FROM
  `sprint3-analytics-aleixisern.sprint3_bronze.transactions_raw_native` AS t
INNER JOIN
  `sprint3-analytics-aleixisern.sprint3_bronze.companies_raw` AS c
  ON t.business_id = c.company_id
WHERE
  t.amount BETWEEN 100 AND 200
  AND DATE(PARSE_TIMESTAMP('%Y-%m-%d %H:%M:%S%Ez', CAST(t.timestamp AS STRING)))
    IN (
      DATE '2015-04-29',
      DATE '2018-07-20',
      DATE '2024-03-13')
  AND t.declined = 0
ORDER BY
  data_transaccio ASC,
  nom_companyia ASC;



-- 2.1

CREATE OR REPLACE TABLE `sprint3-analytics-aleixisern.sprint3_silver.products_clean` AS
SELECT
  id AS product_id,
  product_name AS name,
  SAFE_CAST(REGEXP_REPLACE(CAST(price AS STRING), r'[^0-9.]', '') AS FLOAT64) AS price,
  colour,
  weight,
  SAFE_CAST(REGEXP_REPLACE(CAST(warehouse_id AS STRING), r'[^0-9]', '') AS INT64) AS warehouse_id
FROM
  `sprint3-analytics-aleixisern.sprint3_bronze.products_raw`;

  
  
  -- 2.2


CREATE OR REPLACE TABLE `sprint3-analytics-aleixisern.sprint3_silver.transactions_clean` AS
SELECT
  id AS transaction_id,
  card_id,
  business_id,
  SAFE_CAST(timestamp AS TIMESTAMP) AS timestamp,
  IFNULL(amount, 0) AS amount,
  declined,
  ARRAY(
    SELECT SAFE_CAST(TRIM(prod_id) AS INT64)
    FROM UNNEST(SPLIT(product_ids, ',')) AS prod_id
    WHERE SAFE_CAST(TRIM(prod_id) AS INT64) IS NOT NULL
  ) AS product_ids,
  user_id,
  SAFE_CAST(lat AS FLOAT64) AS lat,
  SAFE_CAST(longitude AS FLOAT64) AS longitude
FROM
  `sprint3-analytics-aleixisern.sprint3_bronze.transactions_raw_native`;
  
  
  -- 2.3
  
  CREATE OR REPLACE TABLE `sprint3-analytics-aleixisern.sprint3_silver.users_combined` AS
SELECT
  id AS user_id,
  name,
  surname,
  phone,
  email,
  birth_date,
  country,
  city,
  postal_code,
  address,
  'USA' AS origin
FROM
  `sprint3-analytics-aleixisern.sprint3_bronze.american_users_raw`
UNION ALL
SELECT
  id AS user_id,
  name,
  surname,
  phone,
  email,
  birth_date,
  country,
  city,
  postal_code,
  address,
  'Europe' AS origin
FROM
  `sprint3-analytics-aleixisern.sprint3_bronze.european_users_raw`;
  
  
  -- 2.4
  
  CREATE OR REPLACE TABLE `sprint3-analytics-aleixisern.sprint3_silver.companies_clean` AS
SELECT
  company_id,
  company_name,
  phone,
  email,
  country,
  website
FROM
  `sprint3-analytics-aleixisern.sprint3_bronze.companies_raw`;

CREATE OR REPLACE TABLE `sprint3-analytics-aleixisern.sprint3_silver.credit_cards_clean` AS
SELECT
  id AS card_id,
  * EXCEPT (id)
FROM
  `sprint3-analytics-aleixisern.sprint3_bronze.credit_cards_raw`;
  
  
  -- 3.1
  
  

CREATE OR REPLACE VIEW `sprint3-analytics-aleixisern.sprint3_gold.v_marketing_kpis` AS
SELECT
  c.company_name,
  c.phone,
  c.country,
  ROUND(AVG(t.amount), 2) AS avg_purchase,
  CASE
    WHEN AVG(t.amount) > 260 THEN 'Premium'
    ELSE 'Standard'
  END AS client_tier
FROM
  `sprint3-analytics-aleixisern.sprint3_silver.companies_clean` AS c
INNER JOIN
  `sprint3-analytics-aleixisern.sprint3_silver.transactions_clean` AS t
  ON c.company_id = t.business_id
WHERE
  t.declined = 0
GROUP BY
  c.company_id,
  c.company_name,
  c.phone,
  c.country;


SELECT *
FROM `sprint3-analytics-aleixisern.sprint3_gold.v_marketing_kpis`
ORDER BY
  client_tier ASC,     
  avg_purchase DESC;   



-- 3.2

CREATE OR REPLACE TABLE `sprint3-analytics-aleixisern.sprint3_gold.product_sales_ranking` AS
SELECT
  p.product_id,
  p.name,
  p.price,
  p.colour,
  COUNT(prod_id) AS total_sold
FROM
  `sprint3-analytics-aleixisern.sprint3_silver.products_clean` AS p
LEFT JOIN (
  SELECT
    prod_id
  FROM
    `sprint3-analytics-aleixisern.sprint3_silver.transactions_clean`,
    UNNEST(product_ids) AS prod_id
  WHERE
    declined = 0
) AS sales
  ON p.product_id = sales.prod_id
GROUP BY
  p.product_id,
  p.name,
  p.price,
  p.colour
ORDER BY
  total_sold DESC;








SELECT *
FROM `sprint3-analytics-aleixisern.sprint3_gold.product_sales_ranking`
ORDER BY total_sold DESC;





