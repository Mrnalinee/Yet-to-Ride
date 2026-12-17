-- =====================================================================
-- Yet to Ride: tests/demo_script.sql
-- Live demo for the final presentation: 5 happy paths, 5 negative paths.
-- "Yet to Ride: what to say in the demo".
--
-- Happy paths COMMIT, like a real app. Negative paths FAIL with the error
-- shown: Oracle undoes a failed statement on its own, so nothing is saved.
--
-- "Demo rider" = the newest customer, registered in H1.
-- =====================================================================


-- PART 0: THE DATABASE AT A GLANCE (tables and views)

-- T0. How many rows each table holds
SELECT 'CUSTOMER' AS TABLE_NAME, COUNT(*) AS ROW_COUNT FROM CUSTOMER
UNION ALL SELECT 'STATION',       COUNT(*) FROM STATION
UNION ALL SELECT 'BIKE',          COUNT(*) FROM BIKE
UNION ALL SELECT 'BOOKING',       COUNT(*) FROM BOOKING
UNION ALL SELECT 'BOOKING_AUDIT', COUNT(*) FROM BOOKING_AUDIT;

-- T1. CUSTOMER: riders (EMAIL unique, MEMBERSHIP_TYPE GUEST or MEMBER)
SELECT * FROM CUSTOMER ORDER BY CUSTOMER_ID;

-- T2. STATION: docking stations (CAPACITY = docks, STATION_STATUS)
SELECT * FROM STATION ORDER BY STATION_ID;

-- T3. BIKE: every bike (an IN_USE bike has no CURRENT_STATION_ID)
SELECT * FROM BIKE ORDER BY BIKE_ID;

-- T4. BOOKING: every booking (drop-off columns empty until COMPLETED)
SELECT * FROM BOOKING ORDER BY BOOKING_ID;

-- T5. BOOKING_AUDIT: one row per status change (first row: OLD_STATUS empty)
SELECT BOOKING_AUDIT_ID, BOOKING_ID, OLD_STATUS, NEW_STATUS, CHANGED_BY,
       TO_CHAR(CHANGED_ON, 'YYYY-MM-DD HH24:MI:SS') AS CHANGED_ON
  FROM BOOKING_AUDIT ORDER BY BOOKING_AUDIT_ID;

-- V1. Which bikes are available at each station? 
SELECT * FROM V_STATION_AVAILABILITY ORDER BY STATION_ID;

-- V2. Does each customer have an active booking? Can they book? 
SELECT * FROM V_CUSTOMER_ACTIVE_BOOKING ORDER BY CUSTOMER_ID;

-- V3. How many docks are free? Can a bike be returned? 
SELECT * FROM V_STATION_FREE_DOCKS ORDER BY STATION_ID;

-- V4. Each bike: available, in maintenance, booked, in use? Where is it?
SELECT * FROM V_BIKE_AVAILABILITY ORDER BY BIKE_ID;

-- V5. Every booking with names instead of IDs, and ride length
SELECT * FROM V_CUSTOMER_BOOKING_HISTORY ORDER BY CUSTOMER_ID, BOOKING_ID;

-- V6. Bookings still in progress (BOOKED or ACTIVE) and how long they've been open
SELECT * FROM V_OPEN_BOOKINGS ORDER BY BOOKING_ID;

-- V7. How much each bike is used
SELECT * FROM V_BIKE_USAGE ORDER BY BIKE_ID;






-- PART 1: HAPPY PATHS

-- H0. Starting point: available bikes at every station
SELECT * FROM V_STATION_AVAILABILITY ORDER BY STATION_ID;

-- H1. REGISTER a new GUEST customer
--     The email includes the current time, so this works every run.
--     Expect: 1 row inserted

INSERT INTO CUSTOMER (FIRST_NAME, LAST_NAME, EMAIL, PHONE, MEMBERSHIP_TYPE)
VALUES ('Demo', 'Rider',
        'demo.rider.' || TO_CHAR(SYSDATE, 'YYYYMMDDHH24MISS') || '@example.com',
        '617-555-0199', 'GUEST');
COMMIT;

-- H1 check: Oracle generated the ID and CREATED_DATE
SELECT CUSTOMER_ID, FIRST_NAME, LAST_NAME, EMAIL, MEMBERSHIP_TYPE, CREATED_DATE
  FROM CUSTOMER
 WHERE CUSTOMER_ID = (SELECT MAX(CUSTOMER_ID) FROM CUSTOMER);

