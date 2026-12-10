-- ============================================================================
-- Script: create_tables.sql
-- หน้าที่: สร้างโครงสร้างตารางหลักทั้ง 4 ตาราง พร้อมกำหนด Primary Key และ Foreign Key
-- ตาราง: customers, products, orders, order_items
-- วิธีรัน: docker compose exec -T postgres psql -U postgres -d analytics < sql\create_tables.sql
-- ============================================================================

-- ลบตารางเก่าออกก่อน (ไล่จากตารางลูกไปตารางแม่พร้อม CASCADE เพื่อรองรับการรันซ้ำเมื่อมี View ผูกอยู่)
DROP TABLE IF EXISTS rejected_order_items CASCADE;
DROP TABLE IF EXISTS stg_order_items CASCADE;
DROP TABLE IF EXISTS order_items CASCADE;
DROP TABLE IF EXISTS orders CASCADE;
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS customers CASCADE;

-- 1. ตาราง customers (Grain: 1 บัญชีลูกค้า)
-- หมายเหตุ: ใช้ VARCHAR สำหรับ zip_code เพื่อไม่ให้เลขศูนย์นำหน้า (Leading Zero) หายไป
CREATE TABLE customers (
    customer_id VARCHAR(50) PRIMARY KEY,
    first_name  VARCHAR(100),
    last_name   VARCHAR(100),
    email       VARCHAR(255),
    zip_code    VARCHAR(10),
    city        VARCHAR(100),
    state       VARCHAR(10),
    created_at  TIMESTAMP
);

-- 2. ตาราง products (Grain: 1 รายการสินค้า)
CREATE TABLE products (
    product_id   VARCHAR(50) PRIMARY KEY,
    product_name VARCHAR(255),
    category     VARCHAR(100),
    list_price   NUMERIC(10, 2),
    weight_g     INT,
    created_at   TIMESTAMP
);

-- 3. ตาราง orders (Grain: 1 คำสั่งซื้อ)
CREATE TABLE orders (
    order_id                      VARCHAR(50) PRIMARY KEY,
    customer_id                   VARCHAR(50) REFERENCES customers(customer_id),
    order_status                  VARCHAR(30),
    order_purchase_ts             TIMESTAMP,
    order_approved_ts             TIMESTAMP,
    order_shipped_ts              TIMESTAMP,
    order_delivered_ts            TIMESTAMP,
    order_estimated_delivery_date DATE
);

-- 4. ตาราง order_items (Grain: 1 รายการสินค้าย่อย ภายใน 1 คำสั่งซื้อ)
CREATE TABLE order_items (
    order_id      VARCHAR(50) REFERENCES orders(order_id),
    order_item_id INT,
    product_id    VARCHAR(50) REFERENCES products(product_id),
    unit_price    NUMERIC(10, 2),
    freight_value NUMERIC(10, 2),
    PRIMARY KEY (order_id, order_item_id)
);