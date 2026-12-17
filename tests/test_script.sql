-- =====================================================================
-- Yet to Ride: tests/test_script.sql
-- Happy path (H1-H6) and negative tests (N1-N17) from the test plan in the
-- design document. Run after master.sql has built and loaded the schema.
--
-- The project has no stored procedures. Every action here is a plain
-- INSERT or UPDATE, exactly like the scripts in flows/. Some steps sit in
-- short anonymous BEGIN ... END blocks only to hold a value or catch an
-- error; these blocks are not stored in the database.
--
-- Output goes to test_results.txt (the evidence file). In SQL Developer,
-- run with Run Script (F5). To choose where the file is saved, change the
-- SPOOL line to a full path, for example:
--   SPOOL C:\Projects\YetToRide\evidence\test_results.txt
--
-- Negative tests print PASS when the expected error is raised, then
-- ROLLBACK. Row counts are printed before and after the negative tests
-- to show that no rejected action left a partial write behind.
--
-- The happy path waits 2 seconds between steps with DBMS_SESSION.SLEEP,
-- because Oracle DATE stores whole seconds and pickup must be strictly
-- after booking. On Oracle versions before 18c, use DBMS_LOCK.SLEEP.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SET LINESIZE 220
SET PAGESIZE 100
SPOOL test_results.txt

VARIABLE v_booking  NUMBER
VARIABLE v_booking2 NUMBER

PROMPT ================================================================
PROMPT HAPPY PATH
PROMPT ================================================================

PROMPT --- H1: register a new GUEST customer
INSERT INTO CUSTOMER (FIRST_NAME, LAST_NAME, EMAIL, PHONE, MEMBERSHIP_TYPE)
VALUES ('Test', 'Rider', 'test.rider@example.com', '617-555-0199', 'GUEST');
COMMIT;
SELECT CUSTOMER_ID, FIRST_NAME, LAST_NAME, MEMBERSHIP_TYPE, CREATED_DATE
  FROM CUSTOMER WHERE EMAIL = 'test.rider@example.com';

PROMPT --- Before H2: the new customer can book (expect ACTIVE_BOOKINGS 0, CAN_BOOK YES)
SELECT * FROM V_CUSTOMER_ACTIVE_BOOKING
 WHERE CUSTOMER_ID = (SELECT CUSTOMER_ID FROM CUSTOMER WHERE EMAIL = 'test.rider@example.com');
PROMPT --- Station 1 before H2
SELECT * FROM V_STATION_AVAILABILITY WHERE STATION_ID = 1;
SELECT * FROM V_STATION_FREE_DOCKS WHERE STATION_ID = 1;

PROMPT --- H2: book an AVAILABLE bike at station 1 (plain INSERT, as in flows/book_bike.sql)
DECLARE
    v_customer CUSTOMER.CUSTOMER_ID%TYPE;
    v_bike     BIKE.BIKE_ID%TYPE;
BEGIN
    SELECT CUSTOMER_ID INTO v_customer
      FROM CUSTOMER WHERE EMAIL = 'test.rider@example.com';
    SELECT MIN(BIKE_ID) INTO v_bike
      FROM BIKE WHERE CURRENT_STATION_ID = 1 AND BIKE_STATUS = 'AVAILABLE';
    INSERT INTO BOOKING (CUSTOMER_ID, BIKE_ID, PICKUP_STATION_ID)
    VALUES (v_customer, v_bike, 1)
    RETURNING BOOKING_ID INTO :v_booking;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('H2 booked: booking ' || :v_booking || ', bike ' || v_bike);
END;
/
PROMPT Expect: BOOKED, pickup and drop-off columns null
SELECT BOOKING_ID, BIKE_ID, PICKUP_STATION_ID, BOOKING_STATUS, PICKUP_TIME, DROPOFF_TIME, DROPOFF_STATION_ID
  FROM BOOKING WHERE BOOKING_ID = :v_booking;
PROMPT Expect: bike BOOKED and still at station 1, IS_AVAILABLE NO, IS_BOOKED YES
SELECT v.BIKE_ID, v.BIKE_TYPE, v.IS_ELECTRIC, v.BIKE_STATUS, v.IS_AVAILABLE, v.IS_BOOKED, v.CURRENT_STATION, v.RIDER_NAME
  FROM V_BIKE_AVAILABILITY v JOIN BOOKING bk ON bk.BIKE_ID = v.BIKE_ID
 WHERE bk.BOOKING_ID = :v_booking;
