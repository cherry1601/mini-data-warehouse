-- schema.sql: star schema for the Olist warehouse
-- Grain of fact_orders: one row per order item.

DROP TABLE IF EXISTS fact_orders;
DROP TABLE IF EXISTS dim_customer;
DROP TABLE IF EXISTS dim_product;
DROP TABLE IF EXISTS dim_seller;
DROP TABLE IF EXISTS dim_date;

-- ---------- Dimensions ----------
CREATE TABLE dim_customer (
    customer_key        INTEGER PRIMARY KEY,
    customer_id         VARCHAR NOT NULL,
    customer_unique_id  VARCHAR,
    city                VARCHAR,
    state               VARCHAR,
    zip_code_prefix     VARCHAR
);

INSERT INTO dim_customer
SELECT ROW_NUMBER() OVER (ORDER BY customer_id),
       customer_id, customer_unique_id, customer_city,
       customer_state, customer_zip_code_prefix
FROM read_parquet('data/clean/customers.parquet');

CREATE TABLE dim_product (
    product_key         INTEGER PRIMARY KEY,
    product_id          VARCHAR NOT NULL,
    category_pt         VARCHAR,
    category_en         VARCHAR,
    name_length         DOUBLE,
    description_length  DOUBLE,
    photos_qty          DOUBLE,
    weight_g            DOUBLE,
    length_cm           DOUBLE,
    height_cm           DOUBLE,
    width_cm            DOUBLE
);

INSERT INTO dim_product
SELECT ROW_NUMBER() OVER (ORDER BY product_id),
       product_id, product_category_name, product_category_name_english,
       product_name_length, product_description_length, product_photos_qty,
       product_weight_g, product_length_cm, product_height_cm, product_width_cm
FROM read_parquet('data/clean/products.parquet');

CREATE TABLE dim_seller (
    seller_key       INTEGER PRIMARY KEY,
    seller_id        VARCHAR NOT NULL,
    city             VARCHAR,
    state            VARCHAR,
    zip_code_prefix  VARCHAR
);

INSERT INTO dim_seller
SELECT ROW_NUMBER() OVER (ORDER BY seller_id),
       seller_id, seller_city, seller_state, seller_zip_code_prefix
FROM read_parquet('data/clean/sellers.parquet');

CREATE TABLE dim_date (
    date_key     INTEGER PRIMARY KEY,   -- e.g. 20180724
    full_date    DATE NOT NULL,
    year         INTEGER,
    quarter      INTEGER,
    month        INTEGER,
    month_name   VARCHAR,
    day          INTEGER,
    day_name     VARCHAR,
    is_weekend   BOOLEAN
);

INSERT INTO dim_date
SELECT CAST(strftime(d, '%Y%m%d') AS INTEGER),
       d,
       year(d), quarter(d), month(d), monthname(d),
       day(d), dayname(d),
       isodow(d) IN (6, 7)
FROM (SELECT CAST(range AS DATE) AS d
      FROM range(DATE '2016-01-01', DATE '2019-01-01', INTERVAL 1 DAY));

-- ---------- Fact ----------
CREATE TABLE fact_orders (
    order_id             VARCHAR NOT NULL,
    order_item_id        INTEGER NOT NULL,
    customer_key         INTEGER,
    product_key          INTEGER,
    seller_key           INTEGER,
    date_key             INTEGER,
    order_status         VARCHAR,
    price                DOUBLE,
    freight_value        DOUBLE,
    total_item_value     DOUBLE,
    review_score         INTEGER,
    delivery_days        INTEGER,
    delivery_delay_days  INTEGER,
    is_late              BOOLEAN
);

INSERT INTO fact_orders
WITH latest_review AS (
    -- some orders have several reviews; keep the most recent one
    SELECT order_id, review_score
    FROM read_parquet('data/clean/reviews.parquet')
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY order_id
        ORDER BY review_creation_date DESC, review_id
    ) = 1
)
SELECT oi.order_id,
       oi.order_item_id,
       c.customer_key,
       p.product_key,
       s.seller_key,
       CAST(strftime(o.order_purchase_timestamp, '%Y%m%d') AS INTEGER),
       o.order_status,
       oi.price,
       oi.freight_value,
       oi.total_item_value,
       r.review_score,
       o.delivery_days,
       o.delivery_delay_days,
       o.is_late
FROM read_parquet('data/clean/order_items.parquet') oi
JOIN read_parquet('data/clean/orders.parquet') o ON oi.order_id = o.order_id
JOIN dim_customer c ON o.customer_id = c.customer_id
JOIN dim_product  p ON oi.product_id = p.product_id
JOIN dim_seller   s ON oi.seller_id  = s.seller_id
LEFT JOIN latest_review r ON oi.order_id = r.order_id;