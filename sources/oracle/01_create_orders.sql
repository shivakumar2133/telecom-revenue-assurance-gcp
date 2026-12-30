/* =====================================================================
   01_create_orders.sql   Oracle 21c   Synthetic telecom orders, 3,000 rows
   All values are generated. No real companies, customers or numbers.
   HOW TO RUN : SQL Developer, connect as a normal user, press F5.
   PRIVILEGES : CREATE TABLE, CREATE TRIGGER and quota on your tablespace.
   SAFETY     : replaces ORDERS only if this project made it. Otherwise it stops.
   AFTER      : run 02_customers_products_items.sql again, because dropping
                ORDERS also removes the link from ORDER_ITEMS.
   REPEATABLE : same data on every run (MOD arithmetic, no randomness),
                except updated_at, which is the UTC time of the run.
   ===================================================================== */
SET DEFINE OFF
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- 1. Drop the old table, but only if this project made it.
--    Any other ORDERS table is left alone and the script stops.
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
DECLARE
  v_marked NUMBER;
BEGIN
  FOR t IN (SELECT table_name FROM user_tables WHERE table_name = 'ORDERS') LOOP
    SELECT COUNT(*) INTO v_marked
    FROM   user_tab_comments
    WHERE  table_name = t.table_name
    AND    comments LIKE 'telecom-revenue-assurance%';
    IF v_marked = 0 THEN
      RAISE_APPLICATION_ERROR(-20001, 'Table ' || t.table_name
        || ' was not made by this project. Rename it first: ALTER TABLE '
        || t.table_name || ' RENAME TO ' || t.table_name || '_OLD');
    END IF;
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS';
  END LOOP;
END;
/

-- 2. Table. created and promise_date are TEXT on purpose.
CREATE TABLE orders (
  order_id               NUMBER(10)     NOT NULL,
  order_num              VARCHAR2(20)   NOT NULL,
  service_num            VARCHAR2(20),
  product_category       VARCHAR2(30),
  technology             VARCHAR2(20),
  order_action           VARCHAR2(20),
  install_type           VARCHAR2(20),
  created                VARCHAR2(20),
  promise_date           VARCHAR2(20),
  order_item_status      VARCHAR2(30),
  order_item_sub_status  VARCHAR2(30),
  curr_order_status      VARCHAR2(30),
  curr_order_sub_status  VARCHAR2(30),
  commercial_category    VARCHAR2(30),
  fluid                  VARCHAR2(20),
  trading_unit           VARCHAR2(20),
  business_unit          VARCHAR2(20),
  ord_prog               VARCHAR2(30),
  cve                    VARCHAR2(5),
  partner                VARCHAR2(50),
  time_to_ack            VARCHAR2(5),
  time_to_commit         VARCHAR2(5),
  le_code                VARCHAR2(8),
  le_name                VARCHAR2(100),
  sac_code               VARCHAR2(10),
  customer_order_ref     VARCHAR2(20),
  updated_at             TIMESTAMP(6)   DEFAULT SYS_EXTRACT_UTC(SYSTIMESTAMP) NOT NULL,
  CONSTRAINT orders_pk PRIMARY KEY (order_id),
  CONSTRAINT orders_num_uk UNIQUE (order_num)
);

COMMENT ON TABLE orders IS 'telecom-revenue-assurance: synthetic orders';

