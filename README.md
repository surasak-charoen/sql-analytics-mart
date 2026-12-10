# SQL Analytics Mart (ShopWave E-Commerce)

โปรเจกต์ Data Engineering สำหรับออกแบบและสร้าง **Sales Analytics Mart** บนฐานข้อมูล **PostgreSQL** ที่รันผ่าน **Docker** โดยจำลองการทำงานกับข้อมูลระบบร้านค้าออนไลน์ (**ShopWave**, ปี 2025) ครอบคลุมตั้งแต่การออกแบบ Data Model, การคัดกรองข้อมูลดิบที่มีปัญหา, การตรวจคุณภาพข้อมูล, การสร้าง View สรุปยอดขาย ไปจนถึงการปรับจูนประสิทธิภาพคิวรีด้วย Index

```text
orders + customers + products → SQL model → sales mart
```

**ทักษะและแนวคิดที่ใช้ (Key Skills & Concepts):** Data Modeling (Grain, Primary Key, Foreign Key), SQL (JOIN, CTE, Aggregation, Window Function), Data Quality (Staging & Quarantine, Duplicate Audit), Performance Tuning (Indexing, `EXPLAIN ANALYZE`) และการนิยาม Metric ทางธุรกิจ

---

## เครื่องมือและสภาพแวดล้อม (Tech Stack)

โปรเจกต์นี้รันได้ทั้งหมดบนเครื่องตัวเองผ่าน Docker โดยไม่ต้องพึ่งพา Cloud (ต้องติดตั้ง **Docker Desktop** และ **Git** ไว้ก่อน)

| เครื่องมือ | รันที่ไหน | การเชื่อมต่อ |
| :--- | :--- | :--- |
| PostgreSQL | Docker | `localhost:5432` (user/pass: `postgres`/`postgres`, db: `analytics`) |
| DBeaver / TablePlus / `psql` | เครื่องตัวเอง | เชื่อมต่อเข้าฐานข้อมูล PostgreSQL ใน Docker |

---

## ผลลัพธ์และจุดเด่นของโปรเจกต์ (Key Deliverables)

### 1. ออกแบบโครงสร้างข้อมูล (Data Modeling)
ออกแบบ 4 ตารางหลักพร้อมกำหนด Grain, Primary Key และ Foreign Key ชัดเจนใน `sql/create_tables.sql` (อ่านรายละเอียดเพิ่มเติมใน [docs/data_model.md](docs/data_model.md)):
- **`customers`**: ข้อมูลบัญชีลูกค้า (`PK: customer_id`)
- **`products`**: ข้อมูลสินค้าและหมวดหมู่ (`PK: product_id`)
- **`orders`**: ข้อมูลคำสั่งซื้อ (`PK: order_id`, `FK: customer_id`)
- **`order_items`**: รายการสินค้าย่อยในแต่ละคำสั่งซื้อ (`PK: (order_id, order_item_id)`, `FK: order_id, product_id`)

### 2. จัดการข้อมูลดิบที่มีปัญหาด้วย Staging + Quarantine
จากการทำ Data Profiling พบว่าไฟล์ต้นทางมีข้อมูลไม่สมบูรณ์แฝงอยู่เหมือนระบบจริง จึงวางกระบวนการโหลดใน `sql/load_data.sql` โดยไม่แก้ไขไฟล์ CSV ต้นฉบับและไม่ลบกฎ Foreign Key:
- **ปัญหาที่พบ:** `order_items.csv` มีรายการที่อ้างถึงรหัสสินค้า `P9012` ซึ่งไม่มีอยู่จริงในตาราง `products`
- **แนวทางแก้ไข:** โหลดข้อมูลดิบเข้าตารางพัก (`stg_order_items`) ก่อน จากนั้นคัดแยกแถวที่ไม่ผ่านเงื่อนไขไปกักกันไว้ในตาราง `rejected_order_items` พร้อมระบุสาเหตุ (`reject_reason`) เพื่อแจ้งทีมต้นทางแก้ไข ส่วนแถวที่สมบูรณ์ให้นำเข้าตารางหลัก `order_items` ตามปกติ

