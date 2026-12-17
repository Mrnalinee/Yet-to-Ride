-- =====================================================================
-- Yet to Ride: flows/cancel_booking.sql
-- Flow 1a: cancel a booking.
-- Plain SQL, no stored procedures. TRG_BOOKING_VALIDATE checks every rule
-- and TRG_BOOKING_SYNC_BIKE updates the bike and the audit log.
-- Not run by master.sql: run it yourself (F5) in SQL Developer, which asks
-- for the values. If a rule is broken, the trigger raises an error and
-- nothing is saved.
-- 
-- Allowed only while the booking is BOOKED and within 5 minutes of
-- BOOKING_TIME; otherwise ORA-20006 or ORA-20009. The bike becomes
-- AVAILABLE again at the same station.
-- =====================================================================
SET DEFINE ON
SET VERIFY OFF

UPDATE BOOKING
   SET BOOKING_STATUS = 'CANCELLED'
 WHERE BOOKING_ID = &&booking_id;

COMMIT;

SELECT BOOKING_ID, BOOKING_STATUS, BIKE_ID FROM BOOKING WHERE BOOKING_ID = &&booking_id;

UNDEFINE booking_id