-- 3. Fill it with one statement.
--    r_ columns: a shuffled 1 to 3000, used where a percentage must be exact.
--    m_ columns: a scrambled number, used where roughly even is enough.
INSERT INTO orders (
  order_id, order_num, service_num, product_category, technology,
  order_action, install_type, created, promise_date,
  order_item_status, order_item_sub_status,
  curr_order_status, curr_order_sub_status,
  commercial_category, fluid, trading_unit, business_unit, ord_prog,
  cve, partner, time_to_ack, time_to_commit,
  le_code, le_name, sac_code, customer_order_ref
)
WITH gen AS (
  SELECT LEVEL AS n FROM dual CONNECT BY LEVEL <= 3000
),
shuffled AS (
  SELECT n,
         ROW_NUMBER() OVER (ORDER BY MOD(n*n*7919 + n*10473, 99991), n) AS r_status,
         ROW_NUMBER() OVER (ORDER BY MOD(n*n*6101 + n*28657, 99991), n) AS r_service,
         ROW_NUMBER() OVER (ORDER BY MOD(n*n*4793 + n*51437, 99991), n) AS r_day,
         ROW_NUMBER() OVER (ORDER BY MOD(n*n*3571 + n*70001, 99991), n) AS r_company,
         MOD(n*n*2203 + n*15013, 99991) AS m_day,
         MOD(n*n*1709 + n*33301, 99991) AS m_product,
         MOD(n*n*8111 + n*44017, 99991) AS m_action,
         MOD(n*n*5519 + n*61169, 99991) AS m_promise,
         MOD(n*n*9173 + n*20507, 99991) AS m_misc,
         MOD(n*n*1327 + n*83203, 99991) AS m_time
  FROM gen
),
flagged AS (
  -- Rows 1501 to 1530 of r_status become the Closed / In Progress errors.
  -- They sort last here, so no row ever carries two planted errors.
  SELECT s.*,
         ROW_NUMBER() OVER (
           ORDER BY CASE WHEN r_status BETWEEN 1501 AND 1530 THEN 1 ELSE 0 END,
                    MOD(n*n*6287 + n*92009, 99991), n) AS r_error,
         -- Cubing skews the spread: low company numbers get many orders
         1 + TRUNC(200 * (r_company - 0.5) * (r_company - 0.5) * (r_company - 0.5)
                   / 27000000000) AS company_no
  FROM shuffled s
),
days AS (
  SELECT DATE '2025-01-01' + LEVEL - 1 AS d FROM dual CONNECT BY LEVEL <= 365
),
calendar AS (
  -- TRUNC(d,'IW') is always Monday, whatever the session language
  SELECT d,
         CASE WHEN d - TRUNC(d, 'IW') >= 5 THEN 'WEEKEND' ELSE 'WEEKDAY' END AS day_type,
         ROW_NUMBER() OVER (
           PARTITION BY CASE WHEN d - TRUNC(d, 'IW') >= 5 THEN 'WEEKEND' ELSE 'WEEKDAY' END
           ORDER BY d) AS day_no
  FROM days
),
dated AS (
  -- 2,550 orders share the 261 weekdays, 450 share the 104 weekend days
  SELECT f.*, c.d AS created_dt
  FROM flagged f
  JOIN calendar c
    ON c.day_type = CASE WHEN f.r_day <= 2550 THEN 'WEEKDAY' ELSE 'WEEKEND' END
   AND c.day_no   = CASE WHEN f.r_day <= 2550 THEN MOD(f.m_day, 261) + 1
                         ELSE MOD(f.m_day, 104) + 1 END
)
SELECT
  n,
  -- planted error: 15 leading spaces, 15 trailing spaces
  CASE WHEN r_error BETWEEN 31 AND 45 THEN ' ' END
    || 'ORD' || TO_CHAR(10000000 + MOD(n*7919317 + 1234567, 89999999))
    || CASE WHEN r_error BETWEEN 46 AND 60 THEN ' ' END,
  CASE WHEN r_service <= 600 THEN '-'
       ELSE 'SVC' || TO_CHAR(100000000 + MOD(n*104729117 + 7654321, 899999999)) END,
  CASE WHEN MOD(m_product, 100) < 60 THEN 'Broadband' ELSE 'Lines' END,
  CASE WHEN MOD(m_product, 100) < 38 THEN 'FTTP'
       WHEN MOD(m_product, 100) < 60 THEN 'SOGEA'
       ELSE 'PSTN' END,
  CASE WHEN MOD(m_action, 100) < 55 THEN 'Provide'
       WHEN MOD(m_action, 100) < 80 THEN 'Modify'
       ELSE 'Cease' END,
  '-',
  -- planted error: 15 impossible dates
  CASE WHEN r_error BETWEEN 61 AND 75
       THEN CASE MOD(r_error, 5) WHEN 0 THEN '31-Feb-25'
                                 WHEN 1 THEN '30-Feb-25'
                                 WHEN 2 THEN '31-Apr-25'
                                 WHEN 3 THEN '31-Jun-25'
                                 ELSE '31-Nov-25' END
       ELSE TO_CHAR(created_dt, 'DD-Mon-YY', 'NLS_DATE_LANGUAGE=ENGLISH') END,
  -- planted error: 30 promise dates 1 to 10 days before created
  TO_CHAR(CASE WHEN r_error <= 30 THEN created_dt - (1 + MOD(m_promise, 10))
               ELSE created_dt + MOD(m_promise, 30) END,
          'DD-Mon-YY', 'NLS_DATE_LANGUAGE=ENGLISH'),
  CASE WHEN r_status <= 1500 THEN 'Open'
       WHEN r_status <= 2250 THEN 'Closed'
       ELSE 'Cancelled' END,
  CASE WHEN r_status > 2250 THEN 'Cancelled'
       WHEN r_status > 1500 THEN 'Completed'
       WHEN MOD(m_misc, 3) = 0 THEN 'Assigned'
       WHEN MOD(m_misc, 3) = 1 THEN 'Scheduled'
       ELSE 'Awaiting Supplier' END,
  CASE WHEN r_status <= 1500 THEN 'Open'
       WHEN r_status <= 2250 THEN 'Closed'
       ELSE 'Cancelled' END,
  -- planted error: 1501 to 1530 are Closed but still In Progress
  CASE WHEN r_status <= 1530 THEN 'In Progress'
       WHEN r_status <= 2250 THEN 'Completed'
       ELSE 'Cancelled' END,
  CASE MOD(company_no, 3) WHEN 0 THEN 'Small Business'
                          WHEN 1 THEN 'Corporate'
                          ELSE 'Public Sector' END,
  CASE WHEN MOD(TRUNC(m_misc / 3), 100) < 70 THEN 'Fluid' ELSE 'Non_Fluid' END,
  'Unit ' || TO_CHAR(1 + MOD(TRUNC(m_action / 100), 3)),
  'Region ' || TO_CHAR(1 + MOD(TRUNC(m_product / 100), 8)),
  CASE WHEN MOD(TRUNC(m_promise / 30), 100) < 80 THEN 'On Track' ELSE 'Supplier Delay' END,
  CASE WHEN MOD(TRUNC(m_time / 200), 100) < 10 THEN 'YES' ELSE 'NO' END,
  '-',
  TO_CHAR(MOD(m_time, 10)),
  TO_CHAR(MOD(TRUNC(m_time / 10), 20)),
  -- 99 prefix keeps these clear of real UK company numbers
  TO_CHAR(99000000 + company_no * 4973),
  'Test Company ' || TO_CHAR(company_no),
  'SAC' || TO_CHAR(100 + MOD(company_no * 37, 900)),
  'REF-' || TO_CHAR(10000000 + MOD(n*6700417 + 7777777, 89999999))
