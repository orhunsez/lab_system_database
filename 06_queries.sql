-- CENG 315 | Group 2 | Oracle SQL | Section 1 reports
-- Run as the project owner or C315_PROJECT_DBA in the owner schema.
-- SELECT only. Run individual statements or the entire file.
-- Scope: all records at query time. A booking includes every status.
-- A session starts when staff open a log. Only closed logs contribute
-- minutes. NULL averages mean no completed sessions. Times are in minutes.
-- Each reservation has at most one log (BR17), so joins below preserve counts.

-- Q1. Which laboratories have the most bookings and actual sessions?
-- COUNT(DISTINCT ...) avoids counting one unit again for each booking.
SELECT l.lab_id, l.lab_name,
       COUNT(DISTINCT e.equipment_id) AS equipment_count,
       COUNT(v.reservation_id) AS bookings,
       COUNT(v.log_id) AS sessions_started,
       COUNT(u.actual_end) AS sessions_completed,
       ROUND(NVL(SUM(u.duration_minutes), 0), 2) AS completed_minutes
FROM LAB l
LEFT JOIN EQUIPMENT e ON e.lab_id = l.lab_id
LEFT JOIN reservation_view v ON v.equipment_id = e.equipment_id
LEFT JOIN usage_duration_view u ON u.log_id = v.log_id
GROUP BY l.lab_id, l.lab_name
ORDER BY bookings DESC, sessions_started DESC, l.lab_id;

-- Q2. How often was each physical unit used? Keep unused units.
SELECT e.equipment_id, e.serial_no, t.type_name, l.lab_name,
       COUNT(v.reservation_id) AS bookings,
       COUNT(v.log_id) AS sessions_started,
       COUNT(DISTINCT u.researcher_id) AS distinct_users,
       ROUND(NVL(SUM(u.duration_minutes), 0), 2) AS completed_minutes,
       ROUND(AVG(u.duration_minutes), 2) AS avg_session_minutes
FROM EQUIPMENT e
JOIN EQUIPMENT_TYPE t ON t.type_id = e.type_id
JOIN LAB l ON l.lab_id = e.lab_id
LEFT JOIN reservation_view v ON v.equipment_id = e.equipment_id
LEFT JOIN usage_duration_view u ON u.log_id = v.log_id
GROUP BY e.equipment_id, e.serial_no, t.type_name, l.lab_name
ORDER BY sessions_started DESC, completed_minutes DESC, e.equipment_id;

-- Q3. Which researchers booked, used, cancelled or missed equipment?
-- BR12: a late log can supersede the stored NO_SHOW.
SELECT r.researcher_id, r.first_name, r.last_name,
       COUNT(v.reservation_id) AS bookings,
       COUNT(v.log_id) AS sessions_started,
       COUNT(CASE WHEN v.display_status = 'CANCELLED' THEN 1 END) AS cancellations,
       COUNT(CASE WHEN v.display_status = 'NO_SHOW' THEN 1 END) AS no_shows,
       COUNT(CASE WHEN v.display_status = 'AWAITING_LOG' THEN 1 END) AS awaiting_log,
       ROUND(NVL(SUM(u.duration_minutes), 0), 2) AS completed_minutes
FROM RESEARCHER r
LEFT JOIN reservation_view v ON v.researcher_id = r.researcher_id
LEFT JOIN usage_duration_view u ON u.log_id = v.log_id
GROUP BY r.researcher_id, r.first_name, r.last_name
ORDER BY bookings DESC, r.researcher_id;

-- Q4. Compare like-for-like durations for completed bookings (BR19).
-- Positive difference = longer than planned. A ratio above 100 is possible.
WITH closed_sessions AS (
    SELECT v.reservation_id, v.equipment_id, v.researcher_id,
           (v.planned_end - v.planned_start) * 1440 AS planned_minutes,
           u.duration_minutes AS actual_minutes
    FROM reservation_view v
    JOIN usage_duration_view u ON u.log_id = v.log_id
    WHERE v.display_status = 'COMPLETED'
)
SELECT reservation_id, equipment_id, researcher_id,
       ROUND(planned_minutes, 2) AS planned_minutes,
       ROUND(actual_minutes, 2) AS actual_minutes,
       ROUND(actual_minutes - planned_minutes, 2) AS difference_minutes,
       ROUND(100.0 * actual_minutes / NULLIF(planned_minutes, 0), 2) AS actual_to_planned_pct
FROM closed_sessions
ORDER BY reservation_id;

-- Q5. Distribution of current reservation outcomes, including staff review.
SELECT display_status, COUNT(*) AS bookings,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS share_pct
FROM reservation_view
GROUP BY display_status
ORDER BY bookings DESC, display_status;

-- Q6. Which projects used equipment, and across how many laboratories?
-- Count a laboratory only when a session actually started there.
SELECT p.project_id, p.project_title,
       COUNT(v.reservation_id) AS bookings,
       COUNT(v.log_id) AS sessions_started,
       COUNT(DISTINCT CASE WHEN v.log_id IS NOT NULL THEN e.lab_id END) AS labs_used,
       ROUND(NVL(SUM(u.duration_minutes), 0), 2) AS completed_minutes
FROM PROJECT p
LEFT JOIN reservation_view v ON v.project_id = p.project_id
LEFT JOIN EQUIPMENT e ON e.equipment_id = v.equipment_id
LEFT JOIN usage_duration_view u ON u.log_id = v.log_id
GROUP BY p.project_id, p.project_title
ORDER BY completed_minutes DESC, p.project_id;

-- Q7. Which researchers booked the same unit more than once?
-- Exclude cancellations and include future non-cancelled bookings.
SELECT r.researcher_id, r.first_name, r.last_name, e.equipment_id, e.serial_no,
       COUNT(*) AS non_cancelled_bookings, COUNT(v.log_id) AS sessions_started
FROM reservation_view v
JOIN RESEARCHER r ON r.researcher_id = v.researcher_id
JOIN EQUIPMENT e ON e.equipment_id = v.equipment_id
WHERE v.display_status <> 'CANCELLED'
GROUP BY r.researcher_id, r.first_name, r.last_name, e.equipment_id, e.serial_no
HAVING COUNT(*) >= 2
ORDER BY non_cancelled_bookings DESC, r.researcher_id, e.equipment_id;

-- Q8. Which equipment units have never had a recorded session?
-- Include their physical condition to distinguish unavailable equipment.
SELECT e.equipment_id, e.serial_no, t.type_name, l.lab_name, e.status
FROM EQUIPMENT e
JOIN EQUIPMENT_TYPE t ON t.type_id = e.type_id
JOIN LAB l ON l.lab_id = e.lab_id
WHERE NOT EXISTS (
    SELECT 1 FROM usage_duration_view u
    WHERE u.equipment_id = e.equipment_id
)
ORDER BY l.lab_name, e.equipment_id;
