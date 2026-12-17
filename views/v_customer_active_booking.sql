-- =====================================================================
-- Yet to Ride: views/v_customer_active_booking.sql
-- Creates view V_CUSTOMER_ACTIVE_BOOKING.
-- =====================================================================

-- ---------------------------------------------------------------------
-- V_CUSTOMER_ACTIVE_BOOKING  (professor's view 2)
-- For each customer: do they already have an active booking, and can
-- they make a new one?
--
-- "Active" here means open: BOOKED (reserved, not picked up yet) or
-- ACTIVE (on a ride). A customer may have at most 1 (rule BR1,
-- enforced by the unique index UX_BOOKING_ONE_OPEN).
--   ACTIVE_BOOKINGS  0 or 1
--   CAN_BOOK         YES when ACTIVE_BOOKINGS = 0, otherwise NO: the
--                    customer must finish (COMPLETED) or cancel first.
-- One row per customer (LEFT JOIN), so customers with no booking show
-- 0 and YES. To see only customers who cannot book:
--   SELECT * FROM V_CUSTOMER_ACTIVE_BOOKING WHERE CAN_BOOK = 'NO';
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW V_CUSTOMER_ACTIVE_BOOKING AS
SELECT c.CUSTOMER_ID,
       c.FIRST_NAME || ' ' || c.LAST_NAME                       AS CUSTOMER_NAME,
       COUNT(bk.BOOKING_ID)                                     AS ACTIVE_BOOKINGS,
       MAX(bk.BOOKING_ID)                                       AS ACTIVE_BOOKING_ID,
       MAX(bk.BOOKING_STATUS)                                   AS BOOKING_STATUS,
       MAX(bk.BIKE_ID)                                          AS BIKE_ID,
       CASE WHEN COUNT(bk.BOOKING_ID) = 0 THEN 'YES' ELSE 'NO' END AS CAN_BOOK
  FROM CUSTOMER c
  LEFT JOIN BOOKING bk
         ON bk.CUSTOMER_ID = c.CUSTOMER_ID
        AND bk.BOOKING_STATUS IN ('BOOKED', 'ACTIVE')
 GROUP BY c.CUSTOMER_ID, c.FIRST_NAME, c.LAST_NAME;