-- H1 check: the demo rider can book (ACTIVE_BOOKINGS 0, CAN_BOOK YES)
SELECT * FROM V_CUSTOMER_ACTIVE_BOOKING
 WHERE CUSTOMER_ID = (SELECT MAX(CUSTOMER_ID) FROM CUSTOMER);

-- H2. BOOK the first available bike at station 1 (Copley)
--     Same INSERT as flows/book_bike.sql.
--     Expect: 1 row inserted
--     If you get "0 rows inserted", station 1 has no available bike left.
--     from practice runs: change 1 to 2 here and in the H2 checks.

INSERT INTO BOOKING (CUSTOMER_ID, BIKE_ID, PICKUP_STATION_ID)
SELECT (SELECT MAX(CUSTOMER_ID) FROM CUSTOMER), b.BIKE_ID, 1
  FROM (SELECT MIN(BIKE_ID) AS BIKE_ID
          FROM BIKE
         WHERE CURRENT_STATION_ID = 1
           AND BIKE_STATUS = 'AVAILABLE') b
 WHERE b.BIKE_ID IS NOT NULL;
COMMIT;

-- H2 check: the booking is BOOKED; pickup and drop-off columns are empty
SELECT BOOKING_ID, BIKE_ID, PICKUP_STATION_ID, BOOKING_STATUS,
       PICKUP_TIME, DROPOFF_TIME, DROPOFF_STATION_ID
  FROM BOOKING
 WHERE CUSTOMER_ID = (SELECT MAX(CUSTOMER_ID) FROM CUSTOMER);

-- H2 check: the trigger made the bike BOOKED; it is still docked
SELECT BIKE_ID, BIKE_TYPE, BIKE_STATUS, IS_AVAILABLE, IS_BOOKED, CURRENT_STATION, RIDER_NAME
  FROM V_BIKE_AVAILABILITY
 WHERE OPEN_BOOKING_ID = (SELECT MAX(BOOKING_ID) FROM BOOKING
                           WHERE CUSTOMER_ID = (SELECT MAX(CUSTOMER_ID) FROM CUSTOMER));

-- H2 check: station 1 has one bike fewer available, same free docks
SELECT * FROM V_STATION_AVAILABILITY WHERE STATION_ID = 1;
SELECT * FROM V_STATION_FREE_DOCKS   WHERE STATION_ID = 1;

-- H2 check: the demo rider can no longer book (CAN_BOOK NO)
SELECT * FROM V_CUSTOMER_ACTIVE_BOOKING
 WHERE CUSTOMER_ID = (SELECT MAX(CUSTOMER_ID) FROM CUSTOMER);


-- H3. PICK UP the bike (same UPDATE as flows/pickup_bike.sql)
--     Wait a couple of seconds after H2: pickup must be after booking.
--     Expect: 1 row updated

UPDATE BOOKING
   SET BOOKING_STATUS = 'ACTIVE', PICKUP_TIME = SYSDATE
 WHERE CUSTOMER_ID = (SELECT MAX(CUSTOMER_ID) FROM CUSTOMER)
   AND BOOKING_STATUS = 'BOOKED';
COMMIT;

-- H3 check: the bike is IN_USE and shows 'On a ride'
SELECT BIKE_ID, BIKE_STATUS, IS_IN_USE, CURRENT_STATION, RIDER_NAME, BOOKED_FROM_STATION
  FROM V_BIKE_AVAILABILITY
 WHERE OPEN_BOOKING_ID = (SELECT MAX(BOOKING_ID) FROM BOOKING
                           WHERE CUSTOMER_ID = (SELECT MAX(CUSTOMER_ID) FROM CUSTOMER));

-- H3 check: station 1 gained a free dock
SELECT * FROM V_STATION_FREE_DOCKS WHERE STATION_ID = 1;

-- H4. DROP OFF at station 3, Boston Common
--     Expect: 1 row updated

UPDATE BOOKING
   SET BOOKING_STATUS = 'COMPLETED', DROPOFF_STATION_ID = 3, DROPOFF_TIME = SYSDATE
 WHERE CUSTOMER_ID = (SELECT MAX(CUSTOMER_ID) FROM CUSTOMER)
   AND BOOKING_STATUS = 'ACTIVE';
