-- ============================================================================
-- Script: sales_mart.sql
-- หน้าที่: สร้าง View สำหรับ Sales Analytics Mart 3 มุมมอง (daily, product, customer)
-- เงื่อนไขทางธุรกิจ:
--   1. ยอดขาย (revenue / total_spent) คิดจาก SUM(unit_price) ไม่รวมค่าส่ง (freight_value)
--   2. ตัดออเดอร์ที่ไม่ได้เกิดการซื้อขายจริงออก (canceled และ unavailable)
--   3. วันที่สั่งซื้อ (order_date) ยึดจาก order_purchase_ts
-- วิธีรัน: docker compose exec -T postgres psql -U postgres -d analytics < sql\sales_mart.sql
-- ============================================================================

-- 1. daily_sales (Grain: 1 แถวต่อวัน)
CREATE OR REPLACE VIEW daily_sales AS
WITH valid_order_totals AS (
    -- ยุบยอดเงินระดับ order ก่อน เพื่อป้องกันการนับจำนวน order เบิ้ลเมื่อมีหลาย item ใน 1 order
    SELECT
        o.order_id,
        DATE(o.order_purchase_ts) AS order_date,
        SUM(oi.unit_price) AS order_revenue
    FROM orders o
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY o.order_id, DATE(o.order_purchase_ts)
)
SELECT
    order_date,
    COUNT(order_id) AS orders,
    SUM(order_revenue) AS revenue,
    ROUND(SUM(order_revenue) / NULLIF(COUNT(order_id), 0), 2) AS avg_order_value
FROM valid_order_totals
GROUP BY order_date
ORDER BY order_date;


-- 2. product_sales (Grain: 1 แถวต่อสินค้า พร้อมจัดอันดับยอดขายในหมวดหมู่ด้วย Window Function)
CREATE OR REPLACE VIEW product_sales AS
WITH valid_order_items AS (
    -- ดึงเฉพาะรายการสินค้าจาก order ที่ไม่ถูกยกเลิก
    SELECT
        oi.product_id,
        oi.unit_price
    FROM order_items oi
    INNER JOIN orders o ON oi.order_id = o.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
)
SELECT
    p.product_id,
    p.product_name,
    p.category,
    COUNT(voi.product_id) AS units,
    COALESCE(SUM(voi.unit_price), 0.00) AS revenue,
    RANK() OVER (
        PARTITION BY p.category
        ORDER BY COALESCE(SUM(voi.unit_price), 0.00) DESC
    ) AS rank_in_category
FROM products p
LEFT JOIN valid_order_items voi ON p.product_id = voi.product_id
GROUP BY p.product_id, p.product_name, p.category
ORDER BY p.category, rank_in_category;


-- 3. customer_sales (Grain: 1 แถวต่อบัญชีลูกค้า)
CREATE OR REPLACE VIEW customer_sales AS
WITH valid_order_totals AS (
    SELECT
        o.order_id,
        o.customer_id,
        o.order_purchase_ts,
        SUM(oi.unit_price) AS order_revenue
    FROM orders o
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY o.order_id, o.customer_id, o.order_purchase_ts
)
SELECT
    c.customer_id,
    COUNT(vot.order_id) AS orders,
    COALESCE(SUM(vot.order_revenue), 0.00) AS total_spent,
    MIN(vot.order_purchase_ts) AS first_order_at,
    MAX(vot.order_purchase_ts) AS last_order_at
FROM customers c
LEFT JOIN valid_order_totals vot ON c.customer_id = vot.customer_id
GROUP BY c.customer_id
ORDER BY total_spent DESC;