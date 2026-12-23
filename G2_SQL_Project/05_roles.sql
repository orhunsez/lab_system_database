-- CENG315 G2 - 05_roles.sql
-- Run as the schema owner after 04_data.sql
-- Safe to run again


-- 1) Database admin
-- Reads all tables and views
-- Alters all tables
-- Adds and updates departments and researchers
-- Deletes researchers
-- Gives and takes back the other four roles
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

GRANT INSERT, UPDATE ON department TO db_admin;
GRANT INSERT, UPDATE ON researcher TO db_admin;


-- 2) Researcher
-- Sees labs equipment and trainings
-- Sees equipment availability
-- Sees reservations certificates and usage times
-- Makes reservations
-- Cancels own reservations
CREATE ROLE researcher;

GRANT SELECT ON lab                     TO researcher;
GRANT SELECT ON equipment_type          TO researcher;
GRANT SELECT ON equipment               TO researcher;
GRANT SELECT ON training                TO researcher;
GRANT SELECT ON type_requirement        TO researcher;

GRANT SELECT ON reservation_view        TO researcher;
GRANT SELECT ON certificate_expiry_view TO researcher;
GRANT SELECT ON usage_duration_view     TO researcher;
GRANT SELECT ON maintenance_status_view TO researcher;

-- SELECT is needed to run UPDATE with WHERE
-- T11 limits researchers to their own bookings
GRANT SELECT ON reservation             TO researcher;
GRANT INSERT ON reservation             TO researcher;
GRANT UPDATE (status) ON reservation    TO researcher;


-- 3) Lab staff
-- Adds and updates labs equipment types and equipment
-- Opens and closes usage logs
-- Changes reservation status
-- Adds and updates projects
-- Adds and removes project members
-- Deletes labs equipment types equipment and researchers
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

GRANT INSERT, UPDATE ON project        TO lab_staff;
GRANT INSERT, DELETE ON project_record TO lab_staff;

GRANT DELETE ON equipment      TO lab_staff;
GRANT DELETE ON lab            TO lab_staff;
GRANT DELETE ON equipment_type TO lab_staff;
GRANT DELETE ON researcher     TO lab_staff;


-- 4) Training staff
-- Adds and updates trainings and training records
-- Manages training requirements
-- Sees researchers equipment types and certificates
CREATE ROLE training_staff;

GRANT SELECT, INSERT, UPDATE         ON training         TO training_staff;
GRANT SELECT, INSERT, UPDATE         ON training_record  TO training_staff;
GRANT SELECT, INSERT, UPDATE, DELETE ON type_requirement TO training_staff;

GRANT SELECT ON researcher     TO training_staff;
GRANT SELECT ON equipment_type TO training_staff;

GRANT SELECT ON certificate_expiry_view TO training_staff;


-- 5) Maintenance staff
-- Adds and updates maintenance records
-- Sees labs and equipment
-- Sees reservations and maintenance status
CREATE ROLE maintenance_staff;

GRANT SELECT, INSERT, UPDATE ON maintenance TO maintenance_staff;

GRANT SELECT ON lab            TO maintenance_staff;
GRANT SELECT ON equipment_type TO maintenance_staff;
GRANT SELECT ON equipment      TO maintenance_staff;

GRANT SELECT ON reservation_view        TO maintenance_staff;
GRANT SELECT ON maintenance_status_view TO maintenance_staff;


-- 6) Role assignment (BR22)
-- db_admin can grant and revoke the four roles
-- db_admin also gets their privileges
GRANT researcher, lab_staff, training_staff, maintenance_staff TO db_admin WITH ADMIN OPTION;