-- CENG315 G2 - 00_reset.sql
-- Drops everything
-- "does not exist" errors are normal on the first run

DROP ROLE db_admin;
DROP ROLE researcher;
DROP ROLE lab_staff;
DROP ROLE training_staff;
DROP ROLE maintenance_staff;

DROP VIEW reservation_view;
DROP VIEW certificate_expiry_view;
DROP VIEW maintenance_status_view;
DROP VIEW usage_duration_view;

DROP TABLE project_record PURGE;
DROP TABLE training_record PURGE;
DROP TABLE type_requirement PURGE;
DROP TABLE maintenance PURGE;
DROP TABLE usage_log PURGE;
DROP TABLE reservation PURGE;
DROP TABLE training PURGE;
DROP TABLE project PURGE;
DROP TABLE researcher PURGE;
DROP TABLE equipment PURGE;
DROP TABLE equipment_type PURGE;
DROP TABLE lab PURGE;
DROP TABLE department PURGE;
