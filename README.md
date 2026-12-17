# Yet to Ride: Blue Bikes Booking & Availability Management

DAMG6210 Fall 2026 · Oracle relational database project

An Oracle database for a Boston bike-share system. Customers book a bike at a station, pick it up, ride, and drop it off at another station, or cancel within 5 minutes of booking. The database keeps every bike's status and station in step with its booking, and enforces every business rule itself.

**Design approach:** 5 tables, 2 triggers, 7 views. There are **no stored procedures, functions or packages**: the professor asked us to leave them out so the project focuses on views. Each business flow is a plain SQL `INSERT` or `UPDATE` on `BOOKING`; the triggers check every rule and keep the bikes and the audit log in sync.

## How to build

1. **Create the user (once, as admin).** On your ADMIN connection, run **`create_user.sql`** with **Run Script (F5)**. It asks for a password for YETTORIDE. It is safe to run again: an existing user is kept, and only the password and grants are reset.
2. **Build (as YETTORIDE).** Connect as YETTORIDE and run **`master.sql`** from the main YetToRide folder. It runs every script below in order.
   - **SQLcl or SQL\*Plus:** `sql yettoride/password@service @master.sql`
   - **SQL Developer:** open `master.sql` and use **Run Script (F5)**
3. **Check and test.** Confirm the build with `@tests/verify_build.sql`, and run the tests with `@tests/test_script.sql`. Results are written to `test_results.txt`.

**Re-runnable:** `master.sql` starts by running `drop_all.sql`, which removes every project object (including those of an earlier version) and skips any that are already gone. Running `master.sql` twice gives the same clean build with no ORA errors. It also resets the sample data, so run it before a demo, not during one.

## Folder structure

Each file in `ddl/`, `triggers/` and `views/` is named after the object it creates. Files in `dml/` are named after the table they fill, and files in `flows/` after the flow they perform.

```
create_user.sql                     run once as ADMIN: creates the YETTORIDE user
master.sql                          builds the whole database in order
drop_all.sql                        removes all project objects (run by master.sql)
ddl/
  customer.sql                      table CUSTOMER
  station.sql                       table STATION
  bike.sql                          table BIKE
  booking.sql                       table BOOKING
  booking_audit.sql                 table BOOKING_AUDIT
  ux_booking_one_open.sql           index UX_BOOKING_ONE_OPEN
triggers/
  trg_booking_validate.sql          trigger TRG_BOOKING_VALIDATE
  trg_booking_sync_bike.sql         trigger TRG_BOOKING_SYNC_BIKE
views/
  v_station_availability.sql        view V_STATION_AVAILABILITY
  v_customer_active_booking.sql     view V_CUSTOMER_ACTIVE_BOOKING
  v_station_free_docks.sql          view V_STATION_FREE_DOCKS
  v_customer_booking_history.sql    view V_CUSTOMER_BOOKING_HISTORY
  v_open_bookings.sql               view V_OPEN_BOOKINGS
  v_bike_usage.sql                  view V_BIKE_USAGE
  v_bike_availability.sql           view V_BIKE_AVAILABILITY
dml/
  customer.sql                      sample customers (10)
  station.sql                       sample stations (5)
  bike.sql                          sample bikes (25)
  booking.sql                       sample bookings (15)
flows/                              plain SQL, run on demand (not by master.sql)
  book_bike.sql                     Flow 1: book a bike
  cancel_booking.sql                Flow 1a: cancel within 5 minutes
  pickup_bike.sql                   Flow 2: pick up the bike
  dropoff_bike.sql                  Flow 3: drop off the bike
tests/
  verify_build.sql                  14 checks that the build is complete and correct
  test_script.sql                   happy path H1-H6, negative tests N1-N17
model/
  datamodeler_import.sql            for Data Modeler import only
  logical.dmd + logical/            Data Modeler design: logical model
  relational.dmd + relational/      Data Modeler design: relational model
  Logical.png, Relational.png       exported diagrams
docs/
  Yet_to_Ride_Design_Document.pdf
  Yet_to_Ride_BRD.docx
  conceptual_model.png
  relational_model.png              reference relational diagram (matches ddl/)
evidence/
  test results and screenshots
```

