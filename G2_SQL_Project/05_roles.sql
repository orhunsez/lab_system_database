-- =====================================================================
-- CENG315 G2 - 05_roles.sql
-- Run as the schema owner, after 01_tables, 02_views, 03_triggers, 04_data.
-- Safe to run again: step 0 removes the old roles first.
-- =====================================================================

-- 0) Clean up (ignores objects that do not exist)
BEGIN
    FOR r IN (SELECT column_value AS role_name
                FROM TABLE(sys.odcivarchar2list(
                     'DB_ADMIN', 'RESEARCHER', 'LAB_STAFF', 'TRAINING_STAFF', 'MAINTENANCE_STAFF',
                     'DB_ADMIN_ROLE', 'RESEARCHER_ROLE', 'LAB_STAFF_ROLE',
                     'TRAINING_STAFF_ROLE', 'MAINTENANCE_STAFF_ROLE'))) LOOP
        BEGIN
            EXECUTE IMMEDIATE 'DROP ROLE ' || r.role_name;
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE NOT IN (-1919, -1924) THEN RAISE; END IF;
        END;
    END LOOP;
END;
/

-- 1) DATABASE ADMIN ROLE
CREATE ROLE db_admin;

GRANT SELECT ON department       TO db_admin;
GRANT SELECT ON lab              TO db_admin;
GRANT SELECT ON equipment_type   TO db_admin;
GRANT SELECT ON equipment        TO db_admin;
GRANT SELECT ON researcher       TO db_admin;
GRANT SELECT ON project          TO db_admin;
GRANT SELECT ON project_record   TO db_admin;
GRANT SELECT ON training         TO db_admin;
GRANT SELECT ON training_record  TO db_admin;
GRANT SELECT ON type_requirement TO db_admin;
GRANT SELECT ON reservation      TO db_admin;
GRANT SELECT ON usage_log        TO db_admin;
GRANT SELECT ON maintenance      TO db_admin;

GRANT SELECT ON reservation_view        TO db_admin;
GRANT SELECT ON certificate_expiry_view TO db_admin;
GRANT SELECT ON maintenance_status_view TO db_admin;
GRANT SELECT ON usage_duration_view     TO db_admin;

GRANT ALTER ON department       TO db_admin;
GRANT ALTER ON lab              TO db_admin;
GRANT ALTER ON equipment_type   TO db_admin;
GRANT ALTER ON equipment        TO db_admin;
GRANT ALTER ON researcher       TO db_admin;
GRANT ALTER ON project          TO db_admin;
GRANT ALTER ON project_record   TO db_admin;
GRANT ALTER ON training         TO db_admin;
GRANT ALTER ON training_record  TO db_admin;
GRANT ALTER ON type_requirement TO db_admin;
GRANT ALTER ON reservation      TO db_admin;
GRANT ALTER ON usage_log        TO db_admin;
GRANT ALTER ON maintenance      TO db_admin;

GRANT DELETE ON researcher TO db_admin;

-- The DBA adds departments and researchers (Section 1.1)
GRANT INSERT, UPDATE ON department TO db_admin;
GRANT INSERT, UPDATE ON researcher TO db_admin;

-- 2) RESEARCHER ROLE
CREATE ROLE researcher;

GRANT SELECT ON lab                     TO researcher;
GRANT SELECT ON equipment_type          TO researcher;
GRANT SELECT ON equipment               TO researcher;
GRANT SELECT ON training                TO researcher;
GRANT SELECT ON type_requirement        TO researcher;

GRANT SELECT ON reservation_view        TO researcher;
GRANT SELECT ON certificate_expiry_view TO researcher;
GRANT SELECT ON usage_duration_view     TO researcher;

-- Equipment availability (Section 2) also depends on blocking maintenance
GRANT SELECT ON maintenance_status_view TO researcher;

-- UPDATE ... WHERE reservation_id = n also needs SELECT on the table, because
-- Oracle checks it by default (SQL92_SECURITY = TRUE). Without this grant a
-- researcher could not cancel a booking. Trigger T11 limits researchers to
-- their own bookings and to the status CANCELLED.
GRANT SELECT ON reservation             TO researcher;
GRANT INSERT ON reservation             TO researcher;
GRANT UPDATE (status) ON reservation    TO researcher;

-- 3) LAB STAFF ROLE
CREATE ROLE lab_staff;

GRANT SELECT, INSERT, UPDATE ON lab            TO lab_staff;
GRANT SELECT, INSERT, UPDATE ON equipment_type TO lab_staff;
GRANT SELECT, INSERT, UPDATE ON equipment      TO lab_staff;
GRANT SELECT, INSERT, UPDATE ON usage_log      TO lab_staff;

GRANT SELECT ON department       TO lab_staff;
GRANT SELECT ON researcher       TO lab_staff;
GRANT SELECT ON project          TO lab_staff;
GRANT SELECT ON project_record   TO lab_staff;
GRANT SELECT ON training         TO lab_staff;
GRANT SELECT ON type_requirement TO lab_staff;
GRANT SELECT ON training_record  TO lab_staff;
GRANT SELECT ON reservation      TO lab_staff;
GRANT SELECT ON maintenance      TO lab_staff;

GRANT SELECT ON reservation_view        TO lab_staff;
GRANT SELECT ON maintenance_status_view TO lab_staff;
GRANT SELECT ON usage_duration_view     TO lab_staff;

GRANT UPDATE (status) ON reservation    TO lab_staff;

-- Lab staff manage projects and their members (Section 1.1). A new project
-- and its first member are inserted in one transaction (BR4). Trigger T12
-- keeps the last member of a project.
GRANT INSERT, UPDATE ON project        TO lab_staff;
GRANT INSERT, DELETE ON project_record TO lab_staff;

GRANT DELETE ON equipment      TO lab_staff;
GRANT DELETE ON lab            TO lab_staff;
GRANT DELETE ON equipment_type TO lab_staff;
GRANT DELETE ON researcher     TO lab_staff;

-- 4) TRAINING STAFF ROLE
CREATE ROLE training_staff;

GRANT SELECT, INSERT, UPDATE         ON training         TO training_staff;
GRANT SELECT, INSERT, UPDATE         ON training_record  TO training_staff;
GRANT SELECT, INSERT, UPDATE, DELETE ON type_requirement TO training_staff;

GRANT SELECT ON researcher     TO training_staff;
GRANT SELECT ON equipment_type TO training_staff;

GRANT SELECT ON certificate_expiry_view TO training_staff;

-- 5) MAINTENANCE STAFF ROLE
CREATE ROLE maintenance_staff;

GRANT SELECT, INSERT, UPDATE ON maintenance TO maintenance_staff;

GRANT SELECT ON lab            TO maintenance_staff;
GRANT SELECT ON equipment_type TO maintenance_staff;
GRANT SELECT ON equipment      TO maintenance_staff;

GRANT SELECT ON reservation_view        TO maintenance_staff;
GRANT SELECT ON maintenance_status_view TO maintenance_staff;

-- 6) ROLE ASSIGNMENT BY THE DBA (Section 2, BR22)
-- WITH ADMIN OPTION lets db_admin grant these roles to users and revoke them.
-- Side effect: db_admin also holds the privileges of the four roles. The
-- alternative, GRANT ANY ROLE, is much broader: it covers every role in the database.
GRANT researcher, lab_staff, training_staff, maintenance_staff TO db_admin WITH ADMIN OPTION;
