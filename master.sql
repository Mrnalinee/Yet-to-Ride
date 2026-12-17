-- =====================================================================
-- Yet to Ride: Blue Bikes Booking & Availability Management
-- DAMG6210 Fall 2026
-- master.sql: builds the whole database in order on a clean schema.
--
-- Run from the repository root:
--   SQLcl / SQL*Plus : sql user/password@service @master.sql
--   SQL Developer    : open master.sql and use Run Script (F5)
-- @@ runs each file relative to this script's folder.
--
-- Order:
--   1. ddl/       tables (parents before children), then the index
--   2. triggers/  both triggers (all business rules are checked here)
--   3. views/     seven views
--   4. dml/       sample data, after the triggers exist, so the triggers
--                 move every bike and write every audit row
--   5. recompile: objects marked INVALID by the identity resets
--   6. build check: expected row counts
--
-- flows/ holds the four business flows (book, cancel, pick up, drop off)
-- as plain SQL scripts. They change data, so master.sql does not run
-- them; run one yourself when you want to perform that flow.
-- The project uses no stored procedures, functions or packages.
--
-- Tests are run separately afterwards: @tests/test_script.sql
-- To rebuild on a schema that already has these objects, run
-- @drop_all.sql first.
-- =====================================================================
SET SERVEROUTPUT ON
SET ECHO OFF
SET DEFINE OFF

PROMPT ================================================================
PROMPT 1. DDL: tables and index
PROMPT ================================================================
@@ddl/customer.sql
@@ddl/station.sql
@@ddl/bike.sql
@@ddl/booking.sql
@@ddl/booking_audit.sql
@@ddl/ux_booking_one_open.sql

PROMPT ================================================================
PROMPT 2. Triggers
PROMPT ================================================================
@@triggers/trg_booking_validate.sql
@@triggers/trg_booking_sync_bike.sql

PROMPT ================================================================
PROMPT 3. Views
PROMPT ================================================================
@@views/v_station_availability.sql
@@views/v_customer_active_booking.sql
@@views/v_station_free_docks.sql
@@views/v_bike_availability.sql
@@views/v_customer_booking_history.sql
@@views/v_open_bookings.sql
@@views/v_bike_usage.sql

PROMPT ================================================================
PROMPT 4. DML: sample data
PROMPT ================================================================
@@dml/customer.sql
@@dml/station.sql
@@dml/bike.sql
@@dml/booking.sql

PROMPT ================================================================
PROMPT 5. Recompile
PROMPT ================================================================
-- The identity resets at the end of each dml/ script change the table
-- definitions, which marks the triggers and some views as
-- INVALID (needing a re-check). This recompiles only those objects, so
-- the build ends with every object VALID.
BEGIN
    DBMS_UTILITY.COMPILE_SCHEMA(schema => USER, compile_all => FALSE);
END;
/

PROMPT ================================================================
PROMPT 6. Build check
PROMPT ================================================================
PROMPT Expect: 10 customers, 5 stations, 25 bikes, 15 bookings, 37 audit rows
-- Each table is counted in its own SELECT, joined with UNION ALL.
-- (Nesting all the counts in one SELECT ... FROM DUAL can hang on some
-- Oracle cloud databases.)
SELECT 'CUSTOMERS' AS ITEM, COUNT(*) AS ROW_COUNT FROM CUSTOMER
UNION ALL SELECT 'STATIONS',   COUNT(*) FROM STATION
UNION ALL SELECT 'BIKES',      COUNT(*) FROM BIKE
UNION ALL SELECT 'BOOKINGS',   COUNT(*) FROM BOOKING
UNION ALL SELECT 'AUDIT_ROWS', COUNT(*) FROM BOOKING_AUDIT;

PROMPT Expect: no rows (every object compiled without errors)
SELECT OBJECT_TYPE, OBJECT_NAME, STATUS
  FROM USER_OBJECTS
 WHERE STATUS <> 'VALID'
   AND OBJECT_NAME IN ('TRG_BOOKING_VALIDATE', 'TRG_BOOKING_SYNC_BIKE',
                       'V_STATION_AVAILABILITY', 'V_CUSTOMER_BOOKING_HISTORY',
                       'V_OPEN_BOOKINGS', 'V_BIKE_USAGE',
                       'V_BIKE_AVAILABILITY', 'V_CUSTOMER_ACTIVE_BOOKING',
                       'V_STATION_FREE_DOCKS');

PROMPT Build complete. Check it with @tests/verify_build.sql, then run @tests/test_script.sql
