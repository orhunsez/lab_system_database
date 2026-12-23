ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY-MM-DD HH24:MI';

-- Q1. Laboratory usage frequency
SELECT l.lab_id,
       l.lab_name,
       COUNT(u.log_id)                AS usage_sessions,
       NVL(SUM(u.usage_minutes), 0)   AS total_minutes
  FROM lab l
  LEFT JOIN equipment           e ON e.lab_id       = l.lab_id
  LEFT JOIN usage_duration_view u ON u.equipment_id = e.equipment_id
 GROUP BY l.lab_id, l.lab_name
 ORDER BY usage_sessions DESC, l.lab_name;

-- Q2. Researcher usage frequency
SELECT r.researcher_id,
       r.first_name || ' ' || r.last_name AS researcher_name,
       COUNT(u.log_id)                    AS usage_sessions,
       NVL(SUM(u.usage_minutes), 0)       AS total_minutes
  FROM researcher r
  LEFT JOIN usage_duration_view u ON u.researcher_id = r.researcher_id
 GROUP BY r.researcher_id, r.first_name, r.last_name
 ORDER BY usage_sessions DESC, researcher_name;

-- Q3. Laboratory reservation count
SELECT l.lab_id,
       l.lab_name,
       COUNT(v.reservation_id) AS total_reservations
  FROM lab l
  LEFT JOIN reservation_view v ON v.lab_id = l.lab_id
 GROUP BY l.lab_id, l.lab_name
 ORDER BY total_reservations DESC, l.lab_name;

-- Q4. Researcher reservation count
SELECT r.researcher_id,
       r.first_name || ' ' || r.last_name AS researcher_name,
       COUNT(v.reservation_id)            AS total_reservations
  FROM researcher r
  LEFT JOIN reservation_view v ON v.researcher_id = r.researcher_id
 GROUP BY r.researcher_id, r.first_name, r.last_name
 ORDER BY total_reservations DESC, researcher_name;

-- Q5. Equipment usage frequency
-- LEFT JOIN keeps units that were never used, with 0 sessions.
SELECT e.equipment_id,
       e.serial_no,
       t.type_name,
       l.lab_name,
       COUNT(u.log_id)              AS usage_sessions,
       NVL(SUM(u.usage_minutes), 0) AS total_minutes
  FROM equipment e
  JOIN equipment_type           t ON t.type_id      = e.type_id
  JOIN lab                      l ON l.lab_id       = e.lab_id
  LEFT JOIN usage_duration_view u ON u.equipment_id = e.equipment_id
 GROUP BY e.equipment_id, e.serial_no, t.type_name, l.lab_name
 ORDER BY usage_sessions DESC, e.equipment_id;

-- Q6. No-show rate per researcher
-- Only bookings with a final outcome count (COMPLETED or NO_SHOW).
-- NULLIF avoids a division by zero, so the rate is NULL without such bookings.
SELECT r.researcher_id,
       r.first_name || ' ' || r.last_name                   AS researcher_name,
       COUNT(CASE WHEN v.status = 'COMPLETED' THEN 1 END)   AS completed,
       COUNT(CASE WHEN v.status = 'NO_SHOW'   THEN 1 END)   AS no_shows,
       ROUND(100 * COUNT(CASE WHEN v.status = 'NO_SHOW' THEN 1 END)
             / NULLIF(COUNT(CASE WHEN v.status IN ('COMPLETED', 'NO_SHOW') THEN 1 END), 0), 1)
                                                            AS no_show_percent
  FROM researcher r
  LEFT JOIN reservation_view v ON v.researcher_id = r.researcher_id
 GROUP BY r.researcher_id, r.first_name, r.last_name
 ORDER BY no_show_percent DESC NULLS LAST, researcher_name;

-- Q7. Equipment that is free in an interval (here: tomorrow 10:00-12:00)
-- Uses the same conditions as trigger T9: PENDING bookings and blocking
-- maintenance. It reads only objects that researchers may query.
-- Change the two dates in "wanted" to test another interval.
WITH wanted AS (
    SELECT TRUNC(SYSDATE) + 1 + 10/24 AS from_time,
           TRUNC(SYSDATE) + 1 + 12/24 AS to_time
      FROM dual
)
SELECT e.equipment_id, e.serial_no, t.type_name, l.lab_name
  FROM equipment e
  JOIN equipment_type t ON t.type_id = e.type_id
  JOIN lab            l ON l.lab_id  = e.lab_id
 CROSS JOIN wanted w
 WHERE e.status = 'OPERATIONAL'
   AND NOT EXISTS (SELECT 1
                     FROM reservation r
                    WHERE r.equipment_id  = e.equipment_id
                      AND r.status        = 'PENDING'
                      AND r.planned_start < w.to_time
                      AND r.planned_end   > w.from_time)
   AND NOT EXISTS (SELECT 1
                     FROM maintenance_status_view m
                    WHERE m.equipment_id = e.equipment_id
                      AND (   (m.recorded_status = 'SCHEDULED'
                               AND m.planned_start < w.to_time
                               AND m.planned_end   > w.from_time)
                           OR (m.recorded_status = 'IN_PROGRESS'
                               AND m.actual_start < w.to_time
                               AND (m.actual_end IS NULL
                                    OR m.actual_end <= SYSDATE
                                    OR m.actual_end > w.from_time))))
 ORDER BY e.equipment_id;

-- Q8. Latest certificates that expire within the next 60 days
SELECT researcher_id, researcher_name, training_name, version, expire_date
  FROM certificate_expiry_view
 WHERE is_latest = 'Y'
   AND expire_date BETWEEN TRUNC(SYSDATE) AND TRUNC(SYSDATE) + 60
 ORDER BY expire_date;

-- Q9. Bookings that wait for a usage log or NO_SHOW (work list of lab staff, BR12)
SELECT v.reservation_id, v.researcher_name, v.serial_no, l.lab_name, v.planned_start, v.planned_end
  FROM reservation_view v
  JOIN lab l ON l.lab_id = v.lab_id
 WHERE v.status = 'AWAITING_LOG'
 ORDER BY v.planned_end;
