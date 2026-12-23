-- 02_views.sql : the four views of the system
-- Views store no data; they calculate their results when queried.

-- reservation_view: lists each booking with its current status.
-- IN_USE, COMPLETED and AWAITING_LOG are calculated from the usage log they are not stored
-- and the current time; they are not stored in the reservation table (BR12).

CREATE OR REPLACE VIEW reservation_view AS
SELECT r.reservation_id,
       r.researcher_id,
       rs.first_name || ' ' || rs.last_name AS researcher_name,
       r.project_id,
       r.equipment_id,
       e.serial_no,
       e.lab_id,
       r.planned_start,
       r.planned_end,
       u.actual_start,
       u.actual_end,
       r.status AS stored_status,
       CASE WHEN r.status = 'CANCELLED' THEN 'CANCELLED'
            WHEN u.log_id IS NOT NULL AND u.actual_end IS NOT NULL THEN 'COMPLETED'
            WHEN u.log_id IS NOT NULL THEN 'IN_USE'
            WHEN r.status = 'NO_SHOW' THEN 'NO_SHOW'
            WHEN r.planned_end > SYSDATE THEN 'PENDING'
            ELSE 'AWAITING_LOG'
       END AS status
  FROM reservation r
  JOIN researcher rs ON rs.researcher_id = r.researcher_id
  JOIN equipment  e  ON e.equipment_id   = r.equipment_id
  LEFT JOIN usage_log u ON u.reservation_id = r.reservation_id;


-- certificate_expiry_view: shows when each training certificate expires,
-- whether it is VALID, EXPIRED or PERMANENT, and whether it is the latest
-- version for that researcher and training (BR8, BR9).

CREATE OR REPLACE VIEW certificate_expiry_view AS
SELECT r.researcher_id,
       r.first_name || ' ' || r.last_name AS researcher_name,
       t.training_id,
       t.training_name,
       tr.version,
       tr.complete_date,
       t.validity_months,
       CASE WHEN t.validity_months IS NULL THEN NULL
            ELSE ADD_MONTHS(tr.complete_date, t.validity_months)
       END AS expire_date,
       CASE WHEN tr.version = (SELECT MAX(x.version)
                                 FROM training_record x
                                WHERE x.researcher_id = tr.researcher_id
                                  AND x.training_id   = tr.training_id)
            THEN 'Y' ELSE 'N'
       END AS is_latest,
       -- Same limit as trigger T5 (BR9): valid up to expire_date, not after it
       CASE WHEN t.validity_months IS NULL THEN 'PERMANENT'
            WHEN ADD_MONTHS(tr.complete_date, t.validity_months) >= SYSDATE THEN 'VALID'
            ELSE 'EXPIRED'
       END AS certificate_status
  FROM training_record tr
  JOIN training   t ON t.training_id   = tr.training_id
  JOIN researcher r ON r.researcher_id = tr.researcher_id;


-- maintenance_status_view: shows whether a maintenance record currently
-- blocks its equipment and whether it is overdue (BR15, BR16).

CREATE OR REPLACE VIEW maintenance_status_view AS
SELECT m.maintenance_id,
       m.equipment_id,
       e.serial_no,
       m.maintenance_type,
       m.planned_start,
       m.planned_end,
       m.actual_start,
       m.actual_end,
       m.status AS recorded_status,
       CASE WHEN m.status = 'IN_PROGRESS' THEN 'Y'
            WHEN m.status = 'SCHEDULED'
                 AND SYSDATE >= m.planned_start
                 AND SYSDATE <  m.planned_end THEN 'Y'
            ELSE 'N'
       END AS blocks_unit,
       CASE WHEN m.status = 'SCHEDULED' AND m.planned_end < SYSDATE THEN 'Y'
            -- actual_end holds the expected end while work is in progress (BR15),
            -- and without an estimate the planned end is used
            WHEN m.status = 'IN_PROGRESS'
                 AND NVL(m.actual_end, m.planned_end) < SYSDATE THEN 'Y'
            ELSE 'N'
       END AS is_overdue
  FROM maintenance m
  JOIN equipment e ON e.equipment_id = m.equipment_id;


-- usage_duration_view: calculates the actual usage time in minutes for
-- each usage log. NULL while the equipment is still in use (BR19).
CREATE OR REPLACE VIEW usage_duration_view AS
SELECT u.log_id,
       u.reservation_id,
       r.researcher_id,
       r.project_id,
       r.equipment_id,
       u.actual_start,
       u.actual_end,
       ROUND((u.actual_end - u.actual_start) * 1440) AS usage_minutes
  FROM usage_log u
  JOIN reservation r ON r.reservation_id = u.reservation_id;