-- =====================================================================
-- Yet to Ride: views/v_bike_availability.sql
-- Creates view V_BIKE_AVAILABILITY.
-- =====================================================================

-- ---------------------------------------------------------------------
-- V_BIKE_AVAILABILITY
-- One row per bike: can it be booked right now, and where is it?
--
-- YES/NO columns (VARCHAR2):
--   IS_AVAILABLE       YES only when the bike can be booked now:
--                      BIKE_STATUS = 'AVAILABLE' AND its station is ACTIVE.
--                      This is the same test TRG_BOOKING_VALIDATE uses
--                      when a booking is inserted, so the view and the
--                      database always agree. A MAINTENANCE, BOOKED or
--                      IN_USE bike is never AVAILABLE, so it shows NO.
--   IS_IN_MAINTENANCE  YES when BIKE_STATUS = 'MAINTENANCE'
--   IS_BOOKED          YES when someone has booked it but not picked it up
--   IS_IN_USE          YES while the bike is out on a ride
--   IS_ELECTRIC        YES for an ELECTRIC bike, NO for a CLASSIC one
--
-- CURRENT_STATION is the station name, or 'On a ride' when the bike has
-- no station (CK_BIKE_LOCATION makes that true only for IN_USE bikes).
-- For a BOOKED or IN_USE bike the open booking, the rider and the
-- station it was booked from are shown; otherwise they are null.
-- LEFT JOINs, so every bike appears even with no station or booking.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW V_BIKE_AVAILABILITY AS
SELECT b.BIKE_ID,
       b.BIKE_TYPE,
       CASE WHEN b.BIKE_TYPE = 'ELECTRIC' THEN 'YES' ELSE 'NO' END       AS IS_ELECTRIC,
       b.BIKE_STATUS,
       CASE WHEN b.BIKE_STATUS = 'AVAILABLE'
             AND s.STATION_STATUS = 'ACTIVE'  THEN 'YES' ELSE 'NO' END   AS IS_AVAILABLE,
       CASE WHEN b.BIKE_STATUS = 'MAINTENANCE' THEN 'YES' ELSE 'NO' END  AS IS_IN_MAINTENANCE,
       CASE WHEN b.BIKE_STATUS = 'BOOKED'      THEN 'YES' ELSE 'NO' END  AS IS_BOOKED,
       CASE WHEN b.BIKE_STATUS = 'IN_USE'      THEN 'YES' ELSE 'NO' END  AS IS_IN_USE,
       b.CURRENT_STATION_ID,
       NVL(s.STATION_NAME, 'On a ride')                                  AS CURRENT_STATION,
       s.STATION_STATUS,
       bk.BOOKING_ID                                                     AS OPEN_BOOKING_ID,
       CASE WHEN c.CUSTOMER_ID IS NOT NULL
            THEN c.FIRST_NAME || ' ' || c.LAST_NAME END                  AS RIDER_NAME,
       ps.STATION_NAME                                                   AS BOOKED_FROM_STATION,
       bk.PICKUP_TIME
  FROM BIKE b
  LEFT JOIN STATION  s  ON s.STATION_ID  = b.CURRENT_STATION_ID
  LEFT JOIN BOOKING  bk ON bk.BIKE_ID    = b.BIKE_ID
                       AND bk.BOOKING_STATUS IN ('BOOKED', 'ACTIVE')
  LEFT JOIN CUSTOMER c  ON c.CUSTOMER_ID = bk.CUSTOMER_ID
  LEFT JOIN STATION  ps ON ps.STATION_ID = bk.PICKUP_STATION_ID;
