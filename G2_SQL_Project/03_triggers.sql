-- =====================================================================
-- CENG315 G2 - 03_triggers.sql
-- University Research Lab Equipment & Reservation System
--
-- Run order: after 01_tables.sql (and 02_views.sql).
-- Error codes: each trigger uses its own range of -20xxx codes.
-- Convention: checks that read other tables use COUNT(*) so they never
-- raise NO_DATA_FOUND.
-- =====================================================================


-- ---------------------------------------------------------------------
-- T1: TRAINING_RECORD - completion date cannot be in the future (BR8)
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_training_record_date
BEFORE INSERT OR UPDATE ON training_record
FOR EACH ROW
BEGIN
    IF :NEW.complete_date > SYSDATE THEN
        RAISE_APPLICATION_ERROR(-20001, 'Completion date cannot be in the future.');
    END IF;
END;
/


-- ---------------------------------------------------------------------
-- T2: USAGE_LOG - the reservation must not be cancelled, the actual start
--     cannot be in the future (BR17), and no session may begin while the
--     unit is under maintenance (BR16)
--     The maintenance check runs only when a log is opened or its start
--     changes, so staff can always close an open log.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_usage_log_check
BEFORE INSERT OR UPDATE ON usage_log
FOR EACH ROW
DECLARE
    v_cancelled   NUMBER;
    v_maintenance NUMBER;
BEGIN
    SELECT COUNT(*)
      INTO v_cancelled
      FROM reservation
     WHERE reservation_id = :NEW.reservation_id
       AND status = 'CANCELLED';

    IF v_cancelled > 0 THEN
        RAISE_APPLICATION_ERROR(-20002, 'Cannot log usage for a cancelled reservation.');
    END IF;

    IF :NEW.actual_start > SYSDATE THEN
        RAISE_APPLICATION_ERROR(-20003, 'Actual start cannot be in the future.');
    END IF;

    IF INSERTING
       OR :NEW.actual_start   <> :OLD.actual_start
       OR :NEW.reservation_id <> :OLD.reservation_id THEN

        -- Work in progress has no real end yet, so it covers every later
        -- moment; completed work covers actual_start up to actual_end.
        SELECT COUNT(*)
          INTO v_maintenance
          FROM reservation r
          JOIN maintenance m ON m.equipment_id = r.equipment_id
         WHERE r.reservation_id = :NEW.reservation_id
           AND m.actual_start  <= :NEW.actual_start
           AND (m.status = 'IN_PROGRESS'
                OR (m.status = 'COMPLETED' AND m.actual_end > :NEW.actual_start));

        IF v_maintenance > 0 THEN
            RAISE_APPLICATION_ERROR(-20023, 'A session cannot begin while the equipment is under maintenance.');
        END IF;
    END IF;
END;
/


-- ---------------------------------------------------------------------
-- T3: RESERVATION - the researcher must be a member of the project (BR5)
--     Checked on insert, or when the researcher or project changes.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_reservation_membership
BEFORE INSERT OR UPDATE ON reservation
FOR EACH ROW
DECLARE
    v_member NUMBER;
BEGIN
    IF INSERTING
       OR :NEW.researcher_id <> :OLD.researcher_id
       OR :NEW.project_id    <> :OLD.project_id THEN

        SELECT COUNT(*)
          INTO v_member
          FROM project_record
         WHERE researcher_id = :NEW.researcher_id
           AND project_id    = :NEW.project_id;

        IF v_member = 0 THEN
            RAISE_APPLICATION_ERROR(-20004, 'Researcher is not a member of this project.');
        END IF;
    END IF;
END;
/


-- ---------------------------------------------------------------------
-- T4: RESERVATION - no start in the past, inside the project dates,
--     equipment must be OPERATIONAL (BR10, BR13)
--     Runs only for new bookings or when the time, project or equipment
--     changes (BR20), so a status change (for example a cancellation) is
--     never blocked.
--     The equipment row is locked before its status is read (BR22), so a
--     unit cannot go OUT_OF_SERVICE while it is being booked.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_reservation_period
BEFORE INSERT OR UPDATE ON reservation
FOR EACH ROW
DECLARE
    v_bad         NUMBER;
    v_operational BOOLEAN := FALSE;