PROMPT Expect: one audit row, NULL -> BOOKED
SELECT BOOKING_ID, OLD_STATUS, NEW_STATUS, CHANGED_BY FROM BOOKING_AUDIT
 WHERE BOOKING_ID = :v_booking ORDER BY BOOKING_AUDIT_ID;
PROMPT Expect: the booking is listed in V_OPEN_BOOKINGS
SELECT * FROM V_OPEN_BOOKINGS WHERE BOOKING_ID = :v_booking;
PROMPT Expect: BIKES_AVAILABLE down by one and the bike gone from AVAILABLE_BIKE_IDS; FREE_DOCKS unchanged
SELECT * FROM V_STATION_AVAILABILITY WHERE STATION_ID = 1;
SELECT * FROM V_STATION_FREE_DOCKS WHERE STATION_ID = 1;
PROMPT Expect: the customer now has ACTIVE_BOOKINGS 1 and CAN_BOOK NO
SELECT * FROM V_CUSTOMER_ACTIVE_BOOKING
 WHERE CUSTOMER_ID = (SELECT CUSTOMER_ID FROM BOOKING WHERE BOOKING_ID = :v_booking);

PROMPT --- H3: pick up the bike (2 seconds later; plain UPDATE, as in flows/pickup_bike.sql)
BEGIN
    DBMS_SESSION.SLEEP(2);
END;
/
UPDATE BOOKING SET BOOKING_STATUS = 'ACTIVE', PICKUP_TIME = SYSDATE WHERE BOOKING_ID = :v_booking;
COMMIT;
PROMPT Expect: ACTIVE with PICKUP_TIME set
SELECT BOOKING_ID, BOOKING_STATUS, BOOKING_TIME, PICKUP_TIME FROM BOOKING WHERE BOOKING_ID = :v_booking;
PROMPT Expect: bike IN_USE, IS_IN_USE YES, CURRENT_STATION 'On a ride'
SELECT v.BIKE_ID, v.BIKE_STATUS, v.IS_IN_USE, v.CURRENT_STATION_ID, v.CURRENT_STATION, v.BOOKED_FROM_STATION
  FROM V_BIKE_AVAILABILITY v JOIN BOOKING bk ON bk.BIKE_ID = v.BIKE_ID
 WHERE bk.BOOKING_ID = :v_booking;
PROMPT Expect: FREE_DOCKS at station 1 up by one
SELECT * FROM V_STATION_FREE_DOCKS WHERE STATION_ID = 1;

PROMPT --- Station 3 before H4
SELECT * FROM V_STATION_FREE_DOCKS WHERE STATION_ID = 3;

PROMPT --- H4: drop off at station 3 (2 seconds later; plain UPDATE, as in flows/dropoff_bike.sql)
BEGIN
    DBMS_SESSION.SLEEP(2);
END;
/
UPDATE BOOKING
   SET BOOKING_STATUS = 'COMPLETED', DROPOFF_STATION_ID = 3, DROPOFF_TIME = SYSDATE
 WHERE BOOKING_ID = :v_booking;
COMMIT;
PROMPT Expect: COMPLETED with drop-off station 3 and time set
SELECT BOOKING_ID, BOOKING_STATUS, DROPOFF_STATION_ID, DROPOFF_TIME FROM BOOKING WHERE BOOKING_ID = :v_booking;
PROMPT Expect: bike AVAILABLE at station 3, IS_AVAILABLE YES, IS_IN_USE NO
SELECT v.BIKE_ID, v.BIKE_STATUS, v.IS_AVAILABLE, v.IS_IN_USE, v.CURRENT_STATION
  FROM V_BIKE_AVAILABILITY v JOIN BOOKING bk ON bk.BIKE_ID = v.BIKE_ID
 WHERE bk.BOOKING_ID = :v_booking;
PROMPT Expect: FREE_DOCKS at station 3 down by one; the bike now in station 3's AVAILABLE_BIKE_IDS
SELECT * FROM V_STATION_FREE_DOCKS WHERE STATION_ID = 3;
SELECT * FROM V_STATION_AVAILABILITY WHERE STATION_ID = 3;
PROMPT Expect: ride finished, so the customer can book again (ACTIVE_BOOKINGS 0, CAN_BOOK YES)
SELECT * FROM V_CUSTOMER_ACTIVE_BOOKING
 WHERE CUSTOMER_ID = (SELECT CUSTOMER_ID FROM BOOKING WHERE BOOKING_ID = :v_booking);
