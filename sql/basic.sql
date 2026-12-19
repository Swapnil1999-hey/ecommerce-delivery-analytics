-- 1. Orders by status
SELECT
	ORDER_STATUS,
	COUNT(*) AS TOTAL_ORDERS
FROM
	ORDERS
GROUP BY
	ORDER_STATUS
ORDER BY
	TOTAL_ORDERS DESC;

--2. total payment value of delivered orders
SELECT
	ROUND(SUM(P.PAYMENT_VALUE)::NUMERIC, 2) AS TOTAL_PAYMENT_VALUE
FROM
	ORDERS O
	JOIN ORDER_PAYMENTS P ON O.ORDER_ID = P.ORDER_ID
WHERE
	O.ORDER_STATUS = 'delivered';

--3. delivered orders in each month
SELECT
	DATE_TRUNC('month', ORDER_PURCHASE_TIMESTAMP)::DATE AS ORDER_MONTH,
	COUNT(*) AS DELIVERED_ORDERS
FROM
	ORDERS
WHERE
	ORDER_STATUS = 'delivered'
GROUP BY
	ORDER_MONTH
ORDER BY
	ORDER_MONTH;

--4. top 10 product category by item sales
SELECT
	COALESCE(
		T.PRODUCT_CATEGORY_NAME_ENGLISH,
		P.PRODUCT_CATEGORY_NAME,
		'unknown'
	) AS CATEGORY,
	ROUND(SUM(OI.PRICE)::NUMERIC, 2) AS TOTAL_SALES
FROM
	ORDER_ITEMS OI
	JOIN ORDERS O ON O.ORDER_ID = OI.ORDER_ID
	JOIN PRODUCTS P ON P.PRODUCT_ID = OI.PRODUCT_ID
	LEFT JOIN PRODUCT_CATEGORY_NAME_TRANSLATION T ON T.PRODUCT_CATEGORY_NAME = P.PRODUCT_CATEGORY_NAME
WHERE
	O.ORDER_STATUS = 'delivered'
GROUP BY
	CATEGORY
ORDER BY
	TOTAL_SALES DESC
LIMIT
	10;

--5. top 10 customer cities by number of orders
SELECT
	C.CUSTOMER_CITY,
	C.CUSTOMER_STATE,
	COUNT(O.ORDER_ID) AS TOTAL_ORDERS
FROM
	ORDERS O
	JOIN CUSTOMERS C ON C.CUSTOMER_ID = O.CUSTOMER_ID
GROUP BY
	C.CUSTOMER_CITY,
	C.CUSTOMER_STATE
ORDER BY
	TOTAL_ORDERS DESC
LIMIT
	10;

--6. average order value by customer state
WITH order_totals AS (
    SELECT order_id, SUM(payment_value) AS order_value
    FROM order_payments
    GROUP BY order_id
)
SELECT c.customer_state,
       COUNT(*) AS total_orders,
       ROUND(AVG(ot.order_value)::numeric, 2) AS avg_order_value
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
JOIN order_totals ot ON ot.order_id = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_state
ORDER BY avg_order_value DESC;

--7. number of payments and total value by payment type
SELECT payment_type,
       COUNT(*) AS total_payments,
       COUNT(DISTINCT order_id) AS orders_paid,
       ROUND(SUM(payment_value)::numeric, 2) AS total_value
FROM order_payments
GROUP BY payment_type
ORDER BY total_value DESC;

--8. top 10 sellers by sales
SELECT oi.seller_id,
       s.seller_city,
       s.seller_state,
       COUNT(DISTINCT oi.order_id) AS total_orders,
       ROUND(SUM(oi.price)::numeric, 2) AS total_sales
FROM order_items oi
JOIN orders o ON o.order_id = oi.order_id
JOIN sellers s ON s.seller_id = oi.seller_id
WHERE o.order_status = 'delivered'
GROUP BY oi.seller_id, s.seller_city, s.seller_state
ORDER BY total_sales DESC
LIMIT 10;

--9. average review score for each product category
WITH category_orders AS (
    SELECT DISTINCT oi.order_id,
           COALESCE(t.product_category_name_english,
                    p.product_category_name,
                    'unknown') AS category
    FROM order_items oi
    JOIN products p ON p.product_id = oi.product_id
    LEFT JOIN product_category_name_translation t
           ON t.product_category_name = p.product_category_name
)
SELECT co.category,
       COUNT(*) AS total_reviews,
       ROUND(AVG(r.review_score)::numeric, 2) AS avg_review_score
FROM category_orders co
JOIN order_reviews r ON r.order_id = co.order_id
GROUP BY co.category
HAVING COUNT(*) >= 100
ORDER BY avg_review_score DESC;

--10. percentage of delivered orders that arrived late
SELECT COUNT(*) AS delivered_orders,
       COUNT(*) FILTER (
           WHERE order_delivered_customer_date > order_estimated_delivery_date
       ) AS late_orders,
       ROUND(
           COUNT(*) FILTER (
               WHERE order_delivered_customer_date > order_estimated_delivery_date
           ) * 100.0 / COUNT(*), 2
       ) AS late_percentage
FROM orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL;