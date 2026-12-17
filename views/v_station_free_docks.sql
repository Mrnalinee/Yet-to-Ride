-- =====================================================================
-- Yet to Ride: views/v_station_free_docks.sql
-- Creates view V_STATION_FREE_DOCKS.
-- =====================================================================

-- ---------------------------------------------------------------------
-- V_STATION_FREE_DOCKS  (professor's view 3)
-- For each station: how many docks are free, so a rider can tell
-- whether they can return a bike there.
--
--   BIKES_DOCKED  every bike at the station: AVAILABLE, BOOKED and
--                 MAINTENANCE bikes all take a dock (IN_USE bikes
--                 have no station, so they are not counted)
--   FREE_DOCKS    CAPACITY - BIKES_DOCKED
--   CAN_RETURN    YES when the station is ACTIVE and FREE_DOCKS > 0:
--                 the same test the trigger uses on drop-off
--                 (otherwise ORA-20007 or ORA-20008)
-- LEFT JOIN, so an empty station shows 0 bikes and all docks free.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW V_STATION_FREE_DOCKS AS
SELECT s.STATION_ID,
       s.STATION_NAME,
       s.STATION_STATUS,
       s.CAPACITY,
       COUNT(b.BIKE_ID)                                         AS BIKES_DOCKED,
       s.CAPACITY - COUNT(b.BIKE_ID)                            AS FREE_DOCKS,
       CASE WHEN s.STATION_STATUS = 'ACTIVE'
             AND s.CAPACITY - COUNT(b.BIKE_ID) > 0
            THEN 'YES' ELSE 'NO' END                            AS CAN_RETURN
  FROM STATION s
  LEFT JOIN BIKE b
         ON b.CURRENT_STATION_ID = s.STATION_ID
 GROUP BY s.STATION_ID, s.STATION_NAME, s.STATION_STATUS, s.CAPACITY;
