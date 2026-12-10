-- ============================================================================
-- Script: explain_index.sql
-- หน้าที่: ทดสอบและเปรียบเทียบแผนการคิวรีด้วย EXPLAIN ANALYZE ก่อนและหลังสร้าง Index
--         บนตาราง orders (คอลัมน์ customer_id และ order_purchase_ts)
-- วิธีรัน: docker compose exec -T postgres psql -U postgres -d analytics < sql\explain_index.sql
-- ============================================================================

-- ลบ Index เดิมออกก่อน เพื่อให้รันซ้ำและเห็นผลเทียบ "ก่อน" และ "หลัง" ได้ทุกครั้ง
DROP INDEX IF EXISTS idx_orders_customer_id;
DROP INDEX IF EXISTS idx_orders_purchase_ts;

-- ============================================================================
-- 1. ก่อนสร้าง Index (คาดหวัง: Seq Scan)
-- ============================================================================

-- 1.1 กรองตามรหัสลูกค้า
EXPLAIN ANALYZE
SELECT order_id, customer_id, order_status, order_purchase_ts
FROM orders
WHERE customer_id = 'C01615';

-- 1.2 กรองตามช่วงวันที่สั้นๆ
-- หมายเหตุ: ใช้ >= และ < แทนการใช้ฟังก์ชัน DATE(order_purchase_ts) เพื่อให้ Index ทำงานได้ (SARGable)
EXPLAIN ANALYZE
SELECT order_id, customer_id, order_status, order_purchase_ts
FROM orders
WHERE order_purchase_ts >= '2025-06-01'
  AND order_purchase_ts <  '2025-06-03';


-- ============================================================================
-- 2. สร้าง Index และอัปเดตสถิติตารางให้ Query Planner
-- ============================================================================
CREATE INDEX idx_orders_customer_id ON orders(customer_id);
CREATE INDEX idx_orders_purchase_ts ON orders(order_purchase_ts);

ANALYZE orders;


-- ============================================================================
-- 3. หลังสร้าง Index (คาดหวัง: Index Scan หรือ Bitmap Index Scan)
-- ============================================================================

-- 3.1 กรองตามรหัสลูกค้า
EXPLAIN ANALYZE
SELECT order_id, customer_id, order_status, order_purchase_ts
FROM orders
WHERE customer_id = 'C01615';

-- 3.2 กรองตามช่วงวันที่สั้นๆ
EXPLAIN ANALYZE
SELECT order_id, customer_id, order_status, order_purchase_ts
FROM orders
WHERE order_purchase_ts >= '2025-06-01'
  AND order_purchase_ts <  '2025-06-03';