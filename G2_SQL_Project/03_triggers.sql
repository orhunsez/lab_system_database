-- CENG315 G2 - 03_triggers.sql
-- Run after 01_tables.sql and 02_views.sql


-- T1: Training date (BR8)
-- Future completion date is rejected
CREATE OR REPLACE TRIGGER trg_training_record_date
BEFORE INSERT OR UPDATE ON training_record
FOR EACH ROW
BEGIN
    IF :NEW.complete_date > SYSDATE THEN
        RAISE_APPLICATION_ERROR(-20001, 'Completion date cannot be in the future.');
    END IF;
END;
/


-- T2: Usage log checks (BR16 BR17)
-- Cancelled booking cannot be logged
-- Actual start and end cannot be in the future
-- Cannot start before the reserved time
-- No new session during maintenance
-- An open log can always be closed
CREATE OR REPLACE TRIGGER trg_usage_log_check
BEFORE INSERT OR UPDATE ON usage_log
FOR EACH ROW
DECLARE
    v_cancelled   NUMBER;
    v_early       NUMBER;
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

    IF :NEW.actual_end > SYSDATE THEN
        RAISE_APPLICATION_ERROR(-20025, 'Actual end cannot be in the future.');
    END IF;

    IF INSERTING
       OR :NEW.actual_start   <> :OLD.actual_start
       OR :NEW.reservation_id <> :OLD.reservation_id THEN

        SELECT COUNT(*)
          INTO v_early
          FROM reservation
         WHERE reservation_id = :NEW.reservation_id
           AND planned_start  > :NEW.actual_start;

        IF v_early > 0 THEN
            RAISE_APPLICATION_ERROR(-20024, 'A session cannot start before the reserved time.');
        END IF;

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


-- T3: Project membership (BR5)
-- Researcher must be a member of the project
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


-- T4: Booking time and equipment (BR10 BR13)
-- Start cannot be in the past
-- Booking must be inside the project dates
-- Equipment must be OPERATIONAL
-- Cancelling is not affected
CREATE OR REPLACE TRIGGER trg_reservation_period
BEFORE INSERT OR UPDATE ON reservation
FOR EACH ROW
DECLARE
    v_bad    NUMBER;
    v_status equipment.status%TYPE;
BEGIN
    IF INSERTING
       OR :NEW.planned_start <> :OLD.planned_start
       OR :NEW.planned_end   <> :OLD.planned_end
       OR :NEW.project_id    <> :OLD.project_id
       OR :NEW.equipment_id  <> :OLD.equipment_id THEN

        IF (INSERTING OR :NEW.planned_start <> :OLD.planned_start)
           AND :NEW.planned_start < SYSDATE THEN
            RAISE_APPLICATION_ERROR(-20005, 'Reservation cannot start in the past.');
        END IF;

        SELECT COUNT(*)
          INTO v_bad
          FROM project
         WHERE project_id = :NEW.project_id
           AND (start_date > :NEW.planned_start
                OR (finish_date IS NOT NULL AND finish_date + 1 < :NEW.planned_end));

        IF v_bad > 0 THEN
            RAISE_APPLICATION_ERROR(-20006, 'Reservation must fall within the project dates.');
        END IF;

        -- Lock the equipment and read its status
        BEGIN
            SELECT status
              INTO v_status
              FROM equipment
             WHERE equipment_id = :NEW.equipment_id
               FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_status := NULL;
        END;

        IF v_status IS NULL OR v_status <> 'OPERATIONAL' THEN
            RAISE_APPLICATION_ERROR(-20007, 'Equipment is not operational.');
        END IF;
    END IF;
END;
/


-- T5: Training certificates (BR9)
-- Every required training is needed
-- Only the latest version counts
-- Certificate must be valid until the booking ends
-- NULL validity never expires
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