PROMPT Expect: three audit rows NULL -> BOOKED -> ACTIVE -> COMPLETED
SELECT BOOKING_ID, OLD_STATUS, NEW_STATUS FROM BOOKING_AUDIT
 WHERE BOOKING_ID = :v_booking ORDER BY BOOKING_AUDIT_ID;
PROMPT Expect: RIDE_MINUTES shown (0 for a 2-second ride)
SELECT CUSTOMER_NAME, BOOKING_ID, PICKUP_STATION_NAME, DROPOFF_STATION_NAME, RIDE_MINUTES, BOOKING_STATUS
  FROM V_CUSTOMER_BOOKING_HISTORY WHERE BOOKING_ID = :v_booking;

PROMPT --- H5: book a bike for customer 4 at station 2, then cancel it straight away (within 5 minutes)
DECLARE
    v_bike BIKE.BIKE_ID%TYPE;
BEGIN
    SELECT MIN(BIKE_ID) INTO v_bike
      FROM BIKE WHERE CURRENT_STATION_ID = 2 AND BIKE_STATUS = 'AVAILABLE';
    INSERT INTO BOOKING (CUSTOMER_ID, BIKE_ID, PICKUP_STATION_ID)
    VALUES (4, v_bike, 2)
    RETURNING BOOKING_ID INTO :v_booking2;
    UPDATE BOOKING SET BOOKING_STATUS = 'CANCELLED' WHERE BOOKING_ID = :v_booking2;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('H5 booked and cancelled: booking ' || :v_booking2);
END;
/
PROMPT Expect: CANCELLED; bike AVAILABLE at station 2
SELECT bk.BOOKING_ID, bk.BOOKING_STATUS, b.BIKE_ID, b.BIKE_STATUS, b.CURRENT_STATION_ID
  FROM BOOKING bk JOIN BIKE b ON b.BIKE_ID = bk.BIKE_ID
 WHERE bk.BOOKING_ID = :v_booking2;
PROMPT Expect: two audit rows NULL -> BOOKED -> CANCELLED
SELECT BOOKING_ID, OLD_STATUS, NEW_STATUS FROM BOOKING_AUDIT
 WHERE BOOKING_ID = :v_booking2 ORDER BY BOOKING_AUDIT_ID;

