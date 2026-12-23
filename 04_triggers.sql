-- CENG 315 | Group 2 | Oracle PL/SQL
-- Run as the project owner after 03_views.sql, before 05_roles.sql.
-- SQL Developer: Run Script (F5). No seed data is changed by this file.
-- BR22 grant contract for 05_roles.sql:
--   Only lab staff receive EXECUTE on lab_attendance and INSERT/UPDATE
--   on USAGE_LOG (never DELETE). Restrict project creation to the procedure.
--   Researchers use owner procedures limited to their own bookings, never
--   direct RESERVATION DML. No role receives direct PROJECT INSERT.
--   Owner and DBA are trusted. The caller controls COMMIT and ROLLBACK.
-- Time intervals are half-open [start, end). Tests use -20xxx error codes.
SET DEFINE OFF
WHENEVER SQLERROR EXIT FAILURE ROLLBACK

-- BR4. Insert the project and its first member as a single unit.
CREATE OR REPLACE PROCEDURE create_project_with_member (
    p_project_id NUMBER, p_title VARCHAR2, p_start DATE,
    p_finish DATE, p_researcher_id NUMBER
) AUTHID DEFINER AS
BEGIN
    SAVEPOINT c315_new_project;
    INSERT INTO PROJECT (project_id, project_title, start_date, finish_date)
    VALUES (p_project_id, p_title, p_start, p_finish);
    INSERT INTO PROJECT_RECORD (researcher_id, project_id)
    VALUES (p_researcher_id, p_project_id);
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO c315_new_project;
        RAISE;
END;
/

-- BR4. Lock each affected parent before checking the final membership set.
CREATE OR REPLACE TRIGGER trg_project_members
FOR DELETE OR UPDATE ON PROJECT_RECORD
COMPOUND TRIGGER
    TYPE id_list IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    ids id_list;
    BEFORE EACH ROW IS
        v_id NUMBER;
    BEGIN
        SELECT project_id INTO v_id FROM PROJECT
        WHERE project_id = :OLD.project_id FOR UPDATE;
        ids(ids.COUNT + 1) := v_id;
    END BEFORE EACH ROW;
    AFTER STATEMENT IS
        v_count NUMBER;
        v_id NUMBER;
    BEGIN
        FOR i IN 1 .. ids.COUNT LOOP
            v_id := ids(i);
            SELECT COUNT(*) INTO v_count FROM PROJECT_RECORD
            WHERE project_id = v_id;
            IF v_count = 0 THEN
                RAISE_APPLICATION_ERROR(-20004, 'BR4: project needs at least one member.');
            END IF;
        END LOOP;
    END AFTER STATEMENT;
END trg_project_members;
/

-- BR7, BR8. Serialize renewals for one researcher. Compare versions only
-- after the statement, when the whole set of completions is visible.
CREATE OR REPLACE TRIGGER trg_training_dates
BEFORE INSERT OR UPDATE ON TRAINING_RECORD
FOR EACH ROW
DECLARE
    v_id NUMBER;
BEGIN
    IF :NEW.complete_date > SYSDATE THEN
        RAISE_APPLICATION_ERROR(-20008, 'BR8: future training completion.');
    END IF;
    SELECT researcher_id INTO v_id FROM RESEARCHER
    WHERE researcher_id = :NEW.researcher_id FOR UPDATE;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20080, 'Unknown researcher.');
END;
/

CREATE OR REPLACE TRIGGER trg_training_order
AFTER INSERT OR UPDATE ON TRAINING_RECORD
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM (
        SELECT complete_date, LAG(complete_date) OVER (
            PARTITION BY researcher_id, training_id ORDER BY version
        ) AS previous_date
        FROM TRAINING_RECORD
    )
    WHERE complete_date < previous_date AND ROWNUM = 1;
    IF v_count > 0 THEN
        RAISE_APPLICATION_ERROR(-20007, 'BR7: later version has an earlier date.');
    END IF;
END;
/

-- BR12, BR22. Staff-only entry point for NO_SHOW. The private flag is
-- restored on failure. The caller cannot set it through the package spec.
CREATE OR REPLACE PACKAGE lab_attendance AUTHID DEFINER AS
    FUNCTION marking_absence RETURN BOOLEAN;
    PROCEDURE mark_no_show(p_reservation_id NUMBER);
END lab_attendance;
/
CREATE OR REPLACE PACKAGE BODY lab_attendance AS
    g_marking BOOLEAN := FALSE;
    FUNCTION marking_absence RETURN BOOLEAN IS
    BEGIN
        RETURN g_marking;
    END;
    PROCEDURE mark_no_show(p_reservation_id NUMBER) IS
    BEGIN
        g_marking := TRUE;
        UPDATE RESERVATION SET status = 'NO_SHOW'
        WHERE reservation_id = p_reservation_id AND status = 'PENDING';
        g_marking := FALSE;
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20120, 'BR12: no pending booking found.');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            g_marking := FALSE;
            RAISE;
    END;