FROM dated;

COMMIT;

-- 4. Trigger: stamp updated_at with UTC on every update
CREATE OR REPLACE TRIGGER orders_set_updated_at
BEFORE UPDATE ON orders
FOR EACH ROW
BEGIN
  :NEW.updated_at := SYS_EXTRACT_UTC(SYSTIMESTAMP);
END;
/

-- 5. Trigger test. Prints PASS, then undoes its own change.
DECLARE
  v_before orders.updated_at%TYPE;
  v_after  orders.updated_at%TYPE;
BEGIN
  SELECT updated_at INTO v_before FROM orders WHERE order_id = 1;
  UPDATE orders SET partner = partner WHERE order_id = 1
  RETURNING updated_at INTO v_after;
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Trigger test: '
    || CASE WHEN v_after > v_before THEN 'PASS' ELSE 'FAIL' END);
END;
/

-- 6. Checks. Every row should say PASS.
WITH o AS (
  SELECT t.*,
         TO_DATE(created DEFAULT NULL ON CONVERSION ERROR,
                 'DD-Mon-YY', 'NLS_DATE_LANGUAGE=ENGLISH') AS created_dt,
         TO_DATE(promise_date DEFAULT NULL ON CONVERSION ERROR,
                 'DD-Mon-YY', 'NLS_DATE_LANGUAGE=ENGLISH') AS promise_dt
  FROM orders t
),
checks AS (
  SELECT 1 AS id, 'Total rows' AS check_name, 3000 AS expected, COUNT(*) AS actual FROM o
  UNION ALL SELECT 2, 'Unique order_id', 3000, COUNT(DISTINCT order_id) FROM o
  UNION ALL SELECT 3, 'Unique order_num after TRIM', 3000, COUNT(DISTINCT TRIM(order_num)) FROM o
  UNION ALL SELECT 4, 'Status Open', 1500, COUNT(*) FROM o WHERE curr_order_status = 'Open'
  UNION ALL SELECT 5, 'Status Closed', 750, COUNT(*) FROM o WHERE curr_order_status = 'Closed'
  UNION ALL SELECT 6, 'Status Cancelled', 750, COUNT(*) FROM o WHERE curr_order_status = 'Cancelled'
  UNION ALL SELECT 7, 'service_num is a dash', 600, COUNT(*) FROM o WHERE service_num = '-'
  UNION ALL SELECT 8, 'DQ1 promise_date before created', 30, COUNT(*) FROM o WHERE promise_dt < created_dt
  UNION ALL SELECT 9, 'DQ2 Closed but In Progress', 30, COUNT(*) FROM o
    WHERE curr_order_status = 'Closed' AND curr_order_sub_status = 'In Progress'
  UNION ALL SELECT 10, 'DQ3 order_num has a space', 30, COUNT(*) FROM o WHERE order_num != TRIM(order_num)
  UNION ALL SELECT 11, 'DQ4 created is not a real date', 15, COUNT(*) FROM o WHERE created_dt IS NULL
  UNION ALL SELECT 12, 'Broken rule: category v technology', 0, COUNT(*) FROM o
    WHERE NOT ((product_category = 'Lines' AND technology = 'PSTN')
            OR (product_category = 'Broadband' AND technology IN ('FTTP', 'SOGEA')))
  UNION ALL SELECT 13, 'Broken rule: other status mismatch', 0, COUNT(*) FROM o
    WHERE NOT ((curr_order_status = 'Open' AND curr_order_sub_status = 'In Progress')
            OR (curr_order_status = 'Closed' AND curr_order_sub_status IN ('Completed', 'In Progress'))
            OR (curr_order_status = 'Cancelled' AND curr_order_sub_status = 'Cancelled'))
  UNION ALL SELECT 14, 'Broken rule: promise over 29 days', 0, COUNT(*) FROM o WHERE promise_dt - created_dt > 29
  UNION ALL SELECT 15, 'Different le_code values', 200, COUNT(DISTINCT le_code) FROM o
  UNION ALL SELECT 16, 'Different le_code + le_name pairs', 200,
    COUNT(DISTINCT le_code || '|' || le_name) FROM o
)
SELECT id, check_name, expected, actual,
       CASE WHEN expected = actual THEN 'PASS' ELSE 'FAIL' END AS result
