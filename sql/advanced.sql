--1. Calculate monthly revenue from delivered orders, using a CTE.
WITH monthly AS (
    SELECT DATE_TRUNC('month', o.order_purchase_timestamp)::date AS order_month,
           SUM(p.payment_value) AS revenue
    FROM orders o
    JOIN order_payments p ON p.order_id = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY order_month
)
SELECT order_month, ROUND(revenue::numeric, 2) AS revenue
FROM monthly
ORDER BY order_month;

--2. Addthe month-over-month growth percentage to query 1, using LAG().
WITH monthly AS (
    SELECT DATE_TRUNC('month', o.order_purchase_timestamp)::date AS order_month,
           SUM(p.payment_value) AS revenue
    FROM orders o
    JOIN order_payments p ON p.order_id = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY order_month
),
with_prev AS (
    SELECT order_month, revenue,
           LAG(revenue) OVER (ORDER BY order_month) AS prev_revenue
    FROM monthly
)
SELECT order_month,
       ROUND(revenue::numeric, 2) AS revenue,
       ROUND(((revenue - prev_revenue) * 100.0 / NULLIF(prev_revenue, 0))::numeric, 2) AS growth_pct
FROM with_prev
ORDER BY order_month;

--3. Find the top 3 product categories by sales in each year, using RANK() or ROW_NUMBER() with PARTITION BY.
WITH category_sales AS (
    SELECT EXTRACT(YEAR FROM o.order_purchase_timestamp)::int AS order_year,
           COALESCE(t.product_category_name_english,
                    p.product_category_name, 'unknown') AS category,
           SUM(oi.price) AS total_sales
    FROM order_items oi
    JOIN orders o ON o.order_id = oi.order_id
    JOIN products p ON p.product_id = oi.product_id
    LEFT JOIN product_category_name_translation t
           ON t.product_category_name = p.product_category_name
    WHERE o.order_status = 'delivered'
    GROUP BY order_year, category
),
ranked AS (
    SELECT *, RANK() OVER (PARTITION BY order_year ORDER BY total_sales DESC) AS sales_rank
    FROM category_sales
)
SELECT order_year, sales_rank, category, ROUND(total_sales::numeric, 2) AS total_sales
FROM ranked
WHERE sales_rank <= 3
ORDER BY order_year, sales_rank;

--4. Calculate a running total of revenue by month, using SUM() OVER (ORDER BY ...).
WITH monthly AS (
    SELECT DATE_TRUNC('month', o.order_purchase_timestamp)::date AS order_month,
           SUM(p.payment_value) AS revenue
    FROM orders o
    JOIN order_payments p ON p.order_id = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY order_month
)
SELECT order_month,
       ROUND(revenue::numeric, 2) AS revenue,
       ROUND(SUM(revenue) OVER (ORDER BY order_month)::numeric, 2) AS running_revenue
FROM monthly
ORDER BY order_month;

--5. Rank sellers by sales within each state and show the top 3 per state.
WITH seller_sales AS (
    SELECT s.seller_state, oi.seller_id, SUM(oi.price) AS total_sales
    FROM order_items oi
    JOIN orders o ON o.order_id = oi.order_id
    JOIN sellers s ON s.seller_id = oi.seller_id
    WHERE o.order_status = 'delivered'
    GROUP BY s.seller_state, oi.seller_id
),
ranked AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY seller_state ORDER BY total_sales DESC) AS state_rank
    FROM seller_sales
)
SELECT seller_state, state_rank, seller_id, ROUND(total_sales::numeric, 2) AS total_sales
FROM ranked
WHERE state_rank <= 3
ORDER BY seller_state, state_rank;

--6. Find each customer's order count and flag repeat customers. Use customer_unique_id, not customer_id.
WITH customer_orders AS (
    SELECT c.customer_unique_id, COUNT(o.order_id) AS order_count
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
)
SELECT CASE WHEN order_count > 1 THEN 'Repeat' ELSE 'One-time' END AS customer_type,
       COUNT(*) AS customers,
       ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_customers
FROM customer_orders
GROUP BY customer_type
ORDER BY customers DESC;

--7. Calculate the average delivery days (purchase to delivery) by customer state, then rank the states from slowest to fastest.
WITH delivery AS (
    SELECT c.customer_state,
           EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400 AS delivery_days
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
)
SELECT customer_state,
       COUNT(*) AS orders,
       ROUND(AVG(delivery_days)::numeric, 1) AS avg_delivery_days,
       RANK() OVER (ORDER BY AVG(delivery_days) DESC) AS slowest_rank
FROM delivery
GROUP BY customer_state
ORDER BY slowest_rank;

--8. Calculate the late delivery percentage by month, and the difference from the previous month.
WITH monthly AS (
    SELECT DATE_TRUNC('month', order_purchase_timestamp)::date AS order_month,
           COUNT(*) AS delivered_orders,
           COUNT(*) FILTER (
               WHERE order_delivered_customer_date > order_estimated_delivery_date
           ) AS late_orders
    FROM orders
    WHERE order_status = 'delivered'
      AND order_delivered_customer_date IS NOT NULL
    GROUP BY order_month
),
rates AS (
    SELECT *, late_orders * 100.0 / delivered_orders AS late_pct
    FROM monthly
)
SELECT order_month, delivered_orders, late_orders,
       ROUND(late_pct::numeric, 2) AS late_pct,
       ROUND((late_pct - LAG(late_pct) OVER (ORDER BY order_month))::numeric, 2) AS change_vs_prev_month
FROM rates
ORDER BY order_month;