PROMPT --- H6: all seven views
PROMPT V_STATION_AVAILABILITY (professor's view 1: available bikes per station)
SELECT * FROM V_STATION_AVAILABILITY ORDER BY STATION_ID;
PROMPT V_CUSTOMER_ACTIVE_BOOKING (professor's view 2: can each customer book?)
SELECT * FROM V_CUSTOMER_ACTIVE_BOOKING ORDER BY CUSTOMER_ID;
PROMPT V_STATION_FREE_DOCKS (professor's view 3: free docks, can a bike be returned?)
SELECT * FROM V_STATION_FREE_DOCKS ORDER BY STATION_ID;
PROMPT Check: CAN_BOOK is NO exactly for customers with an open booking (expect no rows)
SELECT v.CUSTOMER_ID, v.ACTIVE_BOOKINGS, v.CAN_BOOK FROM V_CUSTOMER_ACTIVE_BOOKING v
 WHERE (v.CAN_BOOK = 'NO'  AND NOT EXISTS (SELECT 1 FROM BOOKING bk WHERE bk.CUSTOMER_ID = v.CUSTOMER_ID
                                          AND bk.BOOKING_STATUS IN ('BOOKED', 'ACTIVE')))
    OR (v.CAN_BOOK = 'YES' AND EXISTS     (SELECT 1 FROM BOOKING bk WHERE bk.CUSTOMER_ID = v.CUSTOMER_ID
                                          AND bk.BOOKING_STATUS IN ('BOOKED', 'ACTIVE')));
PROMPT Check: the station counts match V_BIKE_AVAILABILITY (expect no rows)
SELECT sa.STATION_ID, sa.BIKES_AVAILABLE FROM V_STATION_AVAILABILITY sa
 WHERE sa.BIKES_AVAILABLE <> (SELECT COUNT(*) FROM V_BIKE_AVAILABILITY ba
                               WHERE ba.CURRENT_STATION_ID = sa.STATION_ID AND ba.IS_AVAILABLE = 'YES');
PROMPT V_CUSTOMER_BOOKING_HISTORY
SELECT * FROM V_CUSTOMER_BOOKING_HISTORY ORDER BY CUSTOMER_ID, BOOKING_ID;
PROMPT V_OPEN_BOOKINGS (expect only BOOKED and ACTIVE rows)
SELECT * FROM V_OPEN_BOOKINGS ORDER BY BOOKING_ID;
PROMPT V_BIKE_USAGE (status counts add up to TOTAL_BOOKINGS)
SELECT * FROM V_BIKE_USAGE ORDER BY BIKE_ID;
PROMPT V_BIKE_AVAILABILITY (one row per bike, with YES/NO flags)
SELECT * FROM V_BIKE_AVAILABILITY ORDER BY BIKE_ID;
PROMPT Check: IS_IN_USE is YES exactly for IN_USE bikes (expect no rows)
SELECT BIKE_ID, BIKE_STATUS, IS_IN_USE FROM V_BIKE_AVAILABILITY
 WHERE (BIKE_STATUS = 'IN_USE' AND IS_IN_USE <> 'YES') OR (BIKE_STATUS <> 'IN_USE' AND IS_IN_USE <> 'NO');
PROMPT Check: IS_ELECTRIC is YES exactly for ELECTRIC bikes (expect no rows)
SELECT BIKE_ID, BIKE_TYPE, IS_ELECTRIC FROM V_BIKE_AVAILABILITY
 WHERE (BIKE_TYPE = 'ELECTRIC' AND IS_ELECTRIC <> 'YES') OR (BIKE_TYPE <> 'ELECTRIC' AND IS_ELECTRIC <> 'NO');
PROMPT Check: no MAINTENANCE bike is shown as available (expect no rows)
SELECT BIKE_ID, BIKE_STATUS, IS_IN_MAINTENANCE, IS_AVAILABLE FROM V_BIKE_AVAILABILITY
 WHERE IS_IN_MAINTENANCE = 'YES' AND IS_AVAILABLE = 'YES';
PROMPT Check: IS_AVAILABLE is YES exactly for AVAILABLE bikes at ACTIVE stations (expect no rows)
SELECT BIKE_ID, BIKE_STATUS, STATION_STATUS, IS_AVAILABLE FROM V_BIKE_AVAILABILITY
 WHERE (BIKE_STATUS = 'AVAILABLE' AND STATION_STATUS = 'ACTIVE' AND IS_AVAILABLE <> 'YES')
    OR (NOT (BIKE_STATUS = 'AVAILABLE' AND NVL(STATION_STATUS, 'X') = 'ACTIVE') AND IS_AVAILABLE <> 'NO');
PROMPT Check: bikes at an INACTIVE station are not available (station 4 set INACTIVE, then rolled back)
UPDATE STATION SET STATION_STATUS = 'INACTIVE' WHERE STATION_ID = 4;
PROMPT Expect: every bike at station 4 shows IS_AVAILABLE NO
SELECT BIKE_ID, BIKE_STATUS, CURRENT_STATION, STATION_STATUS, IS_AVAILABLE
  FROM V_BIKE_AVAILABILITY WHERE CURRENT_STATION_ID = 4 ORDER BY BIKE_ID;
ROLLBACK;
PROMPT Check: any bike whose status counts do not add up (expect no rows)
SELECT BIKE_ID FROM V_BIKE_USAGE
 WHERE BOOKED_COUNT + ACTIVE_COUNT + COMPLETED_COUNT + CANCELLED_COUNT <> TOTAL_BOOKINGS;

PROMPT ================================================================
PROMPT NEGATIVE TESTS
PROMPT ================================================================

PROMPT Row counts BEFORE the negative tests
SELECT 'BOOKINGS' AS ITEM, COUNT(*) AS ROW_COUNT FROM BOOKING
UNION ALL SELECT 'BIKES',      COUNT(*) FROM BIKE
UNION ALL SELECT 'AUDIT_ROWS', COUNT(*) FROM BOOKING_AUDIT
UNION ALL SELECT 'STATIONS',   COUNT(*) FROM STATION
UNION ALL SELECT 'CUSTOMERS',  COUNT(*) FROM CUSTOMER;

PROMPT --- N1: Register a customer with an email already in use (expect ORA-00001)
DECLARE
    v_id NUMBER;
BEGIN
    INSERT INTO CUSTOMER (FIRST_NAME, LAST_NAME, EMAIL, PHONE, MEMBERSHIP_TYPE)
    VALUES ('Copy', 'Cat', 'aisha.patel@example.com', '617-555-0198', 'GUEST');
    DBMS_OUTPUT.PUT_LINE('N1 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -1 THEN
            DBMS_OUTPUT.PUT_LINE('N1 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N1 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N2: Insert a station with CAPACITY = 0 (expect ORA-02290)
DECLARE
    v_id NUMBER;
BEGIN
    INSERT INTO STATION (STATION_NAME, ADDRESS, CAPACITY)
    VALUES ('Zero Dock Station', '1 Test St, Boston, MA 02116', 0);
    DBMS_OUTPUT.PUT_LINE('N2 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -2290 THEN
            DBMS_OUTPUT.PUT_LINE('N2 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N2 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N3: Book bike 6 for customer 3, who already has an open booking (expect ORA-00001)
DECLARE
    v_id NUMBER;
BEGIN
    INSERT INTO BOOKING (CUSTOMER_ID, BIKE_ID, PICKUP_STATION_ID) VALUES (3, 6, 1);
    DBMS_OUTPUT.PUT_LINE('N3 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -1 THEN
            DBMS_OUTPUT.PUT_LINE('N3 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N3 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N4: Book bike 19, which is in MAINTENANCE at station 4 (expect ORA-20003)
DECLARE
    v_id NUMBER;
BEGIN
    INSERT INTO BOOKING (CUSTOMER_ID, BIKE_ID, PICKUP_STATION_ID) VALUES (7, 19, 4);
    DBMS_OUTPUT.PUT_LINE('N4 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20003 THEN
            DBMS_OUTPUT.PUT_LINE('N4 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N4 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N5: Book bike 9 (docked at station 2) with pickup station 1 (expect ORA-20005)
DECLARE
    v_id NUMBER;
BEGIN
    INSERT INTO BOOKING (CUSTOMER_ID, BIKE_ID, PICKUP_STATION_ID) VALUES (7, 9, 1);
    DBMS_OUTPUT.PUT_LINE('N5 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20005 THEN
            DBMS_OUTPUT.PUT_LINE('N5 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N5 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N6: Book bike 2 at station 4 after setting the station INACTIVE (expect ORA-20002)
DECLARE
    v_id NUMBER;
BEGIN
    UPDATE STATION SET STATION_STATUS = 'INACTIVE' WHERE STATION_ID = 4;
    INSERT INTO BOOKING (CUSTOMER_ID, BIKE_ID, PICKUP_STATION_ID) VALUES (7, 2, 4);
    DBMS_OUTPUT.PUT_LINE('N6 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20002 THEN
            DBMS_OUTPUT.PUT_LINE('N6 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N6 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N7: Drop off active booking 13 at station 5, which is full (expect ORA-20008)
DECLARE
    v_id NUMBER;
BEGIN
    UPDATE BOOKING
       SET BOOKING_STATUS = 'COMPLETED', DROPOFF_STATION_ID = 5, DROPOFF_TIME = SYSDATE
     WHERE BOOKING_ID = 13;
    DBMS_OUTPUT.PUT_LINE('N7 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20008 THEN
            DBMS_OUTPUT.PUT_LINE('N7 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N7 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N8: Drop off active booking 12 at station 3 after setting it INACTIVE (expect ORA-20007)
DECLARE
    v_id NUMBER;
BEGIN
    UPDATE STATION SET STATION_STATUS = 'INACTIVE' WHERE STATION_ID = 3;
    UPDATE BOOKING
       SET BOOKING_STATUS = 'COMPLETED', DROPOFF_STATION_ID = 3, DROPOFF_TIME = SYSDATE
     WHERE BOOKING_ID = 12;
    DBMS_OUTPUT.PUT_LINE('N8 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20007 THEN
            DBMS_OUTPUT.PUT_LINE('N8 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N8 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N9: Change COMPLETED booking 1 back to ACTIVE (expect ORA-20006)
DECLARE
    v_id NUMBER;
BEGIN
    UPDATE BOOKING SET BOOKING_STATUS = 'ACTIVE' WHERE BOOKING_ID = 1;
    DBMS_OUTPUT.PUT_LINE('N9 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20006 THEN
            DBMS_OUTPUT.PUT_LINE('N9 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N9 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N10: Insert a booking with status COMPLETED (expect ORA-20001)
DECLARE
    v_id NUMBER;
BEGIN
    INSERT INTO BOOKING (CUSTOMER_ID, BIKE_ID, PICKUP_STATION_ID, DROPOFF_STATION_ID,
                         BOOKING_TIME, PICKUP_TIME, DROPOFF_TIME, BOOKING_STATUS)
    VALUES (7, 6, 1, 2, SYSDATE - 1/24, SYSDATE - 0.5/24, SYSDATE, 'COMPLETED');
    DBMS_OUTPUT.PUT_LINE('N10 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20001 THEN
            DBMS_OUTPUT.PUT_LINE('N10 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N10 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N11: On completed booking 1, set DROPOFF_TIME earlier than PICKUP_TIME (expect ORA-02290)
DECLARE
    v_id NUMBER;
BEGIN
    UPDATE BOOKING SET DROPOFF_TIME = PICKUP_TIME - 1/24 WHERE BOOKING_ID = 1;
    DBMS_OUTPUT.PUT_LINE('N11 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -2290 THEN
            DBMS_OUTPUT.PUT_LINE('N11 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N11 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N12: Change bike 6 to BIKE_TYPE = 'CARGO' (expect ORA-02290)
DECLARE
    v_id NUMBER;
BEGIN
    UPDATE BIKE SET BIKE_TYPE = 'CARGO' WHERE BIKE_ID = 6;
    DBMS_OUTPUT.PUT_LINE('N12 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -2290 THEN
            DBMS_OUTPUT.PUT_LINE('N12 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N12 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N13: Change docked bike 6 to IN_USE without clearing its station (expect ORA-02290)
DECLARE
    v_id NUMBER;
BEGIN
    UPDATE BIKE SET BIKE_STATUS = 'IN_USE' WHERE BIKE_ID = 6;
    DBMS_OUTPUT.PUT_LINE('N13 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -2290 THEN
            DBMS_OUTPUT.PUT_LINE('N13 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N13 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N14: Book bike 15, which is already BOOKED at station 3 (expect ORA-20004)
DECLARE
    v_id NUMBER;
BEGIN
    INSERT INTO BOOKING (CUSTOMER_ID, BIKE_ID, PICKUP_STATION_ID) VALUES (7, 15, 3);
    DBMS_OUTPUT.PUT_LINE('N14 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20004 THEN
            DBMS_OUTPUT.PUT_LINE('N14 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N14 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N15: Pick up booking 14 with a pickup time before its booking time (expect ORA-02290)
DECLARE
    v_id NUMBER;
BEGIN
    UPDATE BOOKING
       SET BOOKING_STATUS = 'ACTIVE', PICKUP_TIME = BOOKING_TIME - 1/24
     WHERE BOOKING_ID = 14;
    DBMS_OUTPUT.PUT_LINE('N15 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -2290 THEN
            DBMS_OUTPUT.PUT_LINE('N15 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N15 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N16: Give active booking 12 a drop-off time without completing it (expect ORA-02290)
DECLARE
    v_id NUMBER;
BEGIN
    UPDATE BOOKING SET DROPOFF_TIME = SYSDATE WHERE BOOKING_ID = 12;
    DBMS_OUTPUT.PUT_LINE('N16 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -2290 THEN
            DBMS_OUTPUT.PUT_LINE('N16 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N16 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT --- N17: Cancel a booking made 10 minutes ago (expect ORA-20009)
DECLARE
    v_id NUMBER;
BEGIN
    INSERT INTO BOOKING (CUSTOMER_ID, BIKE_ID, PICKUP_STATION_ID, BOOKING_TIME)
    VALUES (7, 6, 1, SYSDATE - 10/1440)
    RETURNING BOOKING_ID INTO v_id;
    UPDATE BOOKING SET BOOKING_STATUS = 'CANCELLED' WHERE BOOKING_ID = v_id;
    DBMS_OUTPUT.PUT_LINE('N17 FAIL: no error was raised');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20009 THEN
            DBMS_OUTPUT.PUT_LINE('N17 PASS: ' || SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('N17 FAIL (unexpected error): ' || SQLERRM);
        END IF;
END;
/
ROLLBACK;

PROMPT Row counts AFTER the negative tests (expect the same as before)
SELECT 'BOOKINGS' AS ITEM, COUNT(*) AS ROW_COUNT FROM BOOKING
UNION ALL SELECT 'BIKES',      COUNT(*) FROM BIKE
UNION ALL SELECT 'AUDIT_ROWS', COUNT(*) FROM BOOKING_AUDIT
UNION ALL SELECT 'STATIONS',   COUNT(*) FROM STATION
UNION ALL SELECT 'CUSTOMERS',  COUNT(*) FROM CUSTOMER;

PROMPT Stations 3 and 4 are ACTIVE again after the ROLLBACKs (expect ACTIVE)
SELECT STATION_ID, STATION_STATUS FROM STATION WHERE STATION_ID IN (3, 4);

SPOOL OFF