FROM checks
ORDER BY id;

-- 7. Rows per status and sub-status.
--    Expected: Open/In Progress 1500, Closed/Completed 720,
--              Closed/In Progress 30, Cancelled/Cancelled 750
SELECT curr_order_status, curr_order_sub_status, COUNT(*) AS row_count
FROM orders
GROUP BY curr_order_status, curr_order_sub_status
ORDER BY curr_order_status, curr_order_sub_status;

-- 8. Average orders per day. Expected: weekdays about twice the weekend figure
SELECT day_type, COUNT(*) AS order_count,
       ROUND(COUNT(*) / COUNT(DISTINCT created_dt), 1) AS orders_per_day
FROM (
  SELECT created_dt,
         CASE WHEN created_dt - TRUNC(created_dt, 'IW') >= 5
              THEN 'Weekend' ELSE 'Weekday' END AS day_type
  FROM (
    SELECT TO_DATE(created DEFAULT NULL ON CONVERSION ERROR,
                   'DD-Mon-YY', 'NLS_DATE_LANGUAGE=ENGLISH') AS created_dt
    FROM orders
  )
  WHERE created_dt IS NOT NULL
)
GROUP BY day_type
ORDER BY day_type;

-- 9. Five biggest companies. Expected: 513, 133, 94, 74, 63
SELECT le_code, le_name, COUNT(*) AS order_count
FROM orders
GROUP BY le_code, le_name
ORDER BY order_count DESC, le_code
FETCH FIRST 5 ROWS ONLY;

WHENEVER SQLERROR CONTINUE
