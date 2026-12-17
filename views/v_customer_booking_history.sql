-- =====================================================================
-- Yet to Ride: views/v_customer_booking_history.sql
-- Creates view V_CUSTOMER_BOOKING_HISTORY.
-- =====================================================================

-- ---------------------------------------------------------------------
-- V_CUSTOMER_BOOKING_HISTORY (required by the brief)
-- What has each customer booked and ridden, and for how long?
-- Joins STATION twice; the drop-off join is a LEFT JOIN so bookings
-- that have not ended still appear.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW V_CUSTOMER_BOOKING_HISTORY AS
SELECT c.CUSTOMER_ID,
       c.FIRST_NAME || ' ' || c.LAST_NAME AS CUSTOMER_NAME,
       c.MEMBERSHIP_TYPE,
       bk.BOOKING_ID,
       bk.BIKE_ID,
       bi.BIKE_TYPE,
       ps.STATION_NAME                    AS PICKUP_STATION_NAME,
       ds.STATION_NAME                    AS DROPOFF_STATION_NAME,
       bk.BOOKING_TIME,
       bk.PICKUP_TIME,
       bk.DROPOFF_TIME,
       -- Oracle subtracts dates in days; x 1440 converts to minutes.
       -- Null until the ride has both a pickup and a drop-off time.
       ROUND((bk.DROPOFF_TIME - bk.PICKUP_TIME) * 1440) AS RIDE_MINUTES,
       bk.BOOKING_STATUS
  FROM BOOKING bk
  JOIN CUSTOMER c  ON c.CUSTOMER_ID = bk.CUSTOMER_ID
  JOIN BIKE bi     ON bi.BIKE_ID    = bk.BIKE_ID
  JOIN STATION ps  ON ps.STATION_ID = bk.PICKUP_STATION_ID
  LEFT JOIN STATION ds ON ds.STATION_ID = bk.DROPOFF_STATION_ID;