BEGIN
    IF INSERTING
       OR :NEW.planned_start <> :OLD.planned_start
       OR :NEW.planned_end   <> :OLD.planned_end
       OR :NEW.project_id    <> :OLD.project_id
       OR :NEW.equipment_id  <> :OLD.equipment_id THEN

        -- 1) A new or rescheduled start cannot be in the past
        IF (INSERTING OR :NEW.planned_start <> :OLD.planned_start)
           AND :NEW.planned_start < SYSDATE THEN
            RAISE_APPLICATION_ERROR(-20005, 'Reservation cannot start in the past.');
        END IF;

        -- 2) The booking must fall inside the project dates
        SELECT COUNT(*)
          INTO v_bad
          FROM project
         WHERE project_id = :NEW.project_id
           AND (start_date > :NEW.planned_start
                OR (finish_date IS NOT NULL AND finish_date < :NEW.planned_end));

        IF v_bad > 0 THEN
            RAISE_APPLICATION_ERROR(-20006, 'Reservation must fall within the project dates.');
        END IF;

        -- 3) The equipment unit must be operational
        FOR e IN (SELECT status
                    FROM equipment
                   WHERE equipment_id = :NEW.equipment_id
                     FOR UPDATE) LOOP
            v_operational := (e.status = 'OPERATIONAL');
        END LOOP;

        IF NOT v_operational THEN
            RAISE_APPLICATION_ERROR(-20007, 'Equipment is not operational.');
        END IF;
    END IF;
END;
/


-- ---------------------------------------------------------------------
-- T5: RESERVATION - every training required by the equipment type must
--     have a certificate that stays valid until planned_end (BR9)
--     Uses the latest version of each training; a NULL validity_months
--     means the certificate never expires.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_reservation_training
BEFORE INSERT OR UPDATE ON reservation
FOR EACH ROW
DECLARE
    v_missing NUMBER;
BEGIN
    IF INSERTING
       OR :NEW.researcher_id <> :OLD.researcher_id
       OR :NEW.equipment_id  <> :OLD.equipment_id
       OR :NEW.planned_end   <> :OLD.planned_end THEN

        -- Count required trainings that have no valid certificate
        SELECT COUNT(*)
          INTO v_missing
          FROM equipment e
          JOIN type_requirement tr ON tr.type_id    = e.type_id
          JOIN training t          ON t.training_id = tr.training_id
         WHERE e.equipment_id = :NEW.equipment_id
           AND NOT EXISTS (
                 SELECT 1
                   FROM training_record r
                  WHERE r.researcher_id = :NEW.researcher_id
                    AND r.training_id   = t.training_id
                    AND r.version = (SELECT MAX(r2.version)
                                       FROM training_record r2
                                      WHERE r2.researcher_id = r.researcher_id
                                        AND r2.training_id   = r.training_id)
                    AND (t.validity_months IS NULL
                         OR ADD_MONTHS(r.complete_date, t.validity_months) >= :NEW.planned_end)
               );

        IF v_missing > 0 THEN
            RAISE_APPLICATION_ERROR(-20008, 'Researcher lacks a valid training certificate for this equipment.');
        END IF;
    END IF;
END;
/


-- ---------------------------------------------------------------------
-- T6: RESERVATION - initial status and allowed status changes (BR12)
--     * A new reservation must start as PENDING.
--     * A cancelled reservation is final.
--     * Only a PENDING reservation can be cancelled.
--     * A reservation with a usage log can be neither cancelled nor
--       marked NO_SHOW.
--     * NO_SHOW can be set only after planned_end.
--     * T11 stops researchers from setting anything except CANCELLED, so
--       only staff can set NO_SHOW. A GRANT cannot do this, because it
--       covers the whole status column and not a single value.
--     NO_SHOW -> PENDING is allowed, so staff can correct a mistake.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_reservation_status
BEFORE INSERT OR UPDATE OF status ON reservation
FOR EACH ROW
DECLARE
    v_logs NUMBER;
