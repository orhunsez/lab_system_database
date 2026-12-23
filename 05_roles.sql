-- CENG 315 | Group 2 | Oracle 19c | Sections 2, 2.1 and 6.1, BR22
-- Run as the project schema owner in the project PDB after 04_triggers.sql.
-- SQL Developer Run Script (F5) or SQLcl. Requires CREATE VIEW, CREATE
-- PROCEDURE and CREATE ROLE. A DBA can run just the five CREATE ROLE
-- statements first if the schema owner lacks CREATE ROLE. In that case
-- skip those statements when running the rest as the owner.
-- Fresh project roles only. A name collision stops installation to avoid
-- granting privileges to an unrelated existing role. DDL auto-commits.
-- No account creation or role assignment. Use separate university accounts
-- without inherited access to the underlying tables. Qualify object names
-- with the owner schema when connecting as another user.
SET DEFINE OFF
WHENEVER SQLERROR EXIT FAILURE ROLLBACK

-- 1. One local role per Section 2 user category.
CREATE ROLE c315_project_dba;
CREATE ROLE c315_researcher;
CREATE ROLE c315_lab_staff;
CREATE ROLE c315_training_staff;
CREATE ROLE c315_maintenance_staff;

-- 2. Section 6.1. The database login must exactly match RESEARCHER.email.
-- Use quoted login names for lowercase emails. No matching row = no data.
CREATE OR REPLACE VIEW my_projects_v AS
SELECT p.project_id, p.project_title, p.start_date, p.finish_date
FROM PROJECT p
JOIN PROJECT_RECORD pr ON pr.project_id = p.project_id
JOIN RESEARCHER r ON r.researcher_id = pr.researcher_id
WHERE r.email = SYS_CONTEXT('USERENV', 'SESSION_USER')
WITH READ ONLY;

CREATE OR REPLACE VIEW my_certificates_v AS
SELECT c.*
FROM certificate_expiry_view c
JOIN RESEARCHER r ON r.researcher_id = c.researcher_id
WHERE r.email = SYS_CONTEXT('USERENV', 'SESSION_USER')
WITH READ ONLY;

CREATE OR REPLACE VIEW my_reservations_v AS
SELECT v.*
FROM reservation_view v
JOIN RESEARCHER r ON r.researcher_id = v.researcher_id
WHERE r.email = SYS_CONTEXT('USERENV', 'SESSION_USER')
WITH READ ONLY;

CREATE OR REPLACE VIEW my_usage_v AS
SELECT u.*
FROM usage_duration_view u
JOIN RESEARCHER r ON r.researcher_id = u.researcher_id
WHERE r.email = SYS_CONTEXT('USERENV', 'SESSION_USER')
WITH READ ONLY;

-- BR11, BR13, BR16. Expose busy intervals without booking or user IDs.
-- A NULL busy_until means the maintenance end is still unknown.
-- Physical condition is available separately in EQUIPMENT.status.
CREATE OR REPLACE VIEW equipment_busy_v AS
SELECT equipment_id, planned_start AS busy_from, planned_end AS busy_until
FROM RESERVATION
WHERE status = 'PENDING' AND planned_end > SYSDATE
UNION ALL
SELECT equipment_id, planned_start, planned_end
FROM MAINTENANCE
WHERE status = 'SCHEDULED' AND planned_end > SYSDATE
UNION ALL
SELECT equipment_id, actual_start,
       CASE WHEN actual_end > SYSDATE THEN actual_end ELSE NULL END
FROM MAINTENANCE WHERE status = 'IN_PROGRESS'
WITH READ ONLY;

-- Maintenance staff need the schedule and affected bookings, not identities.
CREATE OR REPLACE VIEW maintenance_bookings_v AS
SELECT r.reservation_id, r.equipment_id, r.planned_start, r.planned_end,
       r.display_status
FROM reservation_view r
WHERE r.stored_status = 'PENDING' AND (
    r.planned_end > SYSDATE OR r.display_status = 'IN_USE'
    OR EXISTS (
        SELECT 1 FROM MAINTENANCE m
        WHERE m.equipment_id = r.equipment_id
          AND m.status <> 'CANCELLED'
          AND LEAST(m.planned_start, NVL(m.actual_start, m.planned_start)) < r.planned_end
          AND ((m.status = 'IN_PROGRESS' AND (m.actual_end IS NULL OR m.actual_end <= SYSDATE))
               OR r.planned_start < GREATEST(m.planned_end, NVL(m.actual_end, m.planned_end)))
    )
)
WITH READ ONLY;

CREATE OR REPLACE VIEW training_roster_v AS
SELECT researcher_id, first_name, last_name, email FROM RESEARCHER
WITH READ ONLY;

