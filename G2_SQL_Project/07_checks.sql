-- 1) Invalid objects (expected: no rows)
SELECT object_type, object_name, status FROM user_objects WHERE status <> 'VALID';

-- 2) Compile errors (expected: no rows)
SELECT name, type, line, text FROM user_errors;

-- 3) Triggers (expected: 14 rows, all ENABLED)
SELECT trigger_name, status FROM user_triggers ORDER BY trigger_name;

-- 4) Object privileges per role
--    expected: db_admin 35, lab_staff 32, maintenance_staff 8, researcher 11, training_staff 13
SELECT grantee, COUNT(*) AS n_privileges
  FROM user_tab_privs_made
 GROUP BY grantee
 ORDER BY grantee;

-- 5) Writing to RESERVATION
--    expected: db_admin ALTER, researcher INSERT only
SELECT grantee, privilege
  FROM user_tab_privs_made
 WHERE table_name = 'RESERVATION' AND privilege <> 'SELECT'
 ORDER BY grantee;

-- 6) Column privileges
--    expected: lab_staff and researcher, UPDATE on RESERVATION.STATUS
SELECT grantee, table_name, column_name, privilege FROM user_col_privs_made ORDER BY grantee;

-- 7) No procedures or sequences left (expected: no rows)
SELECT object_type, object_name FROM user_objects WHERE object_type IN ('PROCEDURE', 'SEQUENCE');

-- 8) Row counts (expected: 3, 4, 4, 8, 8, 4, 3, 4, 14, 12, 27, 14, 5)
SELECT 'department' AS tbl, COUNT(*) AS cnt FROM department      UNION ALL
SELECT 'lab',              COUNT(*)        FROM lab              UNION ALL
SELECT 'equipment_type',   COUNT(*)        FROM equipment_type   UNION ALL
SELECT 'equipment',        COUNT(*)        FROM equipment        UNION ALL
SELECT 'researcher',       COUNT(*)        FROM researcher       UNION ALL
SELECT 'project',          COUNT(*)        FROM project          UNION ALL
SELECT 'training',         COUNT(*)        FROM training         UNION ALL
SELECT 'type_requirement', COUNT(*)        FROM type_requirement UNION ALL
SELECT 'training_record',  COUNT(*)        FROM training_record  UNION ALL
SELECT 'project_record',   COUNT(*)        FROM project_record   UNION ALL
SELECT 'reservation',      COUNT(*)        FROM reservation      UNION ALL
SELECT 'usage_log',        COUNT(*)        FROM usage_log        UNION ALL
SELECT 'maintenance',      COUNT(*)        FROM maintenance;

-- 9) Derived reservation statuses
--    expected: COMPLETED 12, PENDING 7, IN_USE 2, AWAITING_LOG 2, NO_SHOW 2, CANCELLED 2
SELECT status, COUNT(*) AS n FROM reservation_view GROUP BY status ORDER BY n DESC;

-- 10) Projects without a member (expected: no rows, BR4)
SELECT p.project_id, p.project_title
  FROM project p
 WHERE NOT EXISTS (SELECT 1 FROM project_record pr WHERE pr.project_id = p.project_id);

-- 11) Roles that db_admin can assign (expected: 4 rows, all with admin_option YES)
SELECT granted_role, admin_option
  FROM role_role_privs
 WHERE role = 'DB_ADMIN'
 ORDER BY granted_role;