END lab_attendance;
/

-- BR5, BR9-BR13, BR16, BR20-BR22. Only booking-detail changes need
-- eligibility checks. A past start must not prevent attendance updates.
CREATE OR REPLACE TRIGGER trg_reservation_rules
BEFORE INSERT OR UPDATE ON RESERVATION
FOR EACH ROW
DECLARE
    v_count NUMBER;
    v_type NUMBER;
    v_condition EQUIPMENT.status%TYPE;
    v_start DATE;
    v_finish DATE;
    v_details BOOLEAN := FALSE;
BEGIN
    IF INSERTING THEN
        IF :NEW.status <> 'PENDING' THEN
            RAISE_APPLICATION_ERROR(-20012, 'BR12: initial status must be PENDING.');
        END IF;
        v_details := TRUE;
    ELSE
        v_details := :OLD.equipment_id <> :NEW.equipment_id
                  OR :OLD.project_id <> :NEW.project_id
                  OR :OLD.researcher_id <> :NEW.researcher_id
                  OR :OLD.planned_start <> :NEW.planned_start
                  OR :OLD.planned_end <> :NEW.planned_end;
        SELECT COUNT(*) INTO v_count FROM USAGE_LOG
        WHERE reservation_id = :OLD.reservation_id;
        IF v_count > 0 AND (:OLD.researcher_id <> :NEW.researcher_id
            OR :OLD.project_id <> :NEW.project_id
            OR :OLD.equipment_id <> :NEW.equipment_id) THEN
            RAISE_APPLICATION_ERROR(-20021, 'BR21: logged booking identity is fixed.');
        END IF;
        IF :NEW.status <> :OLD.status THEN
            IF :OLD.status <> 'PENDING' OR v_count > 0 THEN
                RAISE_APPLICATION_ERROR(-20121, 'BR12: status change not allowed.');
            END IF;
            IF :NEW.status = 'NO_SHOW' AND
               (NOT lab_attendance.marking_absence() OR SYSDATE < :OLD.planned_end
                OR SYSDATE < :NEW.planned_end) THEN
                RAISE_APPLICATION_ERROR(-20122, 'BR12: staff must confirm absence after the booking ends.');
            END IF;
        END IF;
    END IF;

    IF v_details THEN
        -- BR22. All writers for the same unit use the same parent lock.
        SELECT type_id, status INTO v_type, v_condition FROM EQUIPMENT
        WHERE equipment_id = :NEW.equipment_id FOR UPDATE;
        IF v_condition <> 'OPERATIONAL' THEN
            RAISE_APPLICATION_ERROR(-20013, 'BR13: equipment is not operational.');
        END IF;
        IF (INSERTING OR :NEW.planned_start <> :OLD.planned_start)
           AND :NEW.planned_start < SYSDATE THEN
            RAISE_APPLICATION_ERROR(-20010, 'BR10: start is in the past.');
        END IF;
        SELECT start_date, finish_date INTO v_start, v_finish FROM PROJECT
        WHERE project_id = :NEW.project_id;
        IF :NEW.planned_start < v_start OR :NEW.planned_end > v_finish THEN
            RAISE_APPLICATION_ERROR(-20100, 'BR10: outside project dates.');
        END IF;
        SELECT COUNT(*) INTO v_count FROM PROJECT_RECORD
        WHERE project_id = :NEW.project_id AND researcher_id = :NEW.researcher_id;
        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20005, 'BR5: researcher is not a project member.');
        END IF;
        -- BR9. Reject if even one requirement lacks a valid latest certificate.
        SELECT COUNT(*) INTO v_count FROM TYPE_REQUIREMENT req
        WHERE req.type_id = v_type AND NOT EXISTS (
            SELECT 1 FROM certificate_expiry_view c
            WHERE c.training_id = req.training_id
              AND c.researcher_id = :NEW.researcher_id
              AND c.is_latest = 'Y'
              AND (c.expire_date IS NULL OR c.expire_date >= :NEW.planned_end)
        );
        IF v_count > 0 THEN
            RAISE_APPLICATION_ERROR(-20009, 'BR9: missing or expired training.');
        END IF;
        -- BR16. An unknown or expired estimate leaves the block open.
        SELECT COUNT(*) INTO v_count FROM MAINTENANCE m
        WHERE m.equipment_id = :NEW.equipment_id AND (
            (m.status = 'SCHEDULED' AND m.planned_start < :NEW.planned_end
             AND :NEW.planned_start < m.planned_end)
            OR (m.status = 'IN_PROGRESS' AND m.actual_start < :NEW.planned_end
                AND (m.actual_end IS NULL OR m.actual_end <= SYSDATE
                     OR :NEW.planned_start < m.actual_end))
        );
        IF v_count > 0 THEN
            RAISE_APPLICATION_ERROR(-20016, 'BR16: maintenance blocks this booking.');
        END IF;
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20050, 'Unknown project or equipment.');
END;
/