-- 3. BR5, BR9-BR13, BR16, BR22. Never accept researcher_id or status
-- from the caller. Supply an unused booking ID as in 01_tables.sql.
-- 04_triggers.sql checks membership, training, equipment and overlaps.
-- The calling transaction decides whether to commit.
CREATE OR REPLACE PACKAGE researcher_booking AUTHID DEFINER AS
    PROCEDURE book_equipment(
        p_reservation_id NUMBER, p_project_id NUMBER, p_equipment_id NUMBER,
        p_planned_start DATE, p_planned_end DATE
    );
    PROCEDURE cancel_booking(p_reservation_id NUMBER);
END researcher_booking;
/
CREATE OR REPLACE PACKAGE BODY researcher_booking AS
    FUNCTION session_researcher RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT researcher_id INTO v_id FROM RESEARCHER
        WHERE email = SYS_CONTEXT('USERENV', 'SESSION_USER');
        RETURN v_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20501, 'No researcher matches this database login.');
    END;

    PROCEDURE book_equipment(
        p_reservation_id NUMBER, p_project_id NUMBER, p_equipment_id NUMBER,
        p_planned_start DATE, p_planned_end DATE
    ) IS
        v_id NUMBER := session_researcher();
    BEGIN
        INSERT INTO RESERVATION (
            reservation_id, researcher_id, project_id, equipment_id,
            planned_start, planned_end, status, created_at
        ) VALUES (
            p_reservation_id, v_id, p_project_id, p_equipment_id,
            p_planned_start, p_planned_end, 'PENDING', SYSDATE
        );
    END;

    -- Policy choice: self-cancellation ends at planned_end. AWAITING_LOG
    -- is reserved for staff review. A late maintenance start can still
    -- leave time for the researcher to cancel before the slot ends.
    PROCEDURE cancel_booking(p_reservation_id NUMBER) IS
        v_id NUMBER := session_researcher();
    BEGIN
        UPDATE RESERVATION b SET status = 'CANCELLED'
        WHERE b.reservation_id = p_reservation_id AND b.researcher_id = v_id
          AND b.status = 'PENDING' AND b.planned_end > SYSDATE
          AND NOT EXISTS (SELECT 1 FROM USAGE_LOG u
                          WHERE u.reservation_id = b.reservation_id);
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20502, 'No eligible booking for this account.');
        END IF;
    END;
END researcher_booking;
/

-- Check compilation and dependencies before issuing any object grants.
SELECT name, type, line, position, text FROM USER_ERRORS
WHERE name = 'RESEARCHER_BOOKING' ORDER BY type, sequence;
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count FROM USER_OBJECTS
    WHERE status = 'VALID' AND (
        (object_type IN ('PACKAGE', 'PACKAGE BODY')
         AND object_name IN ('RESEARCHER_BOOKING','LAB_ATTENDANCE'))
        OR (object_type = 'PROCEDURE' AND object_name = 'CREATE_PROJECT_WITH_MEMBER')
        OR (object_type = 'VIEW' AND object_name IN (
            'MY_PROJECTS_V','MY_CERTIFICATES_V','MY_RESERVATIONS_V','MY_USAGE_V',
            'EQUIPMENT_BUSY_V','MAINTENANCE_BOOKINGS_V','TRAINING_ROSTER_V'))
    );
    IF v_count <> 12 THEN
        RAISE_APPLICATION_ERROR(-20503, 'Missing or invalid objects. Check USER_ERRORS and 04_triggers.sql.');
    END IF;
    SELECT COUNT(*) INTO v_count FROM USER_TRIGGERS t
    JOIN USER_OBJECTS o ON o.object_name = t.trigger_name AND o.object_type = 'TRIGGER'
    WHERE t.status = 'ENABLED' AND o.status = 'VALID'
      AND t.trigger_name IN ('TRG_PROJECT_MEMBERS','TRG_TRAINING_DATES',
          'TRG_TRAINING_ORDER','TRG_RESERVATION_RULES','TRG_RESERVATION_OVERLAP',
          'TRG_MAINTENANCE_RULES','TRG_EQUIPMENT_UNAVAILABLE',
          'TRG_USAGE_RULES','TRG_USAGE_OVERLAP');
    IF v_count <> 9 THEN
        RAISE_APPLICATION_ERROR(-20504, 'All nine project triggers must be valid and enabled.');
    END IF;
END;
/

-- 4. Researcher. Only filtered views expose personal records.
GRANT SELECT ON LAB TO c315_researcher;
GRANT SELECT ON EQUIPMENT TO c315_researcher;
GRANT SELECT ON EQUIPMENT_TYPE TO c315_researcher;
GRANT SELECT ON TRAINING TO c315_researcher;
GRANT SELECT ON TYPE_REQUIREMENT TO c315_researcher;
GRANT SELECT ON equipment_busy_v TO c315_researcher;
GRANT SELECT ON my_projects_v TO c315_researcher;
GRANT SELECT ON my_certificates_v TO c315_researcher;
GRANT SELECT ON my_reservations_v TO c315_researcher;
GRANT SELECT ON my_usage_v TO c315_researcher;
GRANT EXECUTE ON researcher_booking TO c315_researcher;

