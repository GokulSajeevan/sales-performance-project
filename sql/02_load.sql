-- 02_load.sql : client-side \copy (run psql from the project root folder)
-- Why \copy not COPY: the file is read by psql on your machine, so the
-- Postgres service account doesn't need permission on your Desktop.
\set ON_ERROR_STOP on
SET client_encoding = 'UTF8';

TRUNCATE raw.customers, raw.geolocation, raw.order_items, raw.order_payments,
  raw.order_reviews, raw.orders, raw.products, raw.sellers, raw.category_translation;

\copy raw.customers            FROM 'data/raw/olist_customers_dataset.csv'        CSV HEADER
\copy raw.geolocation          FROM 'data/raw/olist_geolocation_dataset.csv'      CSV HEADER
\copy raw.order_items          FROM 'data/raw/olist_order_items_dataset.csv'      CSV HEADER
\copy raw.order_payments       FROM 'data/raw/olist_order_payments_dataset.csv'   CSV HEADER
\copy raw.order_reviews        FROM 'data/raw/olist_order_reviews_dataset.csv'    CSV HEADER
\copy raw.orders               FROM 'data/raw/olist_orders_dataset.csv'           CSV HEADER
\copy raw.products             FROM 'data/raw/olist_products_dataset.csv'         CSV HEADER
\copy raw.sellers              FROM 'data/raw/olist_sellers_dataset.csv'          CSV HEADER
\copy raw.category_translation FROM 'data/raw/product_category_name_translation.csv' CSV HEADER

-- Row counts (paste these back)
SELECT 'customers' t, COUNT(*) FROM raw.customers UNION ALL
SELECT 'geolocation', COUNT(*) FROM raw.geolocation UNION ALL
SELECT 'order_items', COUNT(*) FROM raw.order_items UNION ALL
SELECT 'order_payments', COUNT(*) FROM raw.order_payments UNION ALL
SELECT 'order_reviews', COUNT(*) FROM raw.order_reviews UNION ALL
SELECT 'orders', COUNT(*) FROM raw.orders UNION ALL
SELECT 'products', COUNT(*) FROM raw.products UNION ALL
SELECT 'sellers', COUNT(*) FROM raw.sellers UNION ALL
SELECT 'category_translation', COUNT(*) FROM raw.category_translation;
