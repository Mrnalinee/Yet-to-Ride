-- =====================================================================
-- Yet to Ride: ddl/ux_booking_one_open.sql
-- Creates index UX_BOOKING_ONE_OPEN.
-- Run by master.sql; see the README for the order.
-- =====================================================================

-- ---------------------------------------------------------------------
-- BR1: a customer may have only one open booking (BOOKED or ACTIVE).
-- This is a function-based UNIQUE INDEX, not a unique constraint:
-- Oracle cannot put a unique constraint on an expression. Rows that are
-- COMPLETED or CANCELLED index as NULL, which a unique index ignores.
-- Using an index instead of a trigger also avoids ORA-04091 (mutating
-- table), because no trigger has to read BOOKING.
-- In Data Modeler this is held under BOOKING > Indexes. If the design's
-- DDL is regenerated and the index is missing, re-add it from here.
-- ---------------------------------------------------------------------
CREATE UNIQUE INDEX UX_BOOKING_ONE_OPEN ON BOOKING (
    CASE WHEN BOOKING_STATUS IN ('BOOKED', 'ACTIVE') THEN CUSTOMER_ID END
);
