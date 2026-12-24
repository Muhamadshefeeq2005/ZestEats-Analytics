-- =====================================================================
-- ZestEats Food Delivery Analytics: SQL queries (MySQL 8.0)
-- Tables used: customer, restaurants, orders, deliveries
--
-- Conventions:
--   * Revenue metrics use DELIVERED orders only (cancelled, refunded and
--     pending orders never produced lasting revenue).
--   * Activity metrics (orders placed, discount usage) use ALL statuses.
--   * Restaurant revenue = subtotal (food value, before GST, delivery fee
--     and discount). Customer spend = total_amount (what the customer paid).
--   * Customers and restaurants are grouped by their ID, not by name,
--     because different rows can share a name.
-- =====================================================================

USE zets_eats;


-- ## Q1: How many customers does each city have?

SELECT
   city,
   COUNT(DISTINCT customer_id) AS customer_count
FROM customer
GROUP BY city
ORDER BY customer_count DESC;


-- ## Q2: Total, active and inactive restaurants per city

SELECT
   city,
   COUNT(DISTINCT restaurant_id) AS total_restaurants,
   SUM(CASE WHEN is_active = 1 THEN 1 ELSE 0 END) AS active_count,
   SUM(CASE WHEN is_active = 0 THEN 1 ELSE 0 END) AS inactive_count
FROM restaurants
GROUP BY city
ORDER BY total_restaurants DESC;


-- ## Q3: Order status breakdown (count and share of total)
-- Why delivered-only later: this shows how much data that filter excludes.

SELECT
    order_status,
    COUNT(DISTINCT order_id) AS order_count,
    ROUND(100.0 * COUNT(DISTINCT order_id)
          / SUM(COUNT(DISTINCT order_id)) OVER (), 2) AS pct_of_total
FROM orders
GROUP BY order_status
ORDER BY order_count DESC;

-- Interpretation for leadership:
-- "Only 60% of orders reach delivered status, with 20% cancelled and another
-- 10% refunded, so reported GMV overstates realized revenue by roughly
-- two-thirds, and leadership should treat order failure as a core
-- unit-economics problem rather than an operational footnote."


-- ## Q4: Customers with at least 3 orders
-- Choice: ALL order statuses, because the question is about orders PLACED.
-- Grouped by customer_id so customers who share a name stay separate.

SELECT
    c.full_name,
    c.city,
    c.customer_segment,
    COUNT(DISTINCT o.order_id) AS order_count
FROM customer c
INNER JOIN orders o ON c.customer_id = o.customer_id
GROUP BY c.customer_id, c.full_name, c.city, c.customer_segment
HAVING COUNT(DISTINCT o.order_id) >= 3
ORDER BY order_count DESC;


-- ## Q5: Revenue per restaurant (delivered orders only)
-- Revenue = subtotal (food value), consistent with the dashboard.
-- The status filter is in WHERE, so an INNER JOIN is the honest join here.

SELECT
   r.restaurant_name,
   r.city,
   r.cuisine_type,
   SUM(o.subtotal) AS total_revenue
FROM restaurants r
INNER JOIN orders o ON r.restaurant_id = o.restaurant_id
WHERE o.order_status = 'Delivered'
GROUP BY r.restaurant_id, r.restaurant_name, r.city, r.cuisine_type
ORDER BY total_revenue DESC;

-- Which cuisine earns the most?
SELECT
   r.cuisine_type,
   SUM(o.subtotal) AS cuisine_revenue
FROM restaurants r
INNER JOIN orders o ON r.restaurant_id = o.restaurant_id
WHERE o.order_status = 'Delivered'
GROUP BY r.cuisine_type
ORDER BY cuisine_revenue DESC;


-- ## Q6: Restaurants that have never received an order (any status)
-- Anti-join: LEFT JOIN keeps every restaurant, IS NULL keeps the unmatched.

SELECT
   r.restaurant_name,
   r.city,
   r.cuisine_type,
   r.opened_date AS joined_date
FROM restaurants r
LEFT JOIN orders o ON r.restaurant_id = o.restaurant_id
WHERE o.order_id IS NULL
ORDER BY r.opened_date;


-- ## Q7: Commission earned per city, ranked
-- Commission = subtotal * commission_rate, per order, delivered only.
-- City = the restaurant's city.

SELECT
   r.city,
   ROUND(SUM(o.subtotal * r.commission_rate), 2) AS commission_earned
