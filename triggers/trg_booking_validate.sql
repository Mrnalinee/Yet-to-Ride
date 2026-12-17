-- =====================================================================
-- Yet to Ride: triggers/trg_booking_validate.sql
-- Creates trigger TRG_BOOKING_VALIDATE.
-- Neither trigger queries BOOKING, so neither can raise ORA-04091.
-- The project uses no stored procedures: every flow is a plain INSERT or
-- UPDATE on BOOKING, and this trigger is where those flows are checked.
-- =====================================================================

-- ---------------------------------------------------------------------
-- TRG_BOOKING_VALIDATE
-- BEFORE INSERT OR UPDATE OF BOOKING_STATUS, FOR EACH ROW.
-- Blocks invalid bookings and drop-offs before they are written
-- (BR2, BR3, BR5), including the 5-minute cancellation limit. Because
-- the rules live here, every INSERT or UPDATE on BOOKING is checked,
-- whichever tool or script runs it.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER TRG_BOOKING_VALIDATE
BEFORE INSERT OR UPDATE OF BOOKING_STATUS ON BOOKING
FOR EACH ROW
DECLARE
    v_station_status STATION.STATION_STATUS%TYPE;
    v_bike_status    BIKE.BIKE_STATUS%TYPE;
    v_bike_station   BIKE.CURRENT_STATION_ID%TYPE;
    v_capacity       STATION.CAPACITY%TYPE;
    v_docked         NUMBER;
BEGIN
    IF INSERTING THEN
        -- BR3: a new booking must start as BOOKED.
        IF NVL(:NEW.BOOKING_STATUS, 'x') <> 'BOOKED' THEN
            RAISE_APPLICATION_ERROR(-20001,
                'A new booking must start with status BOOKED');
        END IF;

        -- BR2: the pickup station must exist and be ACTIVE.
        BEGIN
            SELECT STATION_STATUS
              INTO v_station_status
              FROM STATION
             WHERE STATION_ID = :NEW.PICKUP_STATION_ID;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20002,
                    'The pickup station does not exist or is not active');
        END;
        IF v_station_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20002,
                'The pickup station does not exist or is not active');
        END IF;

        -- BR2: read the bike. A missing bike is left to FK_BOOKING_BIKE.
        BEGIN
            SELECT BIKE_STATUS, CURRENT_STATION_ID
              INTO v_bike_status, v_bike_station
              FROM BIKE
             WHERE BIKE_ID = :NEW.BIKE_ID;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN;
        END;

        -- Check MAINTENANCE first so a bike in the shop gets the clearest
        -- error (ORA-20003) rather than the general 'not available'.
        IF v_bike_status = 'MAINTENANCE' THEN
            RAISE_APPLICATION_ERROR(-20003,
                'This bike is in maintenance and cannot be booked');
        END IF;

        IF v_bike_status <> 'AVAILABLE' THEN
            RAISE_APPLICATION_ERROR(-20004, 'This bike is not available');
        END IF;

        IF v_bike_station IS NULL OR v_bike_station <> :NEW.PICKUP_STATION_ID THEN
            RAISE_APPLICATION_ERROR(-20005,
                'This bike is not docked at the pickup station');
        END IF;

    ELSIF UPDATING THEN
        -- Re-saving the same status is not a status change.
        IF :NEW.BOOKING_STATUS = :OLD.BOOKING_STATUS THEN
            RETURN;
        END IF;

        -- BR3: only BOOKED -> ACTIVE, BOOKED -> CANCELLED, ACTIVE -> COMPLETED.
        IF NOT (   (:OLD.BOOKING_STATUS = 'BOOKED'
                    AND :NEW.BOOKING_STATUS IN ('ACTIVE', 'CANCELLED'))
                OR (:OLD.BOOKING_STATUS = 'ACTIVE'
                    AND :NEW.BOOKING_STATUS = 'COMPLETED')) THEN
            RAISE_APPLICATION_ERROR(-20006, 'Invalid booking status change');
        END IF;

        -- BR3: a booking can only be cancelled within 5 minutes of booking.
        -- SYSDATE cannot be used in a CHECK constraint, so this lives here.
        -- It reads :OLD.BOOKING_TIME (this row's own value), not the BOOKING
        -- table, so it cannot cause ORA-04091.
        IF :NEW.BOOKING_STATUS = 'CANCELLED'
           AND SYSDATE > :OLD.BOOKING_TIME + 5 / 1440 THEN
            RAISE_APPLICATION_ERROR(-20009,
                'A booking can only be cancelled within 5 minutes of booking');
        END IF;

        -- BR5: on drop-off, the station must be ACTIVE with a free dock.
        IF :NEW.BOOKING_STATUS = 'COMPLETED' THEN
            BEGIN
                SELECT STATION_STATUS, CAPACITY
                  INTO v_station_status, v_capacity
                  FROM STATION
                 WHERE STATION_ID = :NEW.DROPOFF_STATION_ID;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    RAISE_APPLICATION_ERROR(-20007,
                        'The drop-off station does not exist or is not active');
            END;
            IF v_station_status <> 'ACTIVE' THEN
                RAISE_APPLICATION_ERROR(-20007,
                    'The drop-off station does not exist or is not active');
            END IF;

            -- Free docks = CAPACITY - bikes docked there. AVAILABLE, BOOKED
            -- and MAINTENANCE bikes all occupy a dock; IN_USE bikes have no
            -- station. Reads BIKE, not BOOKING, so no mutating-table error.
            SELECT COUNT(*)
              INTO v_docked
              FROM BIKE
             WHERE CURRENT_STATION_ID = :NEW.DROPOFF_STATION_ID;

            IF v_capacity - v_docked <= 0 THEN
                RAISE_APPLICATION_ERROR(-20008,
                    'The drop-off station has no free dock');
            END IF;
        END IF;
    END IF;
END TRG_BOOKING_VALIDATE;
/

SHOW ERRORS TRIGGER TRG_BOOKING_VALIDATE