BEGIN
    IF INSERTING THEN
        IF :NEW.status <> 'PENDING' THEN
            RAISE_APPLICATION_ERROR(-20018, 'A new reservation must start as PENDING.');
        END IF;
        RETURN;
    END IF;

    -- Writing the same status again changes nothing, so there is nothing to check
    IF :NEW.status = :OLD.status THEN
        RETURN;
    END IF;

    IF :OLD.status = 'CANCELLED' THEN
        RAISE_APPLICATION_ERROR(-20009, 'A cancelled reservation cannot be changed.');
    END IF;

    IF :NEW.status = 'CANCELLED' AND :OLD.status <> 'PENDING' THEN
        RAISE_APPLICATION_ERROR(-20010, 'Only a pending reservation can be cancelled.');
    END IF;

    IF :NEW.status IN ('CANCELLED', 'NO_SHOW') THEN
        SELECT COUNT(*)
          INTO v_logs
          FROM usage_log
         WHERE reservation_id = :NEW.reservation_id;

        IF v_logs > 0 THEN
            RAISE_APPLICATION_ERROR(-20011,
                'A reservation with a usage log cannot be cancelled or marked as no-show.');
        END IF;
    END IF;

    IF :NEW.status = 'NO_SHOW' AND :NEW.planned_end > SYSDATE THEN
        RAISE_APPLICATION_ERROR(-20012, 'No-show can be set only after the planned end.');
    END IF;
END;
/


-- ---------------------------------------------------------------------
-- T7: EQUIPMENT - when a unit becomes OUT_OF_SERVICE, cancel its future
--     PENDING reservations (BR16). Reservations that already have a usage
--     log are never cancelled. Cancelled bookings are not restored.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_equipment_out_of_service
AFTER UPDATE OF status ON equipment
FOR EACH ROW
WHEN (NEW.status = 'OUT_OF_SERVICE' AND OLD.status <> 'OUT_OF_SERVICE')
BEGIN
    UPDATE reservation r
       SET status = 'CANCELLED'
     WHERE r.equipment_id  = :NEW.equipment_id
       AND r.status        = 'PENDING'
       AND r.planned_start > SYSDATE
       AND NOT EXISTS (SELECT 1
                         FROM usage_log l
                        WHERE l.reservation_id = r.reservation_id);
END;
/


-- ---------------------------------------------------------------------
-- T8: MAINTENANCE - no overlap with PENDING reservations, and planned
--     times stay fixed once work has started (BR15, BR16)
--     Delays are recorded in actual_start and actual_end instead.
--     The overlap check also runs when a cancelled or completed record
--     becomes blocking again, because it then takes back its interval.
--     The equipment row is locked first (BR22), as in T9, so maintenance
--     and a booking cannot take the same interval at the same time.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_maintenance_check
BEFORE INSERT OR UPDATE ON maintenance
FOR EACH ROW
DECLARE
    v_conflicts NUMBER;
