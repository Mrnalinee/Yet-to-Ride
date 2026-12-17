-- =====================================================================
-- Yet to Ride: flows/book_bike.sql
-- Flow 1: book a bike.
-- Plain SQL, no stored procedures. TRG_BOOKING_VALIDATE checks every rule
-- and TRG_BOOKING_SYNC_BIKE updates the bike and the audit log.
-- Not run by master.sql: run it yourself (F5) in SQL Developer, which asks
-- for the values. If a rule is broken, the trigger raises an error and
-- nothing is saved.
-- 
-- Picks the lowest-numbered AVAILABLE bike docked at the chosen station.
-- '0 rows inserted' means the station has no available bike.
-- One open booking per customer is enforced by UX_BOOKING_ONE_OPEN.
-- =====================================================================
SET DEFINE ON
SET VERIFY OFF

INSERT INTO BOOKING (CUSTOMER_ID, BIKE_ID, PICKUP_STATION_ID)
SELECT &&customer_id, MIN(BIKE_ID), &&station_id
  FROM BIKE
 WHERE CURRENT_STATION_ID = &&station_id
   AND BIKE_STATUS = 'AVAILABLE'
HAVING MIN(BIKE_ID) IS NOT NULL;

COMMIT;

-- Show the new booking and its bike
SELECT BOOKING_ID, CUSTOMER_ID, BIKE_ID, PICKUP_STATION_ID, BOOKING_TIME, BOOKING_STATUS
  FROM BOOKING
 WHERE CUSTOMER_ID = &&customer_id
   AND BOOKING_STATUS = 'BOOKED';

UNDEFINE customer_id
UNDEFINE station_id
