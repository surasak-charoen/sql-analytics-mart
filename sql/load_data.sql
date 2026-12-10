-- ============================================================================
-- Script: load_data.sql
-- หน้าที่: โหลดข้อมูล CSV ทั้ง 4 ตารางเข้า PostgreSQL (customers, products, orders, order_items)
-- แนวทางจัดการข้อมูลเสีย: โหลด order_items ผ่าน Staging Table เพื่อคัดแยกแถวที่ติด FK
--                       ไปเก็บไว้ใน rejected_order_items โดยไม่แก้ไขไฟล์ CSV ต้นฉบับ
-- วิธีรัน: docker compose exec -T postgres psql -U postgres -d analytics < sql\load_data.sql
-- ============================================================================

-- ล้างข้อมูลเก่าออกก่อน เพื่อให้รันไฟล์นี้ซ้ำ (Rerun) ได้โดยไม่ติด Error ข้อมูลซ้ำ
TRUNCATE TABLE order_items, orders, products, customers;

-- 1. โหลดตารางแม่ก่อน (customers และ products)
COPY customers
FROM '/data/source/customers.csv'
WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

COPY products
FROM '/data/source/products.csv'
WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

-- 2. โหลดตาราง orders
COPY orders
FROM '/data/source/orders.csv'
WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

-- 3. โหลด order_items เข้า Staging Table (ตารางพักที่ยังไม่มี FK) เพื่อป้องกันการโหลดล่มทั้งไฟล์
DROP TABLE IF EXISTS stg_order_items;
CREATE TABLE stg_order_items (
    order_id      VARCHAR(50),
    order_item_id INT,
    product_id    VARCHAR(50),
    unit_price    NUMERIC(10, 2),
    freight_value NUMERIC(10, 2)
);

COPY stg_order_items
FROM '/data/source/order_items.csv'
WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

-- 4. คัดแยกแถวที่ติด Foreign Key ไปกักกันไว้ในตาราง Quarantine พร้อมระบุสาเหตุ
DROP TABLE IF EXISTS rejected_order_items;
CREATE TABLE rejected_order_items AS
SELECT
    s.*,
    CASE
        WHEN o.order_id IS NULL AND p.product_id IS NULL THEN 'missing both order_id and product_id'
        WHEN o.order_id IS NULL THEN 'missing order_id in orders'
        WHEN p.product_id IS NULL THEN 'missing product_id in products'
    END AS reject_reason
FROM stg_order_items s
LEFT JOIN orders o ON s.order_id = o.order_id
LEFT JOIN products p ON s.product_id = p.product_id
WHERE o.order_id IS NULL OR p.product_id IS NULL;

-- 5. นำเฉพาะแถวที่ผ่านกฎ FK เข้าตารางหลัก order_items
INSERT INTO order_items (order_id, order_item_id, product_id, unit_price, freight_value)
SELECT s.order_id, s.order_item_id, s.product_id, s.unit_price, s.freight_value
FROM stg_order_items s
INNER JOIN orders o ON s.order_id = o.order_id
INNER JOIN products p ON s.product_id = p.product_id;

-- 6. แสดงผลแถวที่ถูกคัดออกเพื่อตรวจสอบและบันทึกลง docs/data_model.md
SELECT * FROM rejected_order_items;