COMMIT;

-- H4 check: the bike is AVAILABLE at Boston Common
SELECT BIKE_ID, BIKE_STATUS, IS_AVAILABLE, IS_IN_USE, CURRENT_STATION
  FROM V_BIKE_AVAILABILITY
 WHERE BIKE_ID = (SELECT BIKE_ID FROM BOOKING
                   WHERE BOOKING_ID = (SELECT MAX(BOOKING_ID) FROM BOOKING
                                        WHERE CUSTOMER_ID = (SELECT MAX(CUSTOMER_ID) FROM CUSTOMER)));

-- H4 check: the demo rider can book again (CAN_BOOK YES)
SELECT * FROM V_CUSTOMER_ACTIVE_BOOKING
 WHERE CUSTOMER_ID = (SELECT MAX(CUSTOMER_ID) FROM CUSTOMER);

-- H4 check: audit trail (new) -> BOOKED -> ACTIVE -> COMPLETED
SELECT BOOKING_ID, NVL(OLD_STATUS, '(new)') AS OLD_STATUS, NEW_STATUS,
       CHANGED_BY, TO_CHAR(CHANGED_ON, 'HH24:MI:SS') AS CHANGED_AT
  FROM BOOKING_AUDIT
 WHERE BOOKING_ID = (SELECT MAX(BOOKING_ID) FROM BOOKING
                      WHERE CUSTOMER_ID = (SELECT MAX(CUSTOMER_ID) FROM CUSTOMER))
 ORDER BY BOOKING_AUDIT_ID;

-- H4 check: the ride in the history view, with its length
SELECT CUSTOMER_NAME, BOOKING_ID, PICKUP_STATION_NAME, DROPOFF_STATION_NAME,
       RIDE_MINUTES, BOOKING_STATUS
  FROM V_CUSTOMER_BOOKING_HISTORY
 WHERE CUSTOMER_ID = (SELECT MAX(CUSTOMER_ID) FROM CUSTOMER);


-- H5. BOOK AND CANCEL: Noah (customer 4) books the first available bike
--     at station 2, then cancels straight away (allowed within 5 minutes)
--     Expect: 1 row inserted, then 1 row updated

INSERT INTO BOOKING (CUSTOMER_ID, BIKE_ID, PICKUP_STATION_ID)
SELECT 4, MIN(BIKE_ID), 2
  FROM BIKE
 WHERE CURRENT_STATION_ID = 2 AND BIKE_STATUS = 'AVAILABLE'
HAVING MIN(BIKE_ID) IS NOT NULL;
COMMIT;

UPDATE BOOKING
   SET BOOKING_STATUS = 'CANCELLED'
 WHERE CUSTOMER_ID = 4 AND BOOKING_STATUS = 'BOOKED';
COMMIT;

-- H5 check: CANCELLED; the bike is AVAILABLE again at station 2
SELECT bk.BOOKING_ID, bk.BOOKING_STATUS, b.BIKE_ID, b.BIKE_STATUS, b.CURRENT_STATION_ID
  FROM BOOKING bk JOIN BIKE b ON b.BIKE_ID = bk.BIKE_ID
 WHERE bk.BOOKING_ID = (SELECT MAX(BOOKING_ID) FROM BOOKING WHERE CUSTOMER_ID = 4);

-- H5 check: audit trail (new) -> BOOKED -> CANCELLED
SELECT BOOKING_ID, NVL(OLD_STATUS, '(new)') AS OLD_STATUS, NEW_STATUS
  FROM BOOKING_AUDIT
 WHERE BOOKING_ID = (SELECT MAX(BOOKING_ID) FROM BOOKING WHERE CUSTOMER_ID = 4)
 ORDER BY BOOKING_AUDIT_ID;

-- H-after. The views again, now including the happy-path changes
--   Compare with Part 0: the demo rider appears, their bike is at
--   Boston Common, and the new bookings are in the history and usage.
SELECT * FROM V_STATION_AVAILABILITY     ORDER BY STATION_ID;               -- available bikes per station
SELECT * FROM V_CUSTOMER_ACTIVE_BOOKING  ORDER BY CUSTOMER_ID;              -- who can book
SELECT * FROM V_STATION_FREE_DOCKS       ORDER BY STATION_ID;               -- free docks, can a bike be returned
SELECT * FROM V_BIKE_AVAILABILITY        ORDER BY BIKE_ID;                  -- status and location of every bike
SELECT * FROM V_CUSTOMER_BOOKING_HISTORY ORDER BY CUSTOMER_ID, BOOKING_ID;  -- all bookings with names
SELECT * FROM V_OPEN_BOOKINGS            ORDER BY BOOKING_ID;               -- bookings still in progress
SELECT * FROM V_BIKE_USAGE               ORDER BY BIKE_ID;                  -- usage per bike






