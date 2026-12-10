# ShopWave Dataset

ข้อมูลของ **ShopWave** ร้านค้าออนไลน์สมมติ ทั้งปี 2025 อยู่ใน `data/source/` (UTF-8)
ถือว่าเป็นระบบต้นทาง: **อ่านอย่างเดียว ห้ามแก้ไฟล์**

> ข้อมูลนี้ export มาจากระบบต้นทาง **มีปัญหาซ่อนอยู่** เหมือนงานจริง profile ก่อนเชื่อตัวเลขทุกครั้ง

## customers.csv
| คอลัมน์ | ความหมาย |
|---|---|
| `customer_id` | รหัสบัญชีลูกค้า |
| `first_name`, `last_name` | ชื่อ นามสกุล |
| `email` | อีเมล |
| `zip_code` | รหัสไปรษณีย์อเมริกา 5 หลัก |
| `city`, `state` | เมือง, รหัสรัฐ 2 ตัวอักษร |
| `created_at` | วันที่สมัครบัญชี |

## products.csv
| คอลัมน์ | ความหมาย |
|---|---|
| `product_id` | รหัสสินค้า |
| `product_name` | ชื่อสินค้า |
| `category` | หมวดสินค้า |
| `list_price` | ราคาตั้งปัจจุบัน (USD) |
| `weight_g` | น้ำหนัก (กรัม) |
| `created_at` | วันที่เพิ่มสินค้า |

## orders.csv (1 แถวต่อ 1 order สถานะ ณ สิ้นปี 2025)
| คอลัมน์ | ความหมาย |
|---|---|
| `order_id` | รหัส order |
| `customer_id` | ลูกค้าที่สั่ง |
| `order_status` | `created`, `processing`, `shipped`, `delivered`, `canceled`, `unavailable` |
| `order_purchase_ts` | เวลาที่สั่ง |
| `order_approved_ts` | เวลาที่อนุมัติการชำระเงิน |
| `order_shipped_ts` | เวลาที่ส่งให้ขนส่ง |
| `order_delivered_ts` | เวลาที่ลูกค้าได้รับของ |
| `order_estimated_delivery_date` | วันที่สัญญาว่าจะส่งถึง |

## order_items.csv
| คอลัมน์ | ความหมาย |
|---|---|
| `order_id` | order |
| `order_item_id` | ลำดับ item ใน order (1, 2, 3, …) |
| `product_id` | สินค้า |
| `unit_price` | ราคาที่จ่ายจริงของ item นี้ (USD) |
| `freight_value` | ค่าส่งของ item นี้ (USD) |
