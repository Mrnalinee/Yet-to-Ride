-- =====================================================================
-- Yet to Ride: flows/pickup_bike.sql
-- Flow 2: pick up the bike and start the ride.
-- Plain SQL, no stored procedures. TRG_BOOKING_VALIDATE checks every rule
-- and TRG_BOOKING_SYNC_BIKE updates the bike and the audit log.
-- Not run by master.sql: run it yourself (F5) in SQL Developer, which asks
-- for the values. If a rule is broken, the trigger raises an error and
-- nothing is saved.
-- 
-- Allowed only from BOOKED; the bike becomes IN_USE and leaves its station.
-- =====================================================================
SET DEFINE ON
SET VERIFY OFF

UPDATE BOOKING
   SET BOOKING_STATUS = 'ACTIVE',
       PICKUP_TIME    = SYSDATE
 WHERE BOOKING_ID = &&booking_id;

COMMIT;

SELECT BOOKING_ID, BOOKING_STATUS, PICKUP_TIME, BIKE_ID FROM BOOKING WHERE BOOKING_ID = &&booking_id;

UNDEFINE booking_id
