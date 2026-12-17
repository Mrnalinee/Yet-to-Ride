-- =====================================================================
-- Yet to Ride: flows/dropoff_bike.sql
-- Flow 3: drop off the bike and end the ride.
-- Plain SQL, no stored procedures. TRG_BOOKING_VALIDATE checks every rule
-- and TRG_BOOKING_SYNC_BIKE updates the bike and the audit log.
-- Not run by master.sql: run it yourself (F5) in SQL Developer, which asks
-- for the values. If a rule is broken, the trigger raises an error and
-- nothing is saved.
-- 
-- Allowed only from ACTIVE, at an ACTIVE station with a free dock;
-- otherwise ORA-20006, ORA-20007 or ORA-20008. The bike becomes AVAILABLE
-- at the drop-off station. Check V_STATION_FREE_DOCKS first to see
-- which stations have CAN_RETURN = 'YES'.
-- =====================================================================
SET DEFINE ON
SET VERIFY OFF

UPDATE BOOKING
   SET BOOKING_STATUS     = 'COMPLETED',
       DROPOFF_STATION_ID = &&station_id,
       DROPOFF_TIME       = SYSDATE
 WHERE BOOKING_ID = &&booking_id;

COMMIT;

SELECT BOOKING_ID, BOOKING_STATUS, DROPOFF_STATION_ID, DROPOFF_TIME, BIKE_ID
  FROM BOOKING WHERE BOOKING_ID = &&booking_id;

UNDEFINE booking_id
UNDEFINE station_id
