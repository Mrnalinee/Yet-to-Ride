-- =====================================================================
-- Yet to Ride: triggers/trg_booking_sync_bike.sql
-- Creates trigger TRG_BOOKING_SYNC_BIKE.
-- Neither trigger queries BOOKING, so neither can raise ORA-04091.
-- =====================================================================

-- ---------------------------------------------------------------------
-- TRG_BOOKING_SYNC_BIKE
-- AFTER INSERT OR UPDATE OF BOOKING_STATUS, FOR EACH ROW.
-- Keeps the bike in step with its booking (BR4) and logs every status
-- change in BOOKING_AUDIT (BR8). AFTER, because the booking must exist
-- before it is logged.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER TRG_BOOKING_SYNC_BIKE
AFTER INSERT OR UPDATE OF BOOKING_STATUS ON BOOKING
FOR EACH ROW
BEGIN
    -- Nothing to do if an update re-saves the same status.
    IF UPDATING AND :NEW.BOOKING_STATUS = :OLD.BOOKING_STATUS THEN
        RETURN;
    END IF;

    CASE :NEW.BOOKING_STATUS
        WHEN 'BOOKED' THEN
            -- Held for the customer; stays docked.
            UPDATE BIKE
               SET BIKE_STATUS = 'BOOKED'
             WHERE BIKE_ID = :NEW.BIKE_ID;
        WHEN 'ACTIVE' THEN
            -- Out on the road: leaves its dock.
            UPDATE BIKE
               SET BIKE_STATUS        = 'IN_USE',
                   CURRENT_STATION_ID = NULL
             WHERE BIKE_ID = :NEW.BIKE_ID;
        WHEN 'CANCELLED' THEN
            -- Back to AVAILABLE at the same station.
            UPDATE BIKE
               SET BIKE_STATUS = 'AVAILABLE'
             WHERE BIKE_ID = :NEW.BIKE_ID;
        WHEN 'COMPLETED' THEN
            -- AVAILABLE at the drop-off station.
            UPDATE BIKE
               SET BIKE_STATUS        = 'AVAILABLE',
                   CURRENT_STATION_ID = :NEW.DROPOFF_STATION_ID
             WHERE BIKE_ID = :NEW.BIKE_ID;
    END CASE;

    -- BR8: OLD_STATUS is NULL when the booking is first created.
    -- CHANGED_BY and CHANGED_ON take their defaults (USER, SYSDATE).
    INSERT INTO BOOKING_AUDIT (BOOKING_ID, OLD_STATUS, NEW_STATUS)
    VALUES (:NEW.BOOKING_ID, :OLD.BOOKING_STATUS, :NEW.BOOKING_STATUS);
END TRG_BOOKING_SYNC_BIKE;
/

SHOW ERRORS TRIGGER TRG_BOOKING_SYNC_BIKE