BEGIN
    -- Planned times cannot move after work has started
    IF UPDATING
       AND :OLD.status IN ('IN_PROGRESS', 'COMPLETED')
       AND (:NEW.planned_start <> :OLD.planned_start
            OR :NEW.planned_end <> :OLD.planned_end) THEN
        RAISE_APPLICATION_ERROR(-20013,
            'Planned maintenance times cannot change once work has started.');
    END IF;

    -- A blocking maintenance period cannot cover a pending reservation
    IF :NEW.status IN ('SCHEDULED', 'IN_PROGRESS')
       AND (INSERTING
            OR :NEW.planned_start <> :OLD.planned_start
            OR :NEW.planned_end   <> :OLD.planned_end
            OR :NEW.equipment_id  <> :OLD.equipment_id
            OR :OLD.status NOT IN ('SCHEDULED', 'IN_PROGRESS')) THEN

        FOR e IN (SELECT equipment_id
                    FROM equipment
                   WHERE equipment_id = :NEW.equipment_id
                     FOR UPDATE) LOOP
            NULL;
        END LOOP;

        SELECT COUNT(*)
          INTO v_conflicts
          FROM reservation r
         WHERE r.equipment_id  = :NEW.equipment_id
           AND r.status        = 'PENDING'
           AND r.planned_start < :NEW.planned_end
           AND r.planned_end   > :NEW.planned_start;

        IF v_conflicts > 0 THEN
            RAISE_APPLICATION_ERROR(-20014,
                'Maintenance overlaps with a pending reservation for this equipment.');
        END IF;
    END IF;
END;
/


-- ---------------------------------------------------------------------
-- T9: RESERVATION - no overlap with other PENDING reservations or with
--     blocking maintenance for the same equipment unit (BR11, BR16)
--
--     Why a compound trigger: a row-level trigger on RESERVATION cannot
--     read RESERVATION itself (ORA-04091, mutating table). The compound
--     trigger collects the affected rows row by row and runs the checks
--     after the statement, where reading the table is allowed.
--
--     Blocking maintenance:
--       SCHEDULED    blocks its planned interval.
--       IN_PROGRESS  blocks until the expected end in actual_end; if that
--                    time is unknown (NULL) or has passed while the work
--                    continues, the unit stays blocked with no end.
--     The equipment row is locked first (BR22), so two sessions cannot
--     book the same unit at the same time.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_reservation_overlap
FOR INSERT OR UPDATE ON reservation
COMPOUND TRIGGER

    TYPE t_booking IS RECORD (
        reservation_id reservation.reservation_id%TYPE,
        equipment_id   reservation.equipment_id%TYPE,
        planned_start  reservation.planned_start%TYPE,
        planned_end    reservation.planned_end%TYPE
    );
    TYPE t_booking_list IS TABLE OF t_booking INDEX BY PLS_INTEGER;

    g_bookings t_booking_list;
    g_count    PLS_INTEGER := 0;

    BEFORE STATEMENT IS
    BEGIN
        g_count := 0;
        g_bookings.DELETE;
    END BEFORE STATEMENT;

    -- Remember every row that becomes (or stays) a PENDING booking with
    -- new times, a new equipment unit, or a restored PENDING status
    AFTER EACH ROW IS
    BEGIN
        IF :NEW.status = 'PENDING'
           AND (INSERTING
                OR :OLD.status <> 'PENDING'
                OR :NEW.planned_start <> :OLD.planned_start
                OR :NEW.planned_end   <> :OLD.planned_end
                OR :NEW.equipment_id  <> :OLD.equipment_id) THEN
            g_count := g_count + 1;
            g_bookings(g_count).reservation_id := :NEW.reservation_id;
            g_bookings(g_count).equipment_id   := :NEW.equipment_id;
            g_bookings(g_count).planned_start  := :NEW.planned_start;
            g_bookings(g_count).planned_end    := :NEW.planned_end;
        END IF;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_conflicts NUMBER;
    BEGIN
        FOR i IN 1 .. g_count LOOP

            -- Lock the equipment row so concurrent bookings are serialized
            FOR e IN (SELECT equipment_id
                        FROM equipment
                       WHERE equipment_id = g_bookings(i).equipment_id
                         FOR UPDATE) LOOP
                NULL;
            END LOOP;

            -- 1) Overlap with another PENDING reservation
            SELECT COUNT(*)
              INTO v_conflicts
              FROM reservation r
             WHERE r.equipment_id   = g_bookings(i).equipment_id
               AND r.status         = 'PENDING'
               AND r.reservation_id <> g_bookings(i).reservation_id
               AND r.planned_start  < g_bookings(i).planned_end
               AND r.planned_end    > g_bookings(i).planned_start;

            IF v_conflicts > 0 THEN
                RAISE_APPLICATION_ERROR(-20015,
                    'The equipment is already reserved for an overlapping period.');
            END IF;

            -- 2) Overlap with blocking maintenance
            SELECT COUNT(*)
              INTO v_conflicts
              FROM maintenance m
             WHERE m.equipment_id = g_bookings(i).equipment_id
               AND (
                     (m.status = 'SCHEDULED'
                      AND m.planned_start < g_bookings(i).planned_end
                      AND m.planned_end   > g_bookings(i).planned_start)
                  OR (m.status = 'IN_PROGRESS'
                      AND m.actual_start < g_bookings(i).planned_end
                      AND (m.actual_end IS NULL
                           OR m.actual_end <= SYSDATE
                           OR m.actual_end > g_bookings(i).planned_start))
                   );

            IF v_conflicts > 0 THEN
                RAISE_APPLICATION_ERROR(-20016,
                    'The equipment is under maintenance during the requested period.');
            END IF;
        END LOOP;

        g_count := 0;
        g_bookings.DELETE;
    END AFTER STATEMENT;

