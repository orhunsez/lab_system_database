-- CENG315 G2 - 06_queries.sql

-- Q1 Usage time of each lab
SELECT l.lab_name, SUM(u.usage_minutes) AS total_minutes
  FROM lab l
  JOIN equipment e ON e.lab_id = l.lab_id
  JOIN usage_duration_view u ON u.equipment_id = e.equipment_id
 GROUP BY l.lab_name
 ORDER BY total_minutes DESC;

-- Q2 Usage time of each researcher
SELECT r.researcher_id, r.first_name, r.last_name, SUM(u.usage_minutes) AS total_minutes
  FROM researcher r
  JOIN usage_duration_view u ON u.researcher_id = r.researcher_id
 WHERE u.actual_end IS NOT NULL
 GROUP BY r.researcher_id, r.first_name, r.last_name
 ORDER BY total_minutes DESC;

-- Q3 Reservation count of each researcher
SELECT r.researcher_id, r.first_name, r.last_name, COUNT(*) AS reservation_count
  FROM researcher r
  JOIN reservation s ON s.researcher_id = r.researcher_id
 GROUP BY r.researcher_id, r.first_name, r.last_name
 ORDER BY reservation_count DESC;

-- Q4 How often each equipment is used
SELECT e.equipment_id, e.serial_no, COUNT(*) AS usage_count
  FROM equipment e
  JOIN usage_duration_view u ON u.equipment_id = e.equipment_id
 GROUP BY e.equipment_id, e.serial_no
 ORDER BY usage_count DESC;

-- Q5 Reservations with researcher equipment and lab
SELECT r.first_name, r.last_name, e.serial_no, l.lab_name, s.planned_start
  FROM reservation s
  JOIN researcher r ON r.researcher_id = s.researcher_id
  JOIN equipment e ON e.equipment_id = s.equipment_id
  JOIN lab l ON l.lab_id = e.lab_id
 ORDER BY s.planned_start;

-- Q6 Reservation count by lab and equipment type
SELECT l.lab_name, t.type_name, COUNT(*) AS reservation_count
  FROM reservation s
  JOIN equipment e ON e.equipment_id = s.equipment_id
  JOIN equipment_type t ON t.type_id = e.type_id
  JOIN lab l ON l.lab_id = e.lab_id
 GROUP BY l.lab_name, t.type_name
 ORDER BY reservation_count DESC;

-- Q7 Maintenance that blocks equipment now
SELECT maintenance_id, serial_no, recorded_status, blocks_unit, is_overdue
  FROM maintenance_status_view
 WHERE blocks_unit = 'Y';

-- Q8 Open sessions and bookings waiting for a log
SELECT reservation_id, researcher_name, serial_no, status
  FROM reservation_view
 WHERE status IN ('IN_USE', 'AWAITING_LOG')
 ORDER BY reservation_id;