-- =====================================================================
-- Yet to Ride: views/v_station_availability.sql
-- Creates view V_STATION_AVAILABILITY.
-- =====================================================================

-- ---------------------------------------------------------------------
-- V_STATION_AVAILABILITY  (professor's view 1)
-- At each station, which bikes are available to book right now?
--
-- A bike counts as available only when BIKE_STATUS = 'AVAILABLE' and the
-- station is ACTIVE: the same test as IS_AVAILABLE in V_BIKE_AVAILABILITY
-- and in the booking trigger. MAINTENANCE, BOOKED and IN_USE bikes are
-- never counted, and an INACTIVE station shows 0.
-- AVAILABLE_BIKE_IDS lists the bike numbers, e.g. '5, 6, 8, 12, 17'.
-- LEFT JOIN, so a station with no bikes still appears with 0.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW V_STATION_AVAILABILITY AS
SELECT s.STATION_ID,
       s.STATION_NAME,
       s.STATION_STATUS,
       COUNT(CASE WHEN b.BIKE_STATUS = 'AVAILABLE' AND s.STATION_STATUS = 'ACTIVE'
                  THEN 1 END)                                    AS BIKES_AVAILABLE,
       COUNT(CASE WHEN b.BIKE_STATUS = 'AVAILABLE' AND s.STATION_STATUS = 'ACTIVE'
                   AND b.BIKE_TYPE = 'CLASSIC'  THEN 1 END)      AS CLASSIC_AVAILABLE,
       COUNT(CASE WHEN b.BIKE_STATUS = 'AVAILABLE' AND s.STATION_STATUS = 'ACTIVE'
                   AND b.BIKE_TYPE = 'ELECTRIC' THEN 1 END)      AS ELECTRIC_AVAILABLE,
       LISTAGG(CASE WHEN b.BIKE_STATUS = 'AVAILABLE' AND s.STATION_STATUS = 'ACTIVE'
                    THEN b.BIKE_ID END, ', ')
           WITHIN GROUP (ORDER BY b.BIKE_ID)                     AS AVAILABLE_BIKE_IDS
  FROM STATION s
  LEFT JOIN BIKE b
         ON b.CURRENT_STATION_ID = s.STATION_ID
 GROUP BY s.STATION_ID, s.STATION_NAME, s.STATION_STATUS;