-- BR11, BR22. Statement-level check also catches two new rows in one INSERT.
-- No row-level read of RESERVATION. Adjacent intervals are allowed.
CREATE OR REPLACE TRIGGER trg_reservation_overlap
AFTER INSERT OR UPDATE OF equipment_id, planned_start, planned_end, status ON RESERVATION
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM RESERVATION a JOIN RESERVATION b
      ON a.equipment_id = b.equipment_id AND a.reservation_id < b.reservation_id
    WHERE a.status = 'PENDING' AND b.status = 'PENDING'
      AND a.planned_start < b.planned_end AND b.planned_start < a.planned_end
      AND ROWNUM = 1;
    IF v_count > 0 THEN
        RAISE_APPLICATION_ERROR(-20011, 'BR11: overlapping pending reservations.');
    END IF;
END;
/

-- BR14-BR16, BR22. Preserve the original plan. A delay to existing work
-- is recorded even if it affects a booking. Staff review the affected slot.
CREATE OR REPLACE TRIGGER trg_maintenance_rules
BEFORE INSERT OR UPDATE ON MAINTENANCE
FOR EACH ROW
DECLARE
    v_id NUMBER;
    v_count NUMBER;
BEGIN
    IF INSERTING AND :NEW.status <> 'SCHEDULED' THEN
        RAISE_APPLICATION_ERROR(-20014, 'BR14: maintenance must begin as SCHEDULED.');
    END IF;
    IF UPDATING AND (:NEW.planned_start <> :OLD.planned_start
                     OR :NEW.planned_end <> :OLD.planned_end) THEN
        RAISE_APPLICATION_ERROR(-20015, 'BR15: cancel and reschedule to change planned times.');
    END IF;
    SELECT equipment_id INTO v_id FROM EQUIPMENT
    WHERE equipment_id = :NEW.equipment_id FOR UPDATE;
    IF :NEW.status = 'SCHEDULED' OR
       (:NEW.status = 'IN_PROGRESS' AND :NEW.equipment_id <> :OLD.equipment_id) THEN
        SELECT COUNT(*) INTO v_count FROM RESERVATION r
        WHERE r.equipment_id = v_id AND r.status = 'PENDING'
          AND r.planned_start < :NEW.planned_end
          AND :NEW.planned_start < r.planned_end;
        IF v_count > 0 THEN
            RAISE_APPLICATION_ERROR(-20160, 'BR16: booking blocks scheduled maintenance.');
        END IF;
    END IF;
    IF :NEW.status = 'IN_PROGRESS' THEN
        IF :NEW.actual_start IS NULL THEN
            RAISE_APPLICATION_ERROR(-20150, 'BR15: maintenance start required.');
        END IF;
        SELECT COUNT(*) INTO v_count FROM USAGE_LOG u
        JOIN RESERVATION r ON r.reservation_id = u.reservation_id
        WHERE r.equipment_id = v_id
          AND (u.actual_end IS NULL OR u.actual_end > :NEW.actual_start);
        IF v_count > 0 THEN
            RAISE_APPLICATION_ERROR(-20161, 'BR16: unit in use during maintenance.');
        END IF;
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20162, 'Unknown maintenance equipment.');
END;
/

-- BR16. Only a transition to OUT_OF_SERVICE cancels unlogged future slots.
-- A status-only update in trg_reservation_rules does not query EQUIPMENT.
CREATE OR REPLACE TRIGGER trg_equipment_unavailable
AFTER UPDATE OF status ON EQUIPMENT
FOR EACH ROW
BEGIN
    IF :NEW.status = 'OUT_OF_SERVICE' AND :OLD.status <> 'OUT_OF_SERVICE' THEN
        UPDATE RESERVATION r SET status = 'CANCELLED'
        WHERE r.equipment_id = :NEW.equipment_id AND r.status = 'PENDING'
          AND r.planned_start > SYSDATE
          AND NOT EXISTS (SELECT 1 FROM USAGE_LOG u
                          WHERE u.reservation_id = r.reservation_id);
    END IF;
END;
/

-- BR12, BR16-BR18, BR21, BR22. A closed log can be entered retrospectively
-- for NO_SHOW. Check the actual session time even for late data entry.
CREATE OR REPLACE TRIGGER trg_usage_rules
BEFORE INSERT OR UPDATE ON USAGE_LOG
FOR EACH ROW
DECLARE
    v_unit NUMBER;
    v_locked NUMBER;
    v_status RESERVATION.status%TYPE;
    v_count NUMBER;
