CREATE TABLE raw_sales
				(
					transaction_id	INT,
					sale_date DATE,
					sale_time TIME,
					customer_id	INT,
					gender VARCHAR(15),
					age INT,
					category VARCHAR(15),
					quantiy	INT,
					price_per_unit FLOAT,	
					cogs FLOAT,
					total_sale FLOAT

				);
-- after importing data set lets see the number of rows.
SELECT COUNT(*) FROM raw_sales
--we got 2000 rows
---- DATA EXPLORATION
--1- check for null values
SELECT * FROM raw_sales
WHERE 
	transaction_id IS NULL
	OR
	sale_date IS NULL
	OR
	sale_time IS NULL
	OR
	customer_id IS NULL
	OR
	gender IS NULL
	OR
	category IS NULL
	OR
	quantiy IS NULL
	OR
	price_per_unit IS NULL
	OR
	cogs IS NULL
	OR
	total_sale IS NULL;
-- for 3 rows we dont have quantity, price_per_unit, cogs and total_sale data, 
-- as we dont have quantity and price_per_unit, we can not insert total_sale value
-- if we had then we could have insrted data using this query.

UPDATE raw_sales
SET total_sale = quantiy * price_per_unit
WHERE total_sale IS NULL;

-- using this we have updated the total_sale columns aswell.
--as we dont have quantity and price_per_unit, we can not insert total_sale value, so we will delete the null values column
DELETE FROM raw_Sales
WHERE 
	transaction_id IS NULL
	OR
	sale_date IS NULL
	OR
	sale_time IS NULL
	OR
	customer_id IS NULL
	OR
	gender IS NULL
	OR
	category IS NULL
	OR
	quantiy IS NULL
	OR
	price_per_unit IS NULL
	OR
	cogs IS NULL
	OR
	total_sale IS NULL;

--NOW LETS DESIGN STAR SCHEMA
--1 - Date Dimendion
CREATE TABLE dim_date (
    date_id SERIAL PRIMARY KEY,
    full_date DATE,
    day INT,
    month INT,
    year INT,
    day_name VARCHAR(10),
    month_name VARCHAR(10)
);
-- inserting data into date dimension table
INSERT INTO dim_date (full_date, day, month, year, day_name, month_name)
SELECT DISTINCT
	sale_date,
	EXTRACT(DAY FROM sale_date),
	EXTRACT(MONTH FROM sale_date),
	EXTRACT(YEAR FROM sale_date),
	TO_CHAR(sale_date, 'Day'),
	TO_CHAR(sale_date, 'Month')
FROM raw_sales;

--create Customer Dimension Table

CREATE TABLE dim_customer (
	customer_id INT PRIMARY KEY,
	gender VARCHAR(15),
	age INT
);
-- INSERT DATA, HERE WE HAVE SAME VALUE OF CUSTOMER ID, TO PREVENT THIS AGGREGATION IS DONE.
INSERT INTO dim_customer (customer_id,
	gender,
	age)
SELECT DISTINCT
	customer_id,
	MAX(gender),
	MAX(age)
FROM raw_sales
GROUP BY customer_id
ON CONFLICT (customer_id) DO NOTHING;

-- CREATE PRODUCT DIMENSION
CREATE TABLE dim_product(
	product_id SERIAL PRIMARY KEY,
	category VARCHAR(50),
	price_per_unit FLOAT
);

INSERT INTO dim_product(
	category,
	price_per_unit
)
SELECT DISTINCT
	category,
	price_per_unit
FROM raw_sales;
select * from dim_product

-- now create fact table
CREATE TABLE fact_sales(
	 transaction_id INT PRIMARY KEY,
    date_id INT,
    customer_id INT,
    product_id INT,
    quantity INT,
    total_sale FLOAT,
    cogs FLOAT,

	FOREIGN KEY (date_id) REFERENCES dim_date(date_id),
    FOREIGN KEY (customer_id) REFERENCES dim_customer(customer_id),
    FOREIGN KEY (product_id) REFERENCES dim_product(product_id)
);

INSERT INTO fact_sales (
	transaction_id,
    date_id,
    customer_id,
    product_id,
    quantity,
    total_sale,
    cogs
)
SELECT
	r.transaction_id,
    d.date_id,
    r.customer_id,
    p.product_id,
    r.quantiy,
    r.total_sale,
    r.cogs
FROM raw_sales r
JOIN dim_date d 
    ON r.sale_date = d.full_date
JOIN dim_product p 
    ON r.category = p.category 
   AND r.price_per_unit = p.price_per_unit

ON CONFLICT (transaction_id)
DO NOTHING;

select * from fact_sales
SELECT COUNT(*) FROM raw_sales;
SELECT count(*) from fact_sales;

--- query for best selling category
SELECT 
	category,
	SUM(total_sale) AS total_sale
FROM fact_sales f
JOIN dim_product p
ON f.product_id = p.product_id
GROUP BY p.category
ORDER BY total_sale desc;

--query to find the monthly revenue

SELECT
	d.year,
	d.month,
	SUM(total_sale) AS total_sales
FROM fact_sales f
JOIN dim_date d
ON f.date_id = d.date_id
GROUP BY d.year, d.month
ORDER BY d.year, d.month;

-- which month has highest sales

SELECT
	d.month,
	SUM(total_Sale) AS total_sales