-- T6: Booking status changes (BR12)
-- New booking starts as PENDING
-- PENDING can become CANCELLED or NO_SHOW
-- NO_SHOW can go back to PENDING
-- CANCELLED is final
-- NO_SHOW only after the planned end
-- No cancelling after the planned end
-- A used booking cannot be CANCELLED or NO_SHOW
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

    IF :NEW.status = :OLD.status THEN
        RETURN;
    END IF;

    IF :OLD.status = 'CANCELLED' THEN
        RAISE_APPLICATION_ERROR(-20009, 'A cancelled reservation cannot be changed.');
    END IF;

    IF :NEW.status = 'CANCELLED' AND :OLD.status <> 'PENDING' THEN
        RAISE_APPLICATION_ERROR(-20010, 'Only a pending reservation can be cancelled.');
    END IF;

    IF :NEW.status = 'CANCELLED' AND :NEW.planned_end <= SYSDATE THEN
        RAISE_APPLICATION_ERROR(-20026, 'A reservation cannot be cancelled after its planned end.');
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


-- T7: Equipment goes OUT_OF_SERVICE or RETIRED (BR16)
-- Future PENDING bookings are cancelled
-- Used bookings are kept
CREATE OR REPLACE TRIGGER trg_equipment_out_of_service
AFTER UPDATE OF status ON equipment
FOR EACH ROW
WHEN (NEW.status <> 'OPERATIONAL' AND OLD.status = 'OPERATIONAL')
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


-- T8: Maintenance checks (BR15 BR16)
-- Planned times never change
-- Delays go into actual times
-- Cannot be scheduled over a PENDING booking
-- Actual start cannot be in the future
-- COMPLETED work cannot end in the future
CREATE OR REPLACE TRIGGER trg_maintenance_check
BEFORE INSERT OR UPDATE ON maintenance
FOR EACH ROW
DECLARE
    v_conflicts NUMBER;
    v_equipment equipment.equipment_id%TYPE;
BEGIN
    IF UPDATING
       AND (:NEW.planned_start <> :OLD.planned_start
            OR :NEW.planned_end <> :OLD.planned_end) THEN
        RAISE_APPLICATION_ERROR(-20013,
            'Planned maintenance times cannot change; cancel the record and schedule a new one.');
    END IF;

    IF :NEW.actual_start > SYSDATE THEN
        RAISE_APPLICATION_ERROR(-20027, 'Maintenance cannot have started in the future.');
    END IF;

    IF :NEW.status = 'COMPLETED' AND :NEW.actual_end > SYSDATE THEN
        RAISE_APPLICATION_ERROR(-20028, 'Completed maintenance cannot end in the future.');
    END IF;

    IF :NEW.status IN ('SCHEDULED', 'IN_PROGRESS')
       AND (INSERTING
            OR :NEW.equipment_id  <> :OLD.equipment_id
            OR :OLD.status NOT IN ('SCHEDULED', 'IN_PROGRESS')) THEN

        -- Lock the equipment
        BEGIN
            SELECT equipment_id
              INTO v_equipment
              FROM equipment
             WHERE equipment_id = :NEW.equipment_id
               FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                NULL;
        END;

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