BEGIN
    IF UPDATING AND :NEW.reservation_id <> :OLD.reservation_id THEN
        RAISE_APPLICATION_ERROR(-20170, 'BR21: cannot move a log between reservations.');
    END IF;
    IF :NEW.actual_start > SYSDATE OR :NEW.actual_end > SYSDATE THEN
        RAISE_APPLICATION_ERROR(-20018, 'BR17-BR18: usage times cannot be in the future.');
    END IF;
    SELECT equipment_id INTO v_unit FROM RESERVATION
    WHERE reservation_id = :NEW.reservation_id;
    SELECT equipment_id INTO v_locked FROM EQUIPMENT
    WHERE equipment_id = v_unit FOR UPDATE;
    SELECT status, equipment_id INTO v_status, v_unit FROM RESERVATION
    WHERE reservation_id = :NEW.reservation_id FOR UPDATE;
    IF v_unit <> v_locked THEN
        RAISE_APPLICATION_ERROR(-20220, 'BR22: equipment changed. Retry the transaction.');
    END IF;
    IF v_status = 'CANCELLED' THEN
        RAISE_APPLICATION_ERROR(-20017, 'BR17: cancelled booking cannot have a usage log.');
    END IF;
    SELECT COUNT(*) INTO v_count FROM MAINTENANCE m
    WHERE m.equipment_id = v_unit AND (
        (m.status = 'SCHEDULED' AND :NEW.actual_start >= m.planned_start
         AND :NEW.actual_start < m.planned_end)
        OR (m.status = 'IN_PROGRESS' AND :NEW.actual_start >= m.actual_start)
        OR (m.status = 'COMPLETED' AND :NEW.actual_start >= m.actual_start
            AND :NEW.actual_start < m.actual_end)
    );
    IF v_count > 0 THEN
        RAISE_APPLICATION_ERROR(-20163, 'BR16: handover during maintenance.');
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20171, 'Unknown reservation or equipment.');
END;
/

-- Section 6.1, individually reservable equipment. Enforce physical exclusivity.
CREATE OR REPLACE TRIGGER trg_usage_overlap
AFTER INSERT OR UPDATE ON USAGE_LOG
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM USAGE_LOG a
    JOIN RESERVATION ra ON ra.reservation_id = a.reservation_id
    JOIN RESERVATION rb ON rb.equipment_id = ra.equipment_id
    JOIN USAGE_LOG b ON b.reservation_id = rb.reservation_id
    WHERE a.log_id < b.log_id
      AND (b.actual_end IS NULL OR a.actual_start < b.actual_end)
      AND (a.actual_end IS NULL OR b.actual_start < a.actual_end)
      AND ROWNUM = 1;
    IF v_count > 0 THEN
        RAISE_APPLICATION_ERROR(-20180, 'Section 6.1: overlapping equipment usage.');
    END IF;
END;
/

-- Fail visibly if Oracle created an invalid object. See USER_ERRORS for details.
SELECT name, type, line, position, text FROM USER_ERRORS
WHERE name IN ('CREATE_PROJECT_WITH_MEMBER','TRG_PROJECT_MEMBERS',
    'TRG_TRAINING_DATES','TRG_TRAINING_ORDER','LAB_ATTENDANCE',
    'TRG_RESERVATION_RULES','TRG_RESERVATION_OVERLAP','TRG_MAINTENANCE_RULES',
    'TRG_EQUIPMENT_UNAVAILABLE','TRG_USAGE_RULES','TRG_USAGE_OVERLAP')
ORDER BY name, type, sequence;

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count FROM USER_OBJECTS
    WHERE status = 'VALID' AND (
        (object_type = 'TRIGGER' AND object_name IN (
            'TRG_PROJECT_MEMBERS','TRG_TRAINING_DATES','TRG_TRAINING_ORDER',
            'TRG_RESERVATION_RULES','TRG_RESERVATION_OVERLAP','TRG_MAINTENANCE_RULES',
            'TRG_EQUIPMENT_UNAVAILABLE','TRG_USAGE_RULES','TRG_USAGE_OVERLAP'))
        OR (object_type = 'PROCEDURE' AND object_name = 'CREATE_PROJECT_WITH_MEMBER')
        OR (object_type IN ('PACKAGE','PACKAGE BODY') AND object_name = 'LAB_ATTENDANCE')
    );
    IF v_count <> 12 THEN
        RAISE_APPLICATION_ERROR(-20999, 'Check compilation errors in USER_ERRORS.');
    END IF;
END;
/
WHENEVER SQLERROR CONTINUE NONE
SET DEFINE ON
