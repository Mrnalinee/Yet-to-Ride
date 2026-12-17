-- =====================================================================
-- Yet to Ride: views/v_bike_usage.sql
-- Creates view V_BIKE_USAGE.
-- =====================================================================

-- ---------------------------------------------------------------------
-- V_BIKE_USAGE
-- Where is each bike, how many times has it been booked in each status,
-- and how much has it been ridden? LEFT JOINs, so bikes with no bookings
-- show zeros and riding bikes show no station. The four status counts
-- add up to TOTAL_BOOKINGS.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW V_BIKE_USAGE AS
SELECT bi.BIKE_ID,
       bi.BIKE_TYPE,
       bi.BIKE_STATUS,
       s.STATION_NAME AS CURRENT_STATION_NAME,
       COUNT(bk.BOOKING_ID)                                          AS TOTAL_BOOKINGS,
       COUNT(CASE WHEN bk.BOOKING_STATUS = 'BOOKED'    THEN 1 END)   AS BOOKED_COUNT,
       COUNT(CASE WHEN bk.BOOKING_STATUS = 'ACTIVE'    THEN 1 END)   AS ACTIVE_COUNT,
       COUNT(CASE WHEN bk.BOOKING_STATUS = 'COMPLETED' THEN 1 END)   AS COMPLETED_COUNT,
       COUNT(CASE WHEN bk.BOOKING_STATUS = 'CANCELLED' THEN 1 END)   AS CANCELLED_COUNT,
       NVL(SUM(ROUND((bk.DROPOFF_TIME - bk.PICKUP_TIME) * 1440)), 0)
                                                                     AS TOTAL_RIDE_MINUTES,
       MAX(bk.DROPOFF_TIME)                                          AS LAST_RIDE_DATE
  FROM BIKE bi
  LEFT JOIN STATION s  ON s.STATION_ID = bi.CURRENT_STATION_ID
  LEFT JOIN BOOKING bk ON bk.BIKE_ID    = bi.BIKE_ID
 GROUP BY bi.BIKE_ID, bi.BIKE_TYPE, bi.BIKE_STATUS, s.STATION_NAME;