END trg_reservation_overlap;
/


-- ---------------------------------------------------------------------
-- T10: RESERVATION - booking details are frozen once a usage log exists
--      (BR21, historical integrity)
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_reservation_history
BEFORE UPDATE ON reservation
FOR EACH ROW
WHEN (NEW.researcher_id <> OLD.researcher_id
   OR NEW.project_id    <> OLD.project_id
   OR NEW.equipment_id  <> OLD.equipment_id
   OR NEW.planned_start <> OLD.planned_start
   OR NEW.planned_end   <> OLD.planned_end)
DECLARE
    v_logs NUMBER;
BEGIN
    SELECT COUNT(*)
      INTO v_logs
      FROM usage_log
     WHERE reservation_id = :NEW.reservation_id;

    IF v_logs > 0 THEN
        RAISE_APPLICATION_ERROR(-20017,
            'Booking details cannot be changed after a usage log has been recorded.');
    END IF;
END;
/


-- ---------------------------------------------------------------------
-- T11: RESERVATION - researchers manage only their own bookings
--      (BR12, BR22)
--      A researcher connects with a user name equal to their email
--      (assumption 19). If the login name matches a researcher:
--        * the booking must belong to that researcher, before and after
--          the change,
--        * the only status they can set is CANCELLED, so NO_SHOW stays a
--          staff decision.
--      Any other login (staff, DBA, schema owner) is not limited here.
--      Staff who are also researchers use a separate staff login.
--      SESSION_USER is the login name, even though the trigger itself runs
--      with the rights of the schema owner.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_reservation_owner
BEFORE INSERT OR UPDATE ON reservation
FOR EACH ROW
DECLARE
    v_researcher_id researcher.researcher_id%TYPE;
BEGIN
    -- MAX returns NULL instead of NO_DATA_FOUND when nobody matches
    SELECT MAX(researcher_id)
      INTO v_researcher_id
      FROM researcher
     WHERE UPPER(email) = UPPER(SYS_CONTEXT('USERENV', 'SESSION_USER'));

    IF v_researcher_id IS NULL THEN
        RETURN;
    END IF;

    IF :NEW.researcher_id <> v_researcher_id
       OR (UPDATING AND :OLD.researcher_id <> v_researcher_id) THEN
        RAISE_APPLICATION_ERROR(-20019, 'Researchers can manage only their own reservations.');
    END IF;

    IF UPDATING
       AND :NEW.status <> :OLD.status
       AND :NEW.status <> 'CANCELLED' THEN
        RAISE_APPLICATION_ERROR(-20020, 'Researchers can only cancel a reservation; other statuses are set by staff.');
    END IF;
END;
/