## Build order and why

0. **drop_all.sql**: removes existing project objects, so the build can run again.
1. **ddl/**: tables, parents before children (CUSTOMER and STATION before BIKE, BIKE before BOOKING, BOOKING before BOOKING_AUDIT), then the index.
2. **triggers/**: all business-rule checks live here.
3. **views/**
4. **dml/**: sample data last, after the triggers exist, so the triggers move every bike and write every audit row.
5. **Recompile**: the identity resets in dml/ mark the triggers and some views for re-checking; this makes every object valid again.
6. **Build check**: expected row counts and no invalid objects.

## Running a flow

Open a file in `flows/` and run it with **F5**. SQL Developer asks for the values (for example the customer ID and station ID). If a rule is broken, the trigger raises an error and nothing is saved.

## The professor's views

| # | Question | View | Key columns |
|---|---|---|---|
| 1 | Which bikes are available at each station? | `V_STATION_AVAILABILITY` | `BIKES_AVAILABLE`, `CLASSIC_AVAILABLE`, `ELECTRIC_AVAILABLE`, `AVAILABLE_BIKE_IDS` |
| 2 | Does a customer already have an active booking? Can they book? | `V_CUSTOMER_ACTIVE_BOOKING` | `ACTIVE_BOOKINGS` (0 or 1), `CAN_BOOK` (YES/NO) |
| 3 | How many docks are free? Can a bike be returned there? | `V_STATION_FREE_DOCKS` | `FREE_DOCKS`, `CAN_RETURN` (YES/NO) |
| + | Is each bike available, in maintenance, in use? Where is it? | `V_BIKE_AVAILABILITY` | `IS_AVAILABLE`, `IS_IN_MAINTENANCE`, `CURRENT_STATION` |

"Active booking" means BOOKED or ACTIVE: a customer with either cannot book again until the ride is COMPLETED or the booking is cancelled.

The other three views (`V_CUSTOMER_BOOKING_HISTORY`, `V_OPEN_BOOKINGS`, `V_BIKE_USAGE`) are extra reports.

## Is a bike available to book?

`SELECT * FROM V_BIKE_AVAILABILITY;` shows one row per bike. `IS_AVAILABLE` is `YES` only when `BIKE_STATUS = 'AVAILABLE'` **and** the bike's station is `ACTIVE`, which is the same test the booking trigger uses. A bike in MAINTENANCE, BOOKED or IN_USE always shows `NO`. The view also shows `IS_IN_MAINTENANCE`, `IS_BOOKED`, `IS_IN_USE` and `IS_ELECTRIC` (all YES/NO), and `CURRENT_STATION` (station name, or `On a ride`).

## Assumptions

- A booking can be cancelled only while it is BOOKED and within 5 minutes of booking. After that, it stays held until pickup; there is no automatic expiry.
- Pickup happens at the station where the bike was booked.
- A MAINTENANCE bike stays docked at its station: it takes up a dock but can never be booked. Staff set and clear MAINTENANCE with a direct UPDATE on BIKE.
- Guests and members follow the same rules.
- Status and type values use CHECK constraints rather than lookup tables.

## Known limitations

- **UX_BOOKING_ONE_OPEN** is a function-based unique index. Data Modeler does not fully support these, so it is not held in the model and is created by `ddl/ux_booking_one_open.sql`.
- **No stored procedures** (by the professor's direction, to focus on views): the flows are plain SQL, and every rule is enforced by constraints and triggers. Error messages for broken rules come from the triggers (ORA-20001 to ORA-20009) or from Oracle's own constraint errors (ORA-00001, ORA-02290).
- **Sample cancellations**: the 2 cancelled sample bookings are booked 3 minutes before they are cancelled, so they fall within the 5-minute limit. Their booking times are the time the script ran, not dates in November.
- **Audit times for sample data**: BOOKING_AUDIT.CHANGED_ON records when the dml scripts ran, not the historical booking times.
- **Test pauses** use `DBMS_SESSION.SLEEP` (Oracle 18c or later). On older versions, use `DBMS_LOCK.SLEEP`.
- Payments, membership renewals, maintenance history, staff logins and GPS tracking are out of scope.
