-- ============================================================================
-- Script: duplicate_checks.sql
-- หน้าที่: ตรวจสอบคุณภาพข้อมูล (Data Quality Audit) ด้านความซ้ำซ้อนของ Primary Key
--         และตรวจสอบบัญชีลูกค้าซ้ำซ้อน (Identity Audit)
-- วิธีรัน: docker compose exec -T postgres psql -U postgres -d analytics < sql\duplicate_checks.sql
-- ============================================================================

-- 1. ตรวจสอบ Primary Key ซ้ำในทุกตารางหลัก (ผลลัพธ์ที่คาดหวัง: 0 แถว)
SELECT 'customers' AS table_name, customer_id AS pk_value, COUNT(*) AS cnt
FROM customers
GROUP BY customer_id
HAVING COUNT(*) > 1

UNION ALL

SELECT 'products' AS table_name, product_id AS pk_value, COUNT(*) AS cnt
FROM products
GROUP BY product_id
HAVING COUNT(*) > 1

UNION ALL

SELECT 'orders' AS table_name, order_id AS pk_value, COUNT(*) AS cnt
FROM orders
GROUP BY order_id
HAVING COUNT(*) > 1

UNION ALL

SELECT 'order_items' AS table_name, order_id || '-' || order_item_id AS pk_value, COUNT(*) AS cnt
FROM order_items
GROUP BY order_id, order_item_id
HAVING COUNT(*) > 1;


-- 2. ตรวจสอบลูกค้าคนเดียวกันที่มีหลายบัญชี (ไม่ลบทิ้งเพื่อรักษาประวัติยอดขายใน orders)

-- 2.1 เช็กจากอีเมลซ้ำ (แปลงเป็นตัวพิมพ์เล็กและตัดช่องว่างหัวท้ายก่อนเทียบ)
SELECT
    LOWER(TRIM(email)) AS normalized_email,
    COUNT(*) AS account_count,
    ARRAY_AGG(customer_id ORDER BY created_at) AS customer_ids
FROM customers
WHERE email IS NOT NULL
GROUP BY LOWER(TRIM(email))
HAVING COUNT(*) > 1
ORDER BY account_count DESC, normalized_email;

-- 2.2 เช็กจาก ชื่อ + นามสกุล + รหัสไปรษณีย์ ซ้ำกัน (กรณีคนเดียวกันสมัครด้วยอีเมลต่างกัน)
SELECT
    LOWER(TRIM(first_name)) AS first_name,
    LOWER(TRIM(last_name)) AS last_name,
    TRIM(zip_code) AS zip_code,
    COUNT(*) AS account_count,
    ARRAY_AGG(customer_id ORDER BY created_at) AS customer_ids,
    ARRAY_AGG(email ORDER BY created_at) AS emails
FROM customers
GROUP BY
    LOWER(TRIM(first_name)),
    LOWER(TRIM(last_name)),
    TRIM(zip_code)
HAVING COUNT(*) > 1
ORDER BY account_count DESC, last_name, first_name;