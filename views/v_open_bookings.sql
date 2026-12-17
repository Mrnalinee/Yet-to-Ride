-- =====================================================================
-- Yet to Ride: views/v_open_bookings.sql
-- Creates view V_OPEN_BOOKINGS.
-- =====================================================================

-- ---------------------------------------------------------------------
-- V_OPEN_BOOKINGS
-- Which bikes are held or out on a ride right now, and for how long?
-- Inner joins, filtered to BOOKED and ACTIVE, so it is empty when
-- nothing is open.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW V_OPEN_BOOKINGS AS
SELECT bk.BOOKING_ID,
       c.FIRST_NAME || ' ' || c.LAST_NAME AS CUSTOMER_NAME,
       bk.BIKE_ID,
       bi.BIKE_TYPE,
       ps.STATION_NAME                    AS PICKUP_STATION_NAME,
       bk.BOOKING_STATUS,
       bk.BOOKING_TIME,
       bk.PICKUP_TIME,
       ROUND((SYSDATE - NVL(bk.PICKUP_TIME, bk.BOOKING_TIME)) * 1440) AS MINUTES_OPEN
  FROM BOOKING bk
  JOIN CUSTOMER c ON c.CUSTOMER_ID = bk.CUSTOMER_ID
  JOIN BIKE bi    ON bi.BIKE_ID    = bk.BIKE_ID
  JOIN STATION ps ON ps.STATION_ID = bk.PICKUP_STATION_ID
 WHERE bk.BOOKING_STATUS IN ('BOOKED', 'ACTIVE');
