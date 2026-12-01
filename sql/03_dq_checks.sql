-- 03_dq_checks.sql : profile raw data before trusting it
-- Each check returns the number of failing rows. 0 = pass.
-- Categories: uniqueness (keys), referential integrity (orphans),
-- completeness (nulls), validity (types/ranges), consistency (business logic).

WITH pay AS (SELECT order_id, SUM(payment_value::numeric) paid FROM raw.order_payments GROUP BY 1),
     itm AS (SELECT order_id, SUM(price::numeric + freight_value::numeric) billed FROM raw.order_items GROUP BY 1)
SELECT * FROM (
-- 1. Uniqueness
SELECT '01 dup orders.order_id' chk, COUNT(*) - COUNT(DISTINCT order_id) fails FROM raw.orders
UNION ALL SELECT '02 dup customers.customer_id', COUNT(*) - COUNT(DISTINCT customer_id) FROM raw.customers
UNION ALL SELECT '03 dup sellers.seller_id', COUNT(*) - COUNT(DISTINCT seller_id) FROM raw.sellers
UNION ALL SELECT '04 dup products.product_id', COUNT(*) - COUNT(DISTINCT product_id) FROM raw.products
UNION ALL SELECT '05 dup order_items (order_id,item_id)', COUNT(*) - COUNT(DISTINCT (order_id, order_item_id)) FROM raw.order_items
UNION ALL SELECT '06 dup reviews.review_id', COUNT(*) - COUNT(DISTINCT review_id) FROM raw.order_reviews
UNION ALL SELECT '07 orders with >1 review', COUNT(*) FROM (SELECT order_id FROM raw.order_reviews GROUP BY 1 HAVING COUNT(*) > 1) x
-- 2. Referential integrity
UNION ALL SELECT '08 items -> missing order', COUNT(*) FROM raw.order_items i WHERE NOT EXISTS (SELECT 1 FROM raw.orders o WHERE o.order_id = i.order_id)
UNION ALL SELECT '09 items -> missing seller', COUNT(*) FROM raw.order_items i WHERE NOT EXISTS (SELECT 1 FROM raw.sellers s WHERE s.seller_id = i.seller_id)
UNION ALL SELECT '10 items -> missing product', COUNT(*) FROM raw.order_items i WHERE NOT EXISTS (SELECT 1 FROM raw.products p WHERE p.product_id = i.product_id)
UNION ALL SELECT '11 orders -> missing customer', COUNT(*) FROM raw.orders o WHERE NOT EXISTS (SELECT 1 FROM raw.customers c WHERE c.customer_id = o.customer_id)
UNION ALL SELECT '12 orders with no items', COUNT(*) FROM raw.orders o WHERE NOT EXISTS (SELECT 1 FROM raw.order_items i WHERE i.order_id = o.order_id)
UNION ALL SELECT '13 orders with no payment', COUNT(*) FROM raw.orders o WHERE NOT EXISTS (SELECT 1 FROM pay WHERE pay.order_id = o.order_id)
-- 3. Completeness
UNION ALL SELECT '14 products null category', COUNT(*) FROM raw.products WHERE product_category_name IS NULL
UNION ALL SELECT '15 category w/o English name', COUNT(DISTINCT p.product_category_name) FROM raw.products p
          LEFT JOIN raw.category_translation t USING (product_category_name)
          WHERE p.product_category_name IS NOT NULL AND t.product_category_name IS NULL
UNION ALL SELECT '16 delivered but no delivery date', COUNT(*) FROM raw.orders WHERE order_status = 'delivered' AND order_delivered_customer_date IS NULL
UNION ALL SELECT '17 null purchase timestamp', COUNT(*) FROM raw.orders WHERE order_purchase_timestamp IS NULL
-- 4. Validity
UNION ALL SELECT '18 price not numeric', COUNT(*) FROM raw.order_items WHERE price !~ '^\d+(\.\d+)?$'
UNION ALL SELECT '19 price <= 0', COUNT(*) FROM raw.order_items WHERE price::numeric <= 0
UNION ALL SELECT '20 bad purchase timestamp format', COUNT(*) FROM raw.orders WHERE order_purchase_timestamp !~ '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$'
UNION ALL SELECT '21 review_score not 1-5', COUNT(*) FROM raw.order_reviews WHERE review_score NOT IN ('1','2','3','4','5')
-- 5. Consistency
UNION ALL SELECT '22 delivered before purchase', COUNT(*) FROM raw.orders WHERE order_delivered_customer_date::timestamp < order_purchase_timestamp::timestamp
UNION ALL SELECT '23 approved before purchase', COUNT(*) FROM raw.orders WHERE order_approved_at::timestamp < order_purchase_timestamp::timestamp
UNION ALL SELECT '24 paid vs billed diff > 1 BRL', COUNT(*) FROM pay JOIN itm USING (order_id) WHERE ABS(paid - billed) > 1
) c ORDER BY chk;

-- Order status mix
SELECT order_status, COUNT(*) n FROM raw.orders GROUP BY 1 ORDER BY 2 DESC;

-- Orders per month (spot sparse edges of the date range)
SELECT LEFT(order_purchase_timestamp, 7) ym, COUNT(*) n FROM raw.orders GROUP BY 1 ORDER BY 1;