### 3. ตรวจคุณภาพข้อมูลและบัญชีซ้ำ (Duplicate Checks)
เขียนคิวรีตรวจสอบใน `sql/duplicate_checks.sql` ทั้งการเช็ก Primary Key ซ้ำและการเช็กบัญชีลูกค้าซ้ำด้วย `LOWER(TRIM(email))`:
- **ปัญหาที่พบ:** ไม่พบ PK ซ้ำ แต่พบเคสลูกค้าคนเดียวกันมีหลายบัญชี เช่น `C01615` และ `C03018` ที่ชื่อ-นามสกุลและที่อยู่ตรงกันทั้งหมด แต่บัญชีหลังมีช่องว่าง (Space) นำหน้าอีเมล
- **แนวทางแก้ไข:** ไม่ลบบัญชีออกจากตารางหลักเพราะแต่ละบัญชีมีประวัติการสั่งซื้อผูกอยู่ แต่บันทึกเป็น Data Quality Log ในเอกสารเพื่อให้ทีมวิเคราะห์รับทราบข้อจำกัดก่อนนำตัวเลขไปใช้งาน

### 4. สร้าง Sales Analytics Mart และนิยาม Metric
สร้าง View สรุปยอดขาย 3 มุมมองใน `sql/sales_mart.sql` พร้อมเอกสารนิยาม Metric ครบทุกตัวใน [docs/metrics.md](docs/metrics.md):
- **`daily_sales`** (1 แถวต่อวัน): `order_date`, `orders`, `revenue`, `avg_order_value` โดยยุบยอดระดับออเดอร์ใน CTE ก่อนเพื่อป้องกันการนับจำนวนออเดอร์เบิ้ล
- **`product_sales`** (1 แถวต่อสินค้า): `product_id`, `units`, `revenue`, `rank_in_category` ใช้ Window Function (`RANK() OVER (PARTITION BY category ...)`) จัดอันดับยอดขายแยกตามหมวดสินค้า
- **`customer_sales`** (1 แถวต่อบัญชีลูกค้า): `customer_id`, `orders`, `total_spent`, `first_order_at`, `last_order_at`

**เงื่อนไขทางธุรกิจที่ใช้คำนวณ:**
- `revenue` และ `total_spent` คิดจากราคาสินค้า (`unit_price`) เท่านั้น **ไม่รวมค่าส่ง (`freight_value`)**
- ตัดออเดอร์ที่ไม่ได้เกิดการซื้อขายจริงออก (สถานะ `canceled` และ `unavailable`)

### 5. ปรับจูนประสิทธิภาพคิวรีด้วย Index (`EXPLAIN ANALYZE`)
ทดสอบประสิทธิภาพการคิวรีบนตาราง `orders` (5,000 แถว) ใน `sql/explain_index.sql` ก่อนและหลังสร้าง Index บน `customer_id` และ `order_purchase_ts`:

| คิวรีที่ทดสอบ | ก่อนใส่ Index | หลังใส่ Index | ผลลัพธ์ |
| :--- | :--- | :--- | :--- |
| กรองตามลูกค้า (`customer_id = 'C01615'`, 2 แถว) | `Seq Scan` (1.165 ms, อ่านทิ้ง 4,998 แถว) | `Bitmap Index Scan` (0.315 ms, อ่าน 2 blocks) | เร็วขึ้น ~3.7 เท่า |
| กรองตามช่วงวันที่ 2 วัน (`order_purchase_ts`, 26 แถว) | `Seq Scan` (0.430 ms, อ่านทิ้ง 4,974 แถว) | `Bitmap Index Scan` (0.247 ms, อ่าน 21 blocks) | เร็วขึ้น ~1.7 เท่า |

**บทวิเคราะห์:** เนื่องจากข้อมูลมีขนาดเล็ก (5,000 แถว) และมักถูกแคชอยู่ใน RAM ทำให้เวลาต่างกันไม่ถึง 1 มิลลิวินาที แต่แผนการทำงานเปลี่ยนจากการกวาดทั้งตาราง (`Seq Scan`) มาใช้ Index จริง ซึ่งจะช่วยลดเวลาได้อย่างชัดเจนเมื่อข้อมูลขยายตัวเป็นหลักล้านแถว

