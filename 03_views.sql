CREATE OR REPLACE VIEW certificate_expiry_view AS
SELECT tr.researcher_id,
       tr.training_id,
       t.training_name,
       tr.version,
       tr.complete_date,
       t.validity_months,
       CASE
           WHEN t.validity_months IS NULL THEN NULL
           ELSE ADD_MONTHS(tr.complete_date, t.validity_months)
       END AS expire_date,
       CASE
           WHEN tr.version = MAX(tr.version) OVER (
               PARTITION BY tr.researcher_id, tr.training_id
           ) THEN 'Y'
           ELSE 'N'
       END AS is_latest
FROM TRAINING_RECORD tr
JOIN TRAINING t ON t.training_id = tr.training_id;


CREATE OR REPLACE VIEW reservation_view AS
SELECT r.reservation_id,
       r.researcher_id,
       r.project_id,
       r.equipment_id,
       r.planned_start,
       r.planned_end,
       r.created_at,
       r.status AS stored_status,
       u.log_id,
       u.actual_start,
       u.actual_end,
       CASE
           WHEN r.status = 'CANCELLED' THEN 'CANCELLED'
           WHEN u.actual_end IS NOT NULL THEN 'COMPLETED'
           WHEN u.log_id IS NOT NULL THEN 'IN_USE'
           WHEN r.status = 'PENDING' AND SYSDATE >= r.planned_end
               THEN 'AWAITING_LOG'
           ELSE r.status
       END AS display_status
FROM RESERVATION r
LEFT JOIN USAGE_LOG u ON u.reservation_id = r.reservation_id;

CREATE OR REPLACE VIEW maintenance_status_view AS
SELECT m.maintenance_id,
       m.equipment_id,
       m.maintenance_type,
       m.planned_start,
       m.planned_end,
       m.actual_start,
       m.actual_end,
       m.status,
       CASE
           WHEN m.status IN ('SCHEDULED', 'IN_PROGRESS')
                AND SYSDATE >= m.planned_end THEN 'Y'
           ELSE 'N'
       END AS is_overdue,
       CASE
           WHEN m.status = 'IN_PROGRESS' THEN 'Y'
           WHEN m.status = 'SCHEDULED'
                AND SYSDATE >= m.planned_start
                AND SYSDATE < m.planned_end THEN 'Y'
           ELSE 'N'
       END AS blocks_now,
       CASE
           WHEN m.status = 'COMPLETED' AND m.actual_end > m.planned_end
               THEN 'Y'
           ELSE 'N'
       END AS finished_late
FROM MAINTENANCE m;

CREATE OR REPLACE VIEW usage_duration_view AS
SELECT u.log_id,
       u.reservation_id,
       r.researcher_id,
       r.project_id,
       r.equipment_id,
       u.actual_start,
       u.actual_end,
       (u.actual_end - u.actual_start) * 1440 AS duration_minutes
FROM USAGE_LOG u
JOIN RESERVATION r ON r.reservation_id = u.reservation_id;