FROM restaurants r
INNER JOIN orders o ON r.restaurant_id = o.restaurant_id
WHERE o.order_status = 'Delivered'
GROUP BY r.city
ORDER BY commission_earned DESC;


-- ## Q8: Monthly discount value and discount usage, with month-over-month change
-- Choice: ALL statuses, because a discount is applied when the order is placed.

WITH monthly AS (
    SELECT
        DATE_FORMAT(order_datetime, '%Y-%m') AS order_month,
        ROUND(SUM(COALESCE(discount_amount, 0)), 2) AS total_discount,
        ROUND(100.0 * COUNT(DISTINCT CASE WHEN discount_amount > 0 THEN order_id END)
              / COUNT(DISTINCT order_id), 2) AS discount_usage_pct
    FROM orders
    GROUP BY DATE_FORMAT(order_datetime, '%Y-%m')
)
SELECT
    order_month,
    total_discount,
    discount_usage_pct,
    ROUND(discount_usage_pct - LAG(discount_usage_pct) OVER (ORDER BY order_month), 2)
        AS pct_point_change
FROM monthly
ORDER BY order_month;


-- ## Q9: Peak ordering hours (delivered orders per hour of day)
-- Sorted by hour, not by count, so the full shape of the day is visible.

SELECT
    HOUR(order_datetime) AS order_hour,
    COUNT(DISTINCT order_id) AS order_count
FROM orders
WHERE order_status = 'Delivered'
GROUP BY HOUR(order_datetime)
ORDER BY order_hour ASC;


-- ## Q10: Restaurants whose average order value beats the platform average
-- The platform average is a scalar subquery: one number across all delivered
-- orders, at a different aggregation level than the per-restaurant average.

SELECT
    r.restaurant_name,
    ROUND(AVG(o.subtotal), 2) AS avg_order_value,
    (SELECT ROUND(AVG(subtotal), 2)
     FROM orders
     WHERE order_status = 'Delivered') AS platform_avg
FROM restaurants r
INNER JOIN orders o ON r.restaurant_id = o.restaurant_id
WHERE o.order_status = 'Delivered'
GROUP BY r.restaurant_id, r.restaurant_name
HAVING AVG(o.subtotal) > (SELECT AVG(subtotal)
                          FROM orders
                          WHERE order_status = 'Delivered')
ORDER BY avg_order_value DESC;


-- ## Q11: Cities slower than the platform average delivery time
-- City = the CUSTOMER's city (delivery speed is the customer's experience).
-- Delivery time = travel_time_minutes (pickup to drop-off).
-- Join chain: deliveries -> orders -> customer.

SELECT
    c.city,
    ROUND(AVG(d.travel_time_minutes), 2) AS city_avg,
    ROUND((SELECT AVG(d2.travel_time_minutes)
           FROM deliveries d2
           JOIN orders o2 ON d2.order_id = o2.order_id
           WHERE o2.order_status = 'Delivered'), 2) AS platform_avg,
    ROUND(AVG(d.travel_time_minutes)
          - (SELECT AVG(d2.travel_time_minutes)
             FROM deliveries d2
             JOIN orders o2 ON d2.order_id = o2.order_id
             WHERE o2.order_status = 'Delivered'), 2) AS minutes_above_benchmark
FROM deliveries d
JOIN orders o ON d.order_id = o.order_id
JOIN customer c ON c.customer_id = o.customer_id
WHERE o.order_status = 'Delivered'
GROUP BY c.city
HAVING AVG(d.travel_time_minutes) > (SELECT AVG(d2.travel_time_minutes)
                                     FROM deliveries d2
                                     JOIN orders o2 ON d2.order_id = o2.order_id
                                     WHERE o2.order_status = 'Delivered')
ORDER BY minutes_above_benchmark DESC;


-- ## Q12: The single best customer
-- Definition: highest total spend on DELIVERED orders, because that is money
-- ZestEats actually collected. Spend = total_amount.
-- Grouped by customer_id so customers who share a name stay separate.

SELECT
    c.customer_id,
    c.full_name,
    c.city,
    c.customer_segment,
    ROUND(SUM(o.total_amount), 2) AS total_spend
FROM customer c
JOIN orders o ON c.customer_id = o.customer_id
WHERE o.order_status = 'Delivered'
GROUP BY c.customer_id, c.full_name, c.city, c.customer_segment
ORDER BY total_spend DESC
LIMIT 1;