-- PART 2: NEGATIVE PATHS (every statement here must FAIL)
-- They use sample data that is still in place:
--   Sofia (3) and Daniel (10) are mid-ride (bookings 12 and 13)
--   Emma (5) holds booking 14, made well over 5 minutes ago
--   Bike 19 is in MAINTENANCE; station 5 (Fenway) is full
--   Booking 1 is COMPLETED


-- Row counts BEFORE (compare with Part 3)
SELECT 'BOOKINGS' AS ITEM, COUNT(*) AS ROW_COUNT FROM BOOKING
UNION ALL SELECT 'BIKES',      COUNT(*) FROM BIKE
UNION ALL SELECT 'AUDIT_ROWS', COUNT(*) FROM BOOKING_AUDIT
UNION ALL SELECT 'CUSTOMERS',  COUNT(*) FROM CUSTOMER;

-- N1. A customer books twice (BR1, unique index)
--     Sofia is mid-ride and tries to book an available bike
--     Expect: ORA-00001 unique constraint (UX_BOOKING_ONE_OPEN) violated
INSERT INTO BOOKING (CUSTOMER_ID, BIKE_ID, PICKUP_STATION_ID)
SELECT 3, BIKE_ID, CURRENT_STATION_ID
  FROM BIKE
 WHERE BIKE_ID = (SELECT MIN(BIKE_ID) FROM BIKE WHERE BIKE_STATUS = 'AVAILABLE');

-- N2. Booking a bike in maintenance (BR2, trigger)
--     Expect: ORA-20003 This bike is in maintenance and cannot be booked
INSERT INTO BOOKING (CUSTOMER_ID, BIKE_ID, PICKUP_STATION_ID) VALUES (7, 19, 4);

-- N3. Returning a bike to a full station (BR5, trigger)
--     Daniel drops off at Fenway: 5 docks, 5 bikes
--     Expect: ORA-20008 The drop-off station has no free dock
UPDATE BOOKING
   SET BOOKING_STATUS = 'COMPLETED', DROPOFF_STATION_ID = 5, DROPOFF_TIME = SYSDATE
 WHERE BOOKING_ID = 13;

-- N4. Cancelling more than 5 minutes after booking (BR3, trigger)
--     Expect: ORA-20009 A booking can only be cancelled within 5 minutes of booking
UPDATE BOOKING SET BOOKING_STATUS = 'CANCELLED' WHERE BOOKING_ID = 14;

-- N5. A ride that ends before it starts (BR6, CHECK constraint)
--     The status doesn't change, so the triggers don't fire
--     Expect: ORA-02290 check constraint (CK_BOOKING_DROPOFF_TIME) violated
UPDATE BOOKING SET DROPOFF_TIME = PICKUP_TIME - 1/24 WHERE BOOKING_ID = 1;






-- PART 3: PROOF THAT NOTHING WAS SAVED


-- P1. Row counts AFTER (expect the same as before N1)
SELECT 'BOOKINGS' AS ITEM, COUNT(*) AS ROW_COUNT FROM BOOKING
UNION ALL SELECT 'BIKES',      COUNT(*) FROM BIKE
UNION ALL SELECT 'AUDIT_ROWS', COUNT(*) FROM BOOKING_AUDIT
UNION ALL SELECT 'CUSTOMERS',  COUNT(*) FROM CUSTOMER;

-- P2. Bookings 1, 13 and 14 unchanged
SELECT BOOKING_ID, CUSTOMER_ID, BOOKING_STATUS, DROPOFF_STATION_ID,
       TO_CHAR(PICKUP_TIME,  'YYYY-MM-DD HH24:MI') AS PICKUP_TIME,
       TO_CHAR(DROPOFF_TIME, 'YYYY-MM-DD HH24:MI') AS DROPOFF_TIME
  FROM BOOKING WHERE BOOKING_ID IN (1, 13, 14) ORDER BY BOOKING_ID;
