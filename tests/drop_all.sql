-- =====================================================================
-- Yet to Ride: drop_all.sql
-- Removes every Yet to Ride object from the current schema so
-- master.sql can rebuild from scratch. master.sql runs this first.
--
-- Safe to run any number of times: each drop is wrapped in exception
-- handling, so an object that is already gone is skipped, not an error.
-- Only "does not exist" errors are skipped; anything else is reported.
--
-- Also removes objects from earlier versions of the project
-- (INVENTORY_LOCATION, V_DAY_OF_WEEK_AVAILABILITY), so an old schema
-- can be rebuilt without leftovers.
--
-- Run as YETTORIDE, never as ADMIN.
-- =====================================================================
SET SERVEROUTPUT ON

-- drop_object below is a local helper inside this anonymous block. It
-- exists only while the block runs and is never stored in the database,
-- so the schema still has no procedures (verify_build.sql check 7).
DECLARE
    PROCEDURE drop_object (p_type IN VARCHAR2, p_name IN VARCHAR2) IS
        v_sql VARCHAR2(400);
    BEGIN
        v_sql := 'DROP ' || p_type || ' ' || p_name;
        -- CASCADE CONSTRAINTS removes foreign keys pointing at the table;
        -- PURGE skips the recycle bin, so the names are free immediately.
        IF p_type = 'TABLE' THEN
            v_sql := v_sql || ' CASCADE CONSTRAINTS PURGE';
        END IF;
        EXECUTE IMMEDIATE v_sql;
        DBMS_OUTPUT.PUT_LINE('Dropped ' || p_type || ' ' || p_name);
    EXCEPTION
        WHEN OTHERS THEN
            -- -942  table or view does not exist
            -- -4080 trigger does not exist
            -- -1418 index does not exist
            IF SQLCODE IN (-942, -4080, -1418) THEN
                DBMS_OUTPUT.PUT_LINE('Skipped ' || p_type || ' ' || p_name || ' (not there)');
            ELSE
                RAISE;
            END IF;
    END drop_object;
BEGIN
    -- Views first (they depend on the tables)
    drop_object('VIEW', 'V_STATION_AVAILABILITY');
    drop_object('VIEW', 'V_CUSTOMER_ACTIVE_BOOKING');
    drop_object('VIEW', 'V_STATION_FREE_DOCKS');
    drop_object('VIEW', 'V_BIKE_AVAILABILITY');
    drop_object('VIEW', 'V_CUSTOMER_BOOKING_HISTORY');
    drop_object('VIEW', 'V_OPEN_BOOKINGS');
    drop_object('VIEW', 'V_BIKE_USAGE');
    drop_object('VIEW', 'V_DAY_OF_WEEK_AVAILABILITY');   -- earlier version

    -- Triggers (dropping BOOKING would remove them too; done
    -- explicitly so the output shows them)
    drop_object('TRIGGER', 'TRG_BOOKING_VALIDATE');
    drop_object('TRIGGER', 'TRG_BOOKING_SYNC_BIKE');

    -- The function-based index (also removed with BOOKING)
    drop_object('INDEX', 'UX_BOOKING_ONE_OPEN');

    -- Tables, children before parents. Each identity column's system
    -- sequence is removed with its table.
    drop_object('TABLE', 'BOOKING_AUDIT');
    drop_object('TABLE', 'BOOKING');
    drop_object('TABLE', 'BIKE');
    drop_object('TABLE', 'INVENTORY_LOCATION');           -- earlier version
    drop_object('TABLE', 'STATION');
    drop_object('TABLE', 'CUSTOMER');
END;
/

PROMPT Expect: no rows (nothing from the project is left)
SELECT OBJECT_TYPE, OBJECT_NAME
  FROM USER_OBJECTS
 WHERE OBJECT_NAME IN ('CUSTOMER', 'STATION', 'BIKE', 'BOOKING', 'BOOKING_AUDIT',
                       'INVENTORY_LOCATION', 'UX_BOOKING_ONE_OPEN',
                       'TRG_BOOKING_VALIDATE', 'TRG_BOOKING_SYNC_BIKE')
    OR OBJECT_NAME LIKE 'V\_%' ESCAPE '\';