---

## ข้อมูลและโครงสร้างโปรเจกต์

วางโครงสร้างโฟลเดอร์ตามมาตรฐาน Data Pipeline เพื่อรองรับการขยายต่อในอนาคต (เช่น การเพิ่ม Python ETL, Airflow DAGs และ Automated Tests) รายละเอียดคอลัมน์ของชุดข้อมูลอยู่ใน `docs/dataset.md`

> **หมายเหตุ:** ไฟล์ข้อมูลดิบ (`data/source/*.csv`) ถูกกันไว้ใน `.gitignore` ตามแนวปฏิบัติของงาน Data Engineering เพื่อไม่เก็บไฟล์ข้อมูลดิบไว้ใน Git

```text
01-sql-analytics-mart/
├── data/
│   ├── output/
│   ├── raw/
│   ├── source/               # วางไฟล์ CSV ต้นทางที่นี่ (gitignored)
│   └── staging/
├── docs/
│   ├── data_model.md         # Grain, PK/FK และบันทึกปัญหาข้อมูล
│   ├── dataset.md            # รายละเอียดไฟล์และคอลัมน์ต้นทาง
│   ├── metrics.md            # นิยาม Metric และผลทดสอบ Index
├── sql/
│   ├── create_tables.sql     # สร้างตารางหลักทั้ง 4 ตารางพร้อม PK/FK
│   ├── load_data.sql         # โหลด CSV ผ่าน Staging และแยกแถวเสีย (Quarantine)
│   ├── duplicate_checks.sql  # ตรวจ PK ซ้ำ และบัญชีลูกค้าซ้ำ
│   ├── sales_mart.sql        # สร้าง View สรุปยอดขาย 3 มุมมอง
│   └── explain_index.sql     # ทดสอบ EXPLAIN ANALYZE ก่อน/หลังสร้าง Index
├── .gitignore
├── README.md
└── docker-compose.yml
```

---

## วิธีรันโปรเจกต์ (How to Run)

1. นำไฟล์ข้อมูล (`customers.csv`, `products.csv`, `orders.csv`, `order_items.csv`) วางไว้ใน `data/source/`
2. เปิดคอนเทนเนอร์ PostgreSQL ด้วย Docker:
   ```bash
   docker compose up -d postgres
   ```
3. รันสคริปต์ SQL ทั้ง 5 ไฟล์ตามลำดับ (ตัวอย่างสำหรับ Windows Command Prompt):
   ```cmd
   docker compose exec -T postgres psql -U postgres -d analytics < sql\create_tables.sql
   docker compose exec -T postgres psql -U postgres -d analytics < sql\load_data.sql
   docker compose exec -T postgres psql -U postgres -d analytics < sql\duplicate_checks.sql
   docker compose exec -T postgres psql -U postgres -d analytics < sql\sales_mart.sql
   docker compose exec -T postgres psql -U postgres -d analytics < sql\explain_index.sql
   ```
4. เชื่อมต่อดูข้อมูลผ่าน `psql` หรือ DBeaver (`localhost:5432`):
   ```bash
   docker compose exec postgres psql -U postgres -d analytics
   ```

---

## Attribution & License

โครงสร้างโจทย์และชุดข้อมูลจำลองร้านค้าออนไลน์ ShopWave อ้างอิงจาก **ShopWave Mini Projects (DE Guidebook)** โดย **Data with Pang** ภายใต้สัญญาอนุญาต **CC BY-NC 4.0** (เผยแพร่เพื่อการเรียนรู้และจัดทำผลงานส่วนบุคคลโดยระบุแหล่งที่มา ห้ามใช้ในเชิงพาณิชย์) — โค้ด SQL, การออกแบบตาราง, การจัดการคุณภาพข้อมูล และเอกสารสรุปผลใน Repository นี้จัดทำและปรับปรุงเพิ่มเติมเพื่อนำเสนอเป็นผลงาน