-- T9: Booking overlap (BR11 BR16)
-- No overlap with another PENDING booking
-- No booking during SCHEDULED maintenance
-- No booking during IN_PROGRESS maintenance
-- Compound trigger avoids the mutating table error
CREATE OR REPLACE TRIGGER trg_reservation_overlap
FOR INSERT OR UPDATE ON reservation
COMPOUND TRIGGER

    -- Check maintenance for each changed row
    AFTER EACH ROW IS
        v_conflicts NUMBER;
        v_equipment equipment.equipment_id%TYPE;
    BEGIN
        IF :NEW.status = 'PENDING'
           AND (INSERTING
                OR :OLD.status <> 'PENDING'
                OR :NEW.planned_start <> :OLD.planned_start
                OR :NEW.planned_end   <> :OLD.planned_end
                OR :NEW.equipment_id  <> :OLD.equipment_id) THEN

            BEGIN
                SELECT equipment_id
                  INTO v_equipment
                  FROM equipment
                 WHERE equipment_id = :NEW.equipment_id
                   FOR UPDATE;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    NULL;
            END;

            SELECT COUNT(*)
              INTO v_conflicts
              FROM maintenance m
             WHERE m.equipment_id = :NEW.equipment_id
               AND (
                     (m.status = 'SCHEDULED'
                      AND m.planned_start < :NEW.planned_end
                      AND m.planned_end   > :NEW.planned_start)
                  OR (m.status = 'IN_PROGRESS'
                      AND m.actual_start < :NEW.planned_end
                      AND (m.actual_end IS NULL
                           OR m.actual_end <= SYSDATE
                           OR m.actual_end > :NEW.planned_start))
                   );

            IF v_conflicts > 0 THEN
                RAISE_APPLICATION_ERROR(-20016,
                    'The equipment is under maintenance during the requested period.');
            END IF;
        END IF;
    END AFTER EACH ROW;

    -- Check overlaps after the statement
    AFTER STATEMENT IS
        v_conflicts NUMBER;
    BEGIN
        SELECT COUNT(*)
          INTO v_conflicts
          FROM reservation a
          JOIN reservation b ON b.equipment_id   = a.equipment_id
                            AND b.reservation_id > a.reservation_id
                            AND b.planned_start  < a.planned_end
                            AND b.planned_end    > a.planned_start
         WHERE a.status = 'PENDING'
           AND b.status = 'PENDING';

        IF v_conflicts > 0 THEN
            RAISE_APPLICATION_ERROR(-20015,
                'The equipment is already reserved for an overlapping period.');
        END IF;
    END AFTER STATEMENT;

END trg_reservation_overlap;
/


-- T10: Booking history (BR21)
-- Used booking details cannot be edited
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


-- T11: Booking owner (BR22)
-- Login name is the researcher email
-- Researcher manages only own bookings
-- Researcher can only set CANCELLED
-- Staff logins are not limited here
CREATE OR REPLACE TRIGGER trg_reservation_owner
BEFORE INSERT OR UPDATE ON reservation
FOR EACH ROW
DECLARE
    v_researcher_id researcher.researcher_id%TYPE;
BEGIN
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


-- T12: Project members (BR4)
-- Last member cannot be deleted
-- Last member cannot be moved
CREATE OR REPLACE TRIGGER trg_project_last_member
FOR DELETE OR UPDATE OF project_id ON project_record
COMPOUND TRIGGER

    -- Lock the project that loses a member
    BEFORE EACH ROW IS
        v_project project.project_id%TYPE;
    BEGIN
        IF DELETING OR :NEW.project_id <> :OLD.project_id THEN
            SELECT project_id
              INTO v_project
              FROM project
             WHERE project_id = :OLD.project_id
               FOR UPDATE;
        END IF;
    END BEFORE EACH ROW;

    -- No project may be left without members
    AFTER STATEMENT IS
        v_empty NUMBER;
    BEGIN
        SELECT COUNT(*)
          INTO v_empty
          FROM project p
         WHERE NOT EXISTS (SELECT 1
                             FROM project_record pr
                            WHERE pr.project_id = p.project_id);

        IF v_empty > 0 THEN
            RAISE_APPLICATION_ERROR(-20021, 'A project must keep at least one researcher.');
        END IF;
    END AFTER STATEMENT;

END trg_project_last_member;
/


-- T13: Training version order (BR7)
-- Newer version cannot have an older date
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


-- T14: Maintenance delay (BR16)
-- Fully covered PENDING booking is cancelled
-- Partly covered booking stays PENDING
-- Unknown end cancels nothing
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
       AND r.planned_end    > SYSDATE
       AND NOT EXISTS (SELECT 1
                         FROM usage_log l
                        WHERE l.reservation_id = r.reservation_id);
END;
/