-- ---------------------------------------------------------------------
-- T12: PROJECT_RECORD - a project keeps at least one member (BR4)
--      Rejects deleting the last member or moving it to another project.
--      It is a compound trigger for the same reason as T9: the check reads
--      PROJECT_RECORD itself, so it must wait until the statement is done.
--      The project row is locked, so two sessions cannot each remove one
--      of the last two members at the same time.
--      Creating a project with its first member is one transaction in the
--      application (BR4); 07_checks.sql lists projects without members.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_project_last_member
FOR DELETE OR UPDATE OF project_id ON project_record
COMPOUND TRIGGER

    TYPE t_project_list IS TABLE OF project_record.project_id%TYPE INDEX BY PLS_INTEGER;

    g_projects t_project_list;
    g_count    PLS_INTEGER := 0;

    BEFORE STATEMENT IS
    BEGIN
        g_count := 0;
        g_projects.DELETE;
    END BEFORE STATEMENT;

    -- Remember every project that loses a member
    AFTER EACH ROW IS
    BEGIN
        IF DELETING OR :NEW.project_id <> :OLD.project_id THEN
            g_count := g_count + 1;
            g_projects(g_count) := :OLD.project_id;
        END IF;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_members NUMBER;
    BEGIN
        FOR i IN 1 .. g_count LOOP
            FOR p IN (SELECT project_id
                        FROM project
                       WHERE project_id = g_projects(i)
                         FOR UPDATE) LOOP
                NULL;
            END LOOP;

            SELECT COUNT(*)
              INTO v_members
              FROM project_record
             WHERE project_id = g_projects(i);

            IF v_members = 0 THEN
                RAISE_APPLICATION_ERROR(-20021, 'A project must keep at least one researcher.');
            END IF;
        END LOOP;
    END AFTER STATEMENT;

END trg_project_last_member;
/


-- ---------------------------------------------------------------------
-- T13: TRAINING_RECORD - a higher version cannot have an earlier
--      completion date (BR7)
--      A statement-level trigger (no FOR EACH ROW) may read its own table.
--      It pairs each completion (a) with the lower versions (b) of the same
--      researcher and course. Equal dates are allowed.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_training_record_order
AFTER INSERT OR UPDATE ON training_record
DECLARE
    v_wrong_order NUMBER;
BEGIN
    SELECT COUNT(*)
      INTO v_wrong_order
      FROM training_record a
      JOIN training_record b ON b.researcher_id = a.researcher_id
                            AND b.training_id   = a.training_id
                            AND b.version       < a.version
     WHERE a.complete_date < b.complete_date;

    IF v_wrong_order > 0 THEN
        RAISE_APPLICATION_ERROR(-20022, 'A higher version cannot have an earlier completion date.');
    END IF;
END;
/


-- ---------------------------------------------------------------------
-- T14: MAINTENANCE - cancel bookings that maintenance covers completely
--      (BR16; maintenance delays in Sections 1 and 2)
--      Runs when the expected or real end is recorded. A PENDING booking is
--      cancelled only if its whole interval lies between actual_start and
--      actual_end, and it has no usage log.
--      A partly covered booking stays PENDING: the researcher uses the
--      remaining time or cancels it.
--      While actual_end is NULL the end is unknown, so nothing is cancelled
--      yet; T2 and T9 still keep the unit blocked.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_maintenance_delay
AFTER INSERT OR UPDATE OF actual_start, actual_end, status ON maintenance
FOR EACH ROW
WHEN (NEW.status IN ('IN_PROGRESS', 'COMPLETED')
      AND NEW.actual_start IS NOT NULL
      AND NEW.actual_end   IS NOT NULL)
BEGIN
    UPDATE reservation r
       SET status = 'CANCELLED'
     WHERE r.equipment_id   = :NEW.equipment_id
       AND r.status         = 'PENDING'
       AND r.planned_start >= :NEW.actual_start
       AND r.planned_end   <= :NEW.actual_end
       AND NOT EXISTS (SELECT 1
                         FROM usage_log l
                        WHERE l.reservation_id = r.reservation_id);
END;
/