FROM fact_sales f
JOIN dim_date d
ON f.date_id = d.date_id
GROUP BY d.month
ORDER BY d.month desc;

--query for sales by gender
SELECT
	gender,
	SUM(total_sale) AS total_sales
FROM fact_sales f
JOIN dim_customer d
ON f.customer_id = d.customer_id
GROUP BY gender

-- ADVANCE SQL QUERIES

-- find categories with sales greater than average category sales
WITH category_sales AS (
	SELECT
		category,
		SUM(total_sale) AS total_sales
	FROM fact_sales f
	JOIN dim_product d
	ON f.product_id = d.product_id
	GROUP BY 1
)
SELECT *
FROM category_sales
WHERE total_sales >
(
	SELECT AVG(total_sales)
	FROM category_sales
);

-- SQL QUERY TO show each transaction with total category sales
SELECT
	p.category,
	f.transaction_id,
	f.total_sale,

	SUM(f.total_sale) OVER(PARTITION BY p.category)
	AS category_total_sales
FROM fact_sales f
JOIN dim_product p
ON f.product_id = p.product_id;

-- QUERY TO FIND OUT RANK CATEGORIES BASED ON SALES

SELECT
	p.category,
	SUM(total_sale) AS sales,

	RANK() OVER(ORDER BY SUM(total_sale) DESC) AS rank
FROM fact_sales f
JOIN dim_product p
ON f.product_id = p.product_id

GROUP BY 1;

--QUERY to calculate cumulative sales over time

SELECT
	d.full_date,
	SUM(total_sale) AS daily_sales,

	SUM(SUM(total_sale)) OVER( ORDER BY d.full_date)
	AS running_total
FROM fact_sales f
JOIN dim_date d
ON f.date_id = d.date_id

GROUP BY 1
ORDER BY 1;

-- sql query to calculate 3-day moving average sales.
SELECT
	d.full_date,
	SUM(f.total_sale) AS total_sales,

	AVG(SUM(f.total_sale)) OVER(
	ORDER BY d.full_date
	ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
	) AS moving_avg

FROM fact_sales f
JOIN dim_date d
ON f.date_id = d.date_id

GROUP BY d.full_date
ORDER BY d.full_date;

-- WRITE sql query to compare yearly sales growth
WITH yearly_sales AS
(
    SELECT
        d.year,
        SUM(f.total_sale) AS sales
    FROM fact_sales f
    JOIN dim_date d
    ON f.date_id = d.date_id
    GROUP BY d.year
),

sales_with_previous AS
(
    SELECT
        year,
        sales,
        LAG(sales) OVER(ORDER BY year) AS previous_year_sales
    FROM yearly_sales
)

SELECT
    year,
    sales,
    previous_year_sales,

   ROUND(
		(
        ((sales - previous_year_sales) * 100.0)
        / previ ous_year_sales
		):: NUMERIC,
        2
    ) AS yoy_growth_percent

FROM sales_with_previous;


-- sql query to find out first purchase month.- COHORT ANALYSIS
WITH customer_first_purchase AS
(
    SELECT
        customer_id,

        MIN(DATE_TRUNC('month', d.full_date))
        AS cohort_month

    FROM fact_sales f
    JOIN dim_date d
    ON f.date_id = d.date_id

    GROUP BY customer_id
),

customer_activity AS
(
    SELECT
        f.customer_id,

        DATE_TRUNC('month', d.full_date)
        AS activity_month

    FROM fact_sales f
    JOIN dim_date d
    ON f.date_id = d.date_id
)

SELECT
    cfp.cohort_month,
    ca.activity_month,

    COUNT(DISTINCT ca.customer_id)
    AS customers

FROM customer_first_purchase cfp

JOIN customer_activity ca
ON cfp.customer_id = ca.customer_id

GROUP BY
    cfp.cohort_month,
    ca.activity_month

ORDER BY
    cfp.cohort_month,
    ca.activity_month;

-- WRITE sql query fo top 3 products per category using ROW_NUMBER
SELECT *
FROM
(
	SELECT
		 p.category,
		 f.customer_id,
		 SUM(f.total_sale) AS sales,
	
		 ROW_NUMBER()
		 OVER(
			PARTITION BY p.category
			ORDER BY SUM(f.total_sale) DESC
		 ) AS rn
	
	FROM fact_sales f
	JOIN dim_product p
	ON f.product_id = p.product_id
	
	GROUP BY 1,2
)
WHERE rn <= 3
-- SQL QUERY FOR MONTHLY TREND
SELECT
    d.year,
    d.month,

    SUM(f.total_sale) AS sales,

    LAG(SUM(f.total_sale))
    OVER(
        ORDER BY d.year, d.month
    ) AS previous_month_sales

FROM fact_sales f
JOIN dim_date d
ON f.date_id = d.date_id

GROUP BY d.year, d.month

ORDER BY d.year, d.month;

-- SQL query for percentage contribution of each category
-
SELECT
    p.category,

    SUM(f.total_sale) AS sales,

    ROUND(
		(
        SUM(f.total_sale) * 100.0
        /
        SUM(SUM(f.total_sale)) OVER()
        )::NUMERIC,
		2
    ) AS contribution_percent

FROM fact_sales f
JOIN dim_product p
ON f.product_id = p.product_id

GROUP BY p.category;