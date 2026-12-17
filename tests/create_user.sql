-- =====================================================================
-- Yet to Ride: create_user.sql
-- Creates the YETTORIDE schema user and gives it only the privileges
-- the project needs.
--
-- RUN AS: an admin user (ADMIN on Oracle Autonomous Database, or SYSTEM
--         on a local database), NOT as YETTORIDE.
-- HOW:    SQL Developer: open this file on your admin connection and use
--         Run Script (F5). It asks for a password for YETTORIDE.
-- THEN:   connect as YETTORIDE and run master.sql.
--
-- Re-runnable: if YETTORIDE already exists, the user is NOT dropped and
-- no tables are lost. The script only resets the password and grants
-- again, so running it twice never fails.
--
-- Password rules on Autonomous Database: 12 to 30 characters, at least
-- one uppercase letter, one lowercase letter and one number, no double
-- quote ("), and it must not contain the word YETTORIDE.
-- =====================================================================
SET SERVEROUTPUT ON
SET DEFINE ON
SET VERIFY OFF

ACCEPT ytr_password CHAR PROMPT 'Password for YETTORIDE: ' HIDE

DECLARE
    v_exists     NUMBER;
    v_tablespace VARCHAR2(128);
BEGIN
    -- Use the database's default tablespace: DATA on Autonomous
    -- Database, usually USERS on a local database.
    SELECT PROPERTY_VALUE
      INTO v_tablespace
      FROM DATABASE_PROPERTIES
     WHERE PROPERTY_NAME = 'DEFAULT_PERMANENT_TABLESPACE';

    SELECT COUNT(*)
      INTO v_exists
      FROM DBA_USERS
     WHERE USERNAME = 'YETTORIDE';

    IF v_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE USER YETTORIDE IDENTIFIED BY "&&ytr_password"'
                       || ' DEFAULT TABLESPACE ' || v_tablespace
                       || ' QUOTA UNLIMITED ON ' || v_tablespace;
        DBMS_OUTPUT.PUT_LINE('User YETTORIDE created (tablespace ' || v_tablespace || ').');
    ELSE
        -- Already there: keep its objects, just reset the password and quota.
        EXECUTE IMMEDIATE 'ALTER USER YETTORIDE IDENTIFIED BY "&&ytr_password"'
                       || ' QUOTA UNLIMITED ON ' || v_tablespace;
        EXECUTE IMMEDIATE 'ALTER USER YETTORIDE ACCOUNT UNLOCK';
        DBMS_OUTPUT.PUT_LINE('User YETTORIDE already exists: password reset, objects kept.');
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        -- ORA-28003 / ORA-20000 here usually mean the password broke the rules above.
        DBMS_OUTPUT.PUT_LINE('Could not create or update YETTORIDE: ' || SQLERRM);
        RAISE;
END;
/

-- ---------------------------------------------------------------------
-- Privileges: only what master.sql and the tests use.
--   CREATE SESSION   log in
--   CREATE TABLE     the 5 tables (an owner can index its own tables,
--                    so UX_BOOKING_ONE_OPEN needs nothing extra)
--   CREATE SEQUENCE  identity columns create a sequence behind each PK
--   CREATE VIEW      the 7 views
--   CREATE TRIGGER   TRG_BOOKING_VALIDATE and TRG_BOOKING_SYNC_BIKE
-- No CREATE PROCEDURE: the project uses no procedures or packages.
-- No DBA or RESOURCE role: least privilege. GRANT is safe to repeat.
-- DBMS_SESSION (test pauses) and DBMS_UTILITY (recompile) are
-- available to every user by default.
-- ---------------------------------------------------------------------
GRANT CREATE SESSION  TO YETTORIDE;
GRANT CREATE TABLE    TO YETTORIDE;
GRANT CREATE SEQUENCE TO YETTORIDE;
GRANT CREATE VIEW     TO YETTORIDE;
GRANT CREATE TRIGGER  TO YETTORIDE;

UNDEFINE ytr_password

-- ---------------------------------------------------------------------
-- Check
-- Expect: one row, ACCOUNT_STATUS OPEN, DEFAULT_TABLESPACE DATA (or USERS)
-- ---------------------------------------------------------------------
SELECT USERNAME, ACCOUNT_STATUS, DEFAULT_TABLESPACE, CREATED
  FROM DBA_USERS
 WHERE USERNAME = 'YETTORIDE';

-- Expect: 5 rows: CREATE SEQUENCE, CREATE SESSION, CREATE TABLE,
--         CREATE TRIGGER, CREATE VIEW
SELECT PRIVILEGE
  FROM DBA_SYS_PRIVS
 WHERE GRANTEE = 'YETTORIDE'
 ORDER BY PRIVILEGE;

-- Expect: one row, MAX_BYTES -1 (unlimited quota)
SELECT TABLESPACE_NAME, MAX_BYTES
  FROM DBA_TS_QUOTAS
 WHERE USERNAME = 'YETTORIDE';
