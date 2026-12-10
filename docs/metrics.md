# นิยาม Metric

| Metric | สูตร | รวมอะไร / ไม่รวมอะไร | Grain |
|---|---|---|---|
| revenue | `SUM(order_items.unit_price)` | **รวมค่าส่งไหม?** ไม่รวม (`freight_value`)<br>**รวม order ที่ยกเลิกไหม?** ไม่รวม (ตัดสถานะ `canceled` และ `unavailable` ออก)<br>*หมายเหตุ:* ไม่รวมแถวที่ถูกกักกันใน `rejected_order_items` (เช่น `P9012`) | `daily_sales`: 1 แถวต่อวัน (`order_date`)<br>`product_sales`: 1 แถวต่อสินค้า (`product_id`) |
| orders | `COUNT(DISTINCT orders.order_id)` *(นับหลังยุบยอดระดับออเดอร์ไม่ให้เบิ้ล)* | **รวม:** ออเดอร์ที่มีการซื้อขายจริงและมีรายการสินค้าสมบูรณ์ใน `order_items`<br>**ไม่รวม:** สถานะ `canceled` และ `unavailable` | `daily_sales`: 1 แถวต่อวัน (`order_date`)<br>`customer_sales`: 1 แถวต่อบัญชีลูกค้า (`customer_id`) |
| avg_order_value | `ROUND(revenue / NULLIF(orders, 0), 2)` | ใช้ฐาน `revenue` (ไม่รวมค่าส่ง) หารด้วยจำนวน `orders` ที่ไม่ถูกยกเลิก | `daily_sales`: 1 แถวต่อวัน (`order_date`) |
| units | `COUNT(order_items.product_id)` | **รวม:** จำนวนรายการสินค้าที่ขายได้จริงจากออเดอร์ที่ไม่ถูกยกเลิก (สินค้าที่ยังขายไม่ได้แสดง `0`)<br>**ไม่รวม:** สถานะ `canceled`, `unavailable` และแถวที่ถูกกักกัน | `product_sales`: 1 แถวต่อสินค้า (`product_id`) |
| rank_in_category | `RANK() OVER (PARTITION BY category ORDER BY revenue DESC)` | จัดอันดับยอดขาย (`revenue`) จากมากไปน้อย แยกตามแต่ละหมวดหมู่ (`category`) หากยอดเท่ากันจะได้อันดับเท่ากัน | `product_sales`: 1 แถวต่อสินค้า (`product_id`) |
| total_spent | `COALESCE(SUM(order_items.unit_price), 0.00)` | ยอดซื้อสะสมของลูกค้า (นิยามเดียวกับ `revenue` คือไม่รวมค่าส่งและไม่รวมออเดอร์ที่ยกเลิก; ลูกค้าที่ยังไม่เคยสั่งซื้อแสดง `0.00`) | `customer_sales`: 1 แถวต่อบัญชีลูกค้า (`customer_id`) |
| first_order_at / last_order_at | `MIN(order_purchase_ts)` / `MAX(order_purchase_ts)` | วัน-เวลาที่สั่งซื้อครั้งแรกและครั้งล่าสุดจากออเดอร์ที่ไม่ถูกยกเลิก (หากยังไม่เคยสั่งซื้อจะเป็น `NULL`) | `customer_sales`: 1 แถวต่อบัญชีลูกค้า (`customer_id`) |

> **ข้อควรระวังของข้อมูล (Data Caveats):**
> - ตาราง `customer_sales` ยึด Grain ตาม `customer_id` (1 บัญชีลูกค้า) แต่จากการตรวจใน `duplicate_checks.sql` พบว่ามีลูกค้าบางคนสมัครหลายบัญชี (เช่น `C01615` และ `C03018` ที่อีเมลมีเว้นวรรคนำหน้า) ทำให้ยอดซื้อสะสมของลูกค้ารายนั้นยังแยกกันอยู่ตามบัญชี
> - รายการใน `order_items.csv` ที่อ้างอิง `product_id` ไม่มีอยู่จริงถูกคัดแยกไปเก็บใน `rejected_order_items` จึงยังไม่ถูกนำมาคิดใน `revenue` จนกว่าต้นทางจะแก้ไขข้อมูลสินค้า

## EXPLAIN ก่อน/หลังใส่ index

| Query | ก่อน (ms) | หลัง (ms) | index ที่ใส่ |
|---|---|---|---|
| กรองด้วยลูกค้า (`WHERE customer_id = 'C01615'`, 2 แถว) | `1.165 ms`<br>(`Seq Scan`, อ่านทิ้ง 4,998 แถว) | `0.315 ms`<br>(`Bitmap Index Scan`, อ่าน 2 blocks) | `idx_orders_customer_id` ON `orders(customer_id)` |
| กรองด้วยช่วงวันที่ (`2025-06-01` ถึง `2025-06-03`, 26 แถว) | `0.430 ms`<br>(`Seq Scan`, อ่านทิ้ง 4,974 แถว) | `0.247 ms`<br>(`Bitmap Index Scan`, อ่าน 21 blocks) | `idx_orders_purchase_ts` ON `orders(order_purchase_ts)` |

### ทำไมข้อมูลน้อยเวลาถึงต่างกันไม่มาก?
- **ขนาดตารางเล็กมาก:** ตาราง `orders` มีเพียง 5,000 แถว ใช้พื้นที่ไม่กี่หน้าข้อมูลและมักถูกแคชอยู่ใน RAM อยู่แล้ว การกวาดอ่านทั้งตาราง (`Seq Scan`) จึงใช้เวลาไม่ถึง 1–2 มิลลิวินาที
- **Index มีต้นทุนในการเปิดสารบัญ (Overhead):** การค้นหาผ่าน Index ต้องเปิดอ่านโครงสร้าง B-Tree เพื่อหาตำแหน่งแถวก่อนแล้วค่อยไปดึงข้อมูลจริง (`Bitmap Heap Scan`) ทำให้เมื่อข้อมูลน้อย ผลต่างจึงอยู่แค่เสี้ยววินาที (~0.2–0.85 ms)
- **เห็นผลชัดเจนเมื่อข้อมูลโต:** หากตารางขยายเป็นหลักล้านแถว `Seq Scan` จะช้าลงเป็นเส้นตรง (อาจใช้เวลาหลายวินาที) ในขณะที่การใช้ Index จะยังคงความเร็วระดับมิลลิวินาทีไว้ได้