-- Q1: Monthly revenue trend
SELECT d.year, d.month, ROUND(SUM(f.price), 2) AS revenue
FROM fact_orders f
JOIN dim_date d ON f.date_key = d.date_key
WHERE f.order_status NOT IN ('canceled', 'unavailable')
GROUP BY d.year, d.month
ORDER BY d.year, d.month;

-- Q2: Top 10 product categories by revenue
SELECT p.category_en, ROUND(SUM(f.price), 2) AS revenue, COUNT(*) AS items_sold
FROM fact_orders f
JOIN dim_product p ON f.product_key = p.product_key
WHERE f.order_status NOT IN ('canceled', 'unavailable')
GROUP BY p.category_en
ORDER BY revenue DESC
LIMIT 10;

-- Q3: Average delivery time by customer state (one row per order, delivered only)
WITH delivered_orders AS (
    SELECT DISTINCT order_id, customer_key, delivery_days
    FROM fact_orders
    WHERE order_status = 'delivered' AND delivery_days IS NOT NULL
)
SELECT c.state, ROUND(AVG(o.delivery_days), 1) AS avg_delivery_days, COUNT(*) AS orders
FROM delivered_orders o
JOIN dim_customer c ON o.customer_key = c.customer_key
GROUP BY c.state
ORDER BY avg_delivery_days DESC;

-- Q4: Repeat customers (customer_unique_id identifies a real person, customer_id changes per order)
WITH per_customer AS (
    SELECT c.customer_unique_id, COUNT(DISTINCT f.order_id) AS orders
    FROM fact_orders f
    JOIN dim_customer c ON f.customer_key = c.customer_key
    GROUP BY c.customer_unique_id
)
SELECT COUNT(*) AS customers,
       COUNT(*) FILTER (WHERE orders > 1) AS repeat_customers,
       ROUND(100.0 * COUNT(*) FILTER (WHERE orders > 1) / COUNT(*), 2) AS repeat_rate_pct
FROM per_customer;

-- Q5: Running total of revenue (window function)
WITH monthly AS (
    SELECT d.year, d.month, SUM(f.price) AS revenue
    FROM fact_orders f
    JOIN dim_date d ON f.date_key = d.date_key
    WHERE f.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY d.year, d.month
)
SELECT year, month,
       ROUND(revenue, 2) AS revenue,
       ROUND(SUM(revenue) OVER (ORDER BY year, month), 2) AS running_total
FROM monthly
ORDER BY year, month;

-- Q6: Top 3 sellers within each category (RANK)
WITH seller_revenue AS (
    SELECT p.category_en, s.seller_id, SUM(f.price) AS revenue
    FROM fact_orders f
    JOIN dim_product p ON f.product_key = p.product_key
    JOIN dim_seller s ON f.seller_key = s.seller_key
    WHERE f.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY p.category_en, s.seller_id
)
SELECT category_en, seller_id, ROUND(revenue, 2) AS revenue,
       RANK() OVER (PARTITION BY category_en ORDER BY revenue DESC) AS rank_in_category
FROM seller_revenue
QUALIFY rank_in_category <= 3
ORDER BY category_en, rank_in_category;

-- Q7: Month-over-month revenue growth (LAG)
WITH monthly AS (
    SELECT d.year, d.month, SUM(f.price) AS revenue
    FROM fact_orders f
    JOIN dim_date d ON f.date_key = d.date_key
    WHERE f.order_status NOT IN ('canceled', 'unavailable')
      AND d.year * 100 + d.month BETWEEN 201701 AND 201808
    GROUP BY d.year, d.month
)
SELECT year, month,
       ROUND(revenue, 2) AS revenue,
       ROUND(LAG(revenue) OVER (ORDER BY year, month), 2) AS previous_month,
       ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY year, month))
             / LAG(revenue) OVER (ORDER BY year, month), 1) AS mom_growth_pct
FROM monthly
ORDER BY year, month;

-- Q8: Late vs on-time deliveries and their review scores (CASE WHEN)
WITH delivered_orders AS (
    SELECT DISTINCT order_id, is_late, review_score
    FROM fact_orders
    WHERE order_status = 'delivered' AND delivery_days IS NOT NULL
)
SELECT CASE WHEN is_late THEN 'Late' ELSE 'On time' END AS delivery_status,
       COUNT(*) AS orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders,
       ROUND(AVG(review_score), 2) AS avg_review_score
FROM delivered_orders
GROUP BY 1
ORDER BY 1;