-- 5. Laboratory manager / staff. BR12, BR17, BR21.
-- Only this role records attendance. The status trigger in 04 rejects a
-- direct change to NO_SHOW. Use lab_attendance.mark_no_show instead.
GRANT SELECT ON DEPARTMENT TO c315_lab_staff;
GRANT SELECT, INSERT, UPDATE (lab_name, building, room_no, department_id, phone) ON LAB TO c315_lab_staff;
GRANT SELECT, INSERT, UPDATE (type_name, description) ON EQUIPMENT_TYPE TO c315_lab_staff;
GRANT SELECT, INSERT, UPDATE (serial_no, status, type_id, lab_id) ON EQUIPMENT TO c315_lab_staff;
GRANT SELECT ON reservation_view TO c315_lab_staff;
GRANT UPDATE (planned_start, planned_end, status) ON RESERVATION TO c315_lab_staff;
GRANT SELECT, INSERT, UPDATE (actual_start, actual_end) ON USAGE_LOG TO c315_lab_staff;
GRANT EXECUTE ON lab_attendance TO c315_lab_staff;
GRANT SELECT ON maintenance_status_view TO c315_lab_staff;
GRANT SELECT ON usage_duration_view TO c315_lab_staff;

-- 6. Training coordinator / staff. BR6-BR9.
GRANT SELECT ON training_roster_v TO c315_training_staff;
GRANT SELECT ON EQUIPMENT_TYPE TO c315_training_staff;
GRANT SELECT, INSERT, UPDATE (training_name, description, validity_months) ON TRAINING TO c315_training_staff;
GRANT SELECT, INSERT, UPDATE (complete_date) ON TRAINING_RECORD TO c315_training_staff;
GRANT SELECT, INSERT, DELETE ON TYPE_REQUIREMENT TO c315_training_staff;
GRANT SELECT ON certificate_expiry_view TO c315_training_staff;

-- 7. Maintenance technician / staff. BR14-BR16.
GRANT SELECT ON LAB TO c315_maintenance_staff;
GRANT SELECT ON EQUIPMENT TO c315_maintenance_staff;
GRANT SELECT ON EQUIPMENT_TYPE TO c315_maintenance_staff;
GRANT SELECT ON maintenance_bookings_v TO c315_maintenance_staff;
GRANT SELECT ON maintenance_status_view TO c315_maintenance_staff;
GRANT SELECT, INSERT, UPDATE (actual_start, actual_end, status, description) ON MAINTENANCE TO c315_maintenance_staff;

-- 8. Project DBA. Project-level support and BR4 provisioning only.
-- University DBA / owner handles DDL, role assignments and backup/recovery.
-- No Oracle built-in DBA, ANY privileges, or unrestricted table writes.
GRANT SELECT ON DEPARTMENT TO c315_project_dba;
GRANT SELECT ON LAB TO c315_project_dba;
GRANT SELECT ON EQUIPMENT_TYPE TO c315_project_dba;
GRANT SELECT ON EQUIPMENT TO c315_project_dba;
GRANT SELECT ON RESEARCHER TO c315_project_dba;
GRANT SELECT ON PROJECT TO c315_project_dba;
GRANT SELECT, INSERT, DELETE ON PROJECT_RECORD TO c315_project_dba;
GRANT EXECUTE ON create_project_with_member TO c315_project_dba;
GRANT SELECT ON TRAINING TO c315_project_dba;
GRANT SELECT ON TRAINING_RECORD TO c315_project_dba;
GRANT SELECT ON TYPE_REQUIREMENT TO c315_project_dba;
GRANT SELECT ON RESERVATION TO c315_project_dba;
GRANT SELECT ON USAGE_LOG TO c315_project_dba;
GRANT SELECT ON MAINTENANCE TO c315_project_dba;
GRANT SELECT ON certificate_expiry_view TO c315_project_dba;
GRANT SELECT ON reservation_view TO c315_project_dba;
GRANT SELECT ON usage_duration_view TO c315_project_dba;
GRANT SELECT ON maintenance_status_view TO c315_project_dba;

-- 9. Review object and column grants as owner. Assign roles separately.
-- Example only, for an existing quoted account matching a seed email:
-- GRANT c315_researcher TO "ada@example.org";
SELECT grantee, table_name, privilege FROM USER_TAB_PRIVS_MADE
WHERE grantee IN ('C315_PROJECT_DBA','C315_RESEARCHER','C315_LAB_STAFF',
                  'C315_TRAINING_STAFF','C315_MAINTENANCE_STAFF')
ORDER BY grantee, table_name, privilege;
SELECT grantee, table_name, column_name, privilege FROM USER_COL_PRIVS_MADE
WHERE grantee IN ('C315_PROJECT_DBA','C315_RESEARCHER','C315_LAB_STAFF',
                  'C315_TRAINING_STAFF','C315_MAINTENANCE_STAFF')
ORDER BY grantee, table_name, column_name;
WHENEVER SQLERROR CONTINUE NONE
SET DEFINE ON
