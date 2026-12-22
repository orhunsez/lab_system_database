-- =====================================================================
-- CENG315 G2 - 04_data.sql
-- Sample data for the University Research Lab Equipment & Reservation System
--
-- Run order: after 01_tables.sql and 03_triggers.sql.
-- Dates are relative to SYSDATE so the scenarios stay valid on any day.
--
-- The script disables two trigger checks (T4 past-start, T5 training)
-- while historical bookings are loaded, then enables them again at the end.
-- If the script stops with an error, run the two ENABLE statements at the
-- bottom by hand.
-- =====================================================================

ALTER TRIGGER trg_reservation_period   DISABLE;
ALTER TRIGGER trg_reservation_training DISABLE;

-- ---------------------------------------------------------------------
-- DEPARTMENT
-- ---------------------------------------------------------------------
INSERT INTO department (department_id, department_name) VALUES (10, 'Computer Engineering');
INSERT INTO department (department_id, department_name) VALUES (20, 'Mechanical Engineering');
INSERT INTO department (department_id, department_name) VALUES (30, 'Physics');

-- ---------------------------------------------------------------------
-- LAB (lab 104 has no department and no phone)
-- ---------------------------------------------------------------------
INSERT INTO lab (lab_id, lab_name, building, room_no, department_id, phone)
VALUES (101, 'Robotics Lab', 'Engineering A', 'A-204', 10, 'Ext. 4101');
INSERT INTO lab (lab_id, lab_name, building, room_no, department_id, phone)
VALUES (102, 'Additive Manufacturing Lab', 'Engineering B', 'B-110', 20, 'Ext. 4102');
INSERT INTO lab (lab_id, lab_name, building, room_no, department_id, phone)
VALUES (103, 'Optics Lab', 'Science Building', 'S-301', 30, 'Ext. 4103');
INSERT INTO lab (lab_id, lab_name, building, room_no, department_id, phone)
VALUES (104, 'Shared Instruments Lab', 'Library Annex', 'L-005', NULL, NULL);

-- ---------------------------------------------------------------------
-- EQUIPMENT_TYPE
-- ---------------------------------------------------------------------
INSERT INTO equipment_type (type_id, type_name, description) VALUES (201, 'Robotic Arm', 'Arm for pick-and-place tasks.');
INSERT INTO equipment_type (type_id, type_name, description) VALUES (202, '3D Printer', 'Fused deposition modeling printer.');
INSERT INTO equipment_type (type_id, type_name, description) VALUES (203, 'Optical Microscope', 'High-magnification microscope.');
INSERT INTO equipment_type (type_id, type_name, description) VALUES (204, 'Oscilloscope', 'Four-channel digital oscilloscope.');

-- ---------------------------------------------------------------------
-- EQUIPMENT (304 is OUT_OF_SERVICE, 306 is RETIRED)
-- ---------------------------------------------------------------------
INSERT INTO equipment (equipment_id, serial_no, status, type_id, lab_id) VALUES (301, 'RA-00301', 'OPERATIONAL',    201, 101);
INSERT INTO equipment (equipment_id, serial_no, status, type_id, lab_id) VALUES (302, 'RA-00302', 'OPERATIONAL',    201, 101);
INSERT INTO equipment (equipment_id, serial_no, status, type_id, lab_id) VALUES (303, 'PR-00303', 'OPERATIONAL',    202, 102);
INSERT INTO equipment (equipment_id, serial_no, status, type_id, lab_id) VALUES (304, 'PR-00304', 'OUT_OF_SERVICE', 202, 102);
INSERT INTO equipment (equipment_id, serial_no, status, type_id, lab_id) VALUES (305, 'MI-00305', 'OPERATIONAL',    203, 103);
INSERT INTO equipment (equipment_id, serial_no, status, type_id, lab_id) VALUES (306, 'MI-00306', 'RETIRED',        203, 103);
INSERT INTO equipment (equipment_id, serial_no, status, type_id, lab_id) VALUES (307, 'OS-00307', 'OPERATIONAL',    204, 104);
INSERT INTO equipment (equipment_id, serial_no, status, type_id, lab_id) VALUES (308, 'OS-00308', 'OPERATIONAL',    204, 104);

-- ---------------------------------------------------------------------
-- RESEARCHER (408 has no department)
-- ---------------------------------------------------------------------
INSERT INTO researcher (researcher_id, first_name, last_name, email, title, department_id)
VALUES (401, 'Ada',    'Kaya',   'ada.kaya@example.org',    'PHD_STUDENT',        10);
INSERT INTO researcher (researcher_id, first_name, last_name, email, title, department_id)
VALUES (402, 'Mehmet', 'Demir',  'mehmet.demir@example.org','MSC_STUDENT',        10);
INSERT INTO researcher (researcher_id, first_name, last_name, email, title, department_id)
VALUES (403, 'Ayse',   'Yilmaz', 'ayse.yilmaz@example.org', 'LECTURER',           20);
INSERT INTO researcher (researcher_id, first_name, last_name, email, title, department_id)
VALUES (404, 'Can',    'Ozturk', 'can.ozturk@example.org',  'RESEARCH_ASSISTANT', 30);
INSERT INTO researcher (researcher_id, first_name, last_name, email, title, department_id)
VALUES (405, 'Ece',    'Arslan', 'ece.arslan@example.org',  'ASSISTANT_PROFESSOR',10);
INSERT INTO researcher (researcher_id, first_name, last_name, email, title, department_id)
VALUES (406, 'Ali',    'Celik',  'ali.celik@example.org',   'UNDERGRADUATE',      20);
INSERT INTO researcher (researcher_id, first_name, last_name, email, title, department_id)
VALUES (407, 'Zeynep', 'Aydin',  'zeynep.aydin@example.org','PROFESSOR',          30);
INSERT INTO researcher (researcher_id, first_name, last_name, email, title, department_id)
VALUES (408, 'Deniz',  'Sahin',  'deniz.sahin@example.org', 'PHD_STUDENT',        NULL);

-- ---------------------------------------------------------------------
-- PROJECT (501 and 503 have no end date, 504 is already finished)
-- ---------------------------------------------------------------------
INSERT INTO project (project_id, project_title, start_date, finish_date)
VALUES (501, 'Robotic Grasping',          DATE '2025-01-01', NULL);
INSERT INTO project (project_id, project_title, start_date, finish_date)
VALUES (502, 'Lightweight Printed Parts', DATE '2025-03-01', DATE '2027-12-31');
INSERT INTO project (project_id, project_title, start_date, finish_date)
VALUES (503, 'Microscopy Image Analysis', DATE '2025-06-01', NULL);
INSERT INTO project (project_id, project_title, start_date, finish_date)
VALUES (504, 'Legacy Sensor Study',       DATE '2024-01-01', DATE '2025-06-30');

-- ---------------------------------------------------------------------
-- TRAINING (602 never expires)
-- ---------------------------------------------------------------------
INSERT INTO training (training_id, training_name, description, validity_months)
VALUES (601, 'Robotic Arm Safety',      'Safe setup and emergency stops.',            12);
INSERT INTO training (training_id, training_name, description, validity_months)
VALUES (602, 'Laboratory Safety Basics','General rules for all laboratories.',        NULL);
INSERT INTO training (training_id, training_name, description, validity_months)
VALUES (603, '3D Printer Operation',    'Printer handling and material safety.',      24);

-- ---------------------------------------------------------------------
-- TYPE_REQUIREMENT (oscilloscopes need no training)
-- ---------------------------------------------------------------------
INSERT INTO type_requirement (type_id, training_id) VALUES (201, 601);
INSERT INTO type_requirement (type_id, training_id) VALUES (201, 602);
INSERT INTO type_requirement (type_id, training_id) VALUES (202, 603);
INSERT INTO type_requirement (type_id, training_id) VALUES (203, 602);

-- ---------------------------------------------------------------------
-- TRAINING_RECORD
--   Ada (401): course 601 taken twice; version 1 expired, version 2 valid.
--   Ece (405): course 601 expired, so she cannot book robotic arms.
--   Zeynep (407): course 603 expired.
--   Ali (406): no training at all.
-- ---------------------------------------------------------------------
INSERT INTO training_record (researcher_id, training_id, version, complete_date) VALUES (401, 601, 1, ADD_MONTHS(TRUNC(SYSDATE), -14));
INSERT INTO training_record (researcher_id, training_id, version, complete_date) VALUES (401, 601, 2, ADD_MONTHS(TRUNC(SYSDATE), -3));
INSERT INTO training_record (researcher_id, training_id, version, complete_date) VALUES (401, 602, 1, ADD_MONTHS(TRUNC(SYSDATE), -20));
INSERT INTO training_record (researcher_id, training_id, version, complete_date) VALUES (402, 601, 1, ADD_MONTHS(TRUNC(SYSDATE), -5));
INSERT INTO training_record (researcher_id, training_id, version, complete_date) VALUES (402, 602, 1, ADD_MONTHS(TRUNC(SYSDATE), -6));
INSERT INTO training_record (researcher_id, training_id, version, complete_date) VALUES (403, 602, 1, ADD_MONTHS(TRUNC(SYSDATE), -12));
INSERT INTO training_record (researcher_id, training_id, version, complete_date) VALUES (403, 603, 1, ADD_MONTHS(TRUNC(SYSDATE), -10));
INSERT INTO training_record (researcher_id, training_id, version, complete_date) VALUES (404, 602, 1, ADD_MONTHS(TRUNC(SYSDATE), -8));
INSERT INTO training_record (researcher_id, training_id, version, complete_date) VALUES (405, 601, 1, ADD_MONTHS(TRUNC(SYSDATE), -30));
INSERT INTO training_record (researcher_id, training_id, version, complete_date) VALUES (405, 602, 1, ADD_MONTHS(TRUNC(SYSDATE), -18));
INSERT INTO training_record (researcher_id, training_id, version, complete_date) VALUES (407, 602, 1, ADD_MONTHS(TRUNC(SYSDATE), -15));
INSERT INTO training_record (researcher_id, training_id, version, complete_date) VALUES (407, 603, 1, ADD_MONTHS(TRUNC(SYSDATE), -26));
INSERT INTO training_record (researcher_id, training_id, version, complete_date) VALUES (408, 601, 1, ADD_MONTHS(TRUNC(SYSDATE), -2));
INSERT INTO training_record (researcher_id, training_id, version, complete_date) VALUES (408, 602, 1, ADD_MONTHS(TRUNC(SYSDATE), -2));

-- ---------------------------------------------------------------------
-- PROJECT_RECORD (every project has at least one member)
-- ---------------------------------------------------------------------
INSERT INTO project_record (researcher_id, project_id) VALUES (401, 501);
INSERT INTO project_record (researcher_id, project_id) VALUES (401, 502);
INSERT INTO project_record (researcher_id, project_id) VALUES (402, 501);
INSERT INTO project_record (researcher_id, project_id) VALUES (403, 502);
INSERT INTO project_record (researcher_id, project_id) VALUES (403, 504);
INSERT INTO project_record (researcher_id, project_id) VALUES (404, 503);
INSERT INTO project_record (researcher_id, project_id) VALUES (405, 501);
INSERT INTO project_record (researcher_id, project_id) VALUES (405, 503);
INSERT INTO project_record (researcher_id, project_id) VALUES (406, 502);
INSERT INTO project_record (researcher_id, project_id) VALUES (407, 503);
INSERT INTO project_record (researcher_id, project_id) VALUES (407, 504);
INSERT INTO project_record (researcher_id, project_id) VALUES (408, 501);

-- ---------------------------------------------------------------------
-- RESERVATION
-- Stored status is only PENDING, CANCELLED or NO_SHOW. Every booking is
-- inserted as PENDING (T6); 715-718 change status right after. The status shown by
-- reservation_view depends on the usage log:
--   701-710, 726, 727 : COMPLETED   (log with actual_end)
--   711, 712          : IN_USE      (log without actual_end)
--   713, 714          : AWAITING_LOG (past, PENDING, no log)
--   715, 716          : NO_SHOW     (set by staff)
--   717, 718          : CANCELLED
--   719-725           : PENDING in the future
-- ---------------------------------------------------------------------

-- Completed sessions
INSERT INTO reservation VALUES (701, 401, 501, 301, TRUNC(SYSDATE)-14+9/24,  TRUNC(SYSDATE)-14+11/24, 'PENDING', TRUNC(SYSDATE)-20+10/24);
INSERT INTO reservation VALUES (702, 401, 501, 301, TRUNC(SYSDATE)-10+13/24, TRUNC(SYSDATE)-10+15/24, 'PENDING', TRUNC(SYSDATE)-15+10/24);
INSERT INTO reservation VALUES (703, 401, 501, 302, TRUNC(SYSDATE)-7+9/24,   TRUNC(SYSDATE)-7+12/24,  'PENDING', TRUNC(SYSDATE)-12+10/24);
INSERT INTO reservation VALUES (704, 402, 501, 301, TRUNC(SYSDATE)-12+14/24, TRUNC(SYSDATE)-12+16/24, 'PENDING', TRUNC(SYSDATE)-17+10/24);
INSERT INTO reservation VALUES (705, 405, 503, 305, TRUNC(SYSDATE)-9+10/24,  TRUNC(SYSDATE)-9+12/24,  'PENDING', TRUNC(SYSDATE)-14+10/24);
INSERT INTO reservation VALUES (706, 403, 502, 303, TRUNC(SYSDATE)-8+9/24,   TRUNC(SYSDATE)-8+13/24,  'PENDING', TRUNC(SYSDATE)-13+10/24);
INSERT INTO reservation VALUES (707, 403, 502, 303, TRUNC(SYSDATE)-3+9/24,   TRUNC(SYSDATE)-3+11/24,  'PENDING', TRUNC(SYSDATE)-8+10/24);
INSERT INTO reservation VALUES (708, 406, 502, 307, TRUNC(SYSDATE)-6+15/24,  TRUNC(SYSDATE)-6+17/24,  'PENDING', TRUNC(SYSDATE)-11+10/24);
INSERT INTO reservation VALUES (709, 404, 503, 305, TRUNC(SYSDATE)-5+9/24,   TRUNC(SYSDATE)-5+10/24,  'PENDING', TRUNC(SYSDATE)-10+10/24);
INSERT INTO reservation VALUES (710, 407, 503, 305, TRUNC(SYSDATE)-4+13/24,  TRUNC(SYSDATE)-4+15/24,  'PENDING', TRUNC(SYSDATE)-9+10/24);
INSERT INTO reservation VALUES (726, 403, 504, 307, DATE '2025-02-10'+9/24,  DATE '2025-02-10'+11/24, 'PENDING', DATE '2025-02-03'+10/24);
INSERT INTO reservation VALUES (727, 407, 504, 307, DATE '2025-03-05'+13/24, DATE '2025-03-05'+15/24, 'PENDING', DATE '2025-02-26'+10/24);

-- In use right now (711) and equipment not returned yet (712)
INSERT INTO reservation VALUES (711, 408, 501, 302, SYSDATE-2/24,            SYSDATE+2/24,            'PENDING', TRUNC(SYSDATE)-3+10/24);
INSERT INTO reservation VALUES (712, 402, 501, 301, TRUNC(SYSDATE)-1+9/24,   TRUNC(SYSDATE)-1+11/24,  'PENDING', TRUNC(SYSDATE)-6+10/24);

-- Past bookings without a log (waiting for staff)
INSERT INTO reservation VALUES (713, 405, 503, 305, TRUNC(SYSDATE)-1+14/24,  TRUNC(SYSDATE)-1+16/24,  'PENDING', TRUNC(SYSDATE)-5+10/24);
INSERT INTO reservation VALUES (714, 401, 502, 307, TRUNC(SYSDATE)-2+10/24,  TRUNC(SYSDATE)-2+12/24,  'PENDING', TRUNC(SYSDATE)-6+10/24);

-- No-shows confirmed by staff
INSERT INTO reservation VALUES (715, 406, 502, 307, TRUNC(SYSDATE)-11+9/24,  TRUNC(SYSDATE)-11+11/24, 'PENDING', TRUNC(SYSDATE)-16+10/24);
INSERT INTO reservation VALUES (716, 402, 501, 302, TRUNC(SYSDATE)-13+15/24, TRUNC(SYSDATE)-13+17/24, 'PENDING', TRUNC(SYSDATE)-18+10/24);
UPDATE reservation SET status = 'NO_SHOW' WHERE reservation_id IN (715, 716);

-- Cancelled
INSERT INTO reservation VALUES (717, 404, 503, 305, TRUNC(SYSDATE)+3+9/24,   TRUNC(SYSDATE)+3+11/24,  'PENDING', TRUNC(SYSDATE)-2+10/24);
INSERT INTO reservation VALUES (718, 403, 502, 303, TRUNC(SYSDATE)-6+10/24,  TRUNC(SYSDATE)-6+12/24,  'PENDING', TRUNC(SYSDATE)-12+10/24);
UPDATE reservation SET status = 'CANCELLED' WHERE reservation_id IN (717, 718);

-- Future pending bookings
INSERT INTO reservation VALUES (719, 401, 501, 301, TRUNC(SYSDATE)+1+9/24,   TRUNC(SYSDATE)+1+11/24,  'PENDING', TRUNC(SYSDATE)-1+10/24);
INSERT INTO reservation VALUES (720, 402, 501, 302, TRUNC(SYSDATE)+1+13/24,  TRUNC(SYSDATE)+1+15/24,  'PENDING', TRUNC(SYSDATE)-1+11/24);
INSERT INTO reservation VALUES (721, 403, 502, 303, TRUNC(SYSDATE)+2+9/24,   TRUNC(SYSDATE)+2+12/24,  'PENDING', TRUNC(SYSDATE)-1+12/24);
INSERT INTO reservation VALUES (722, 407, 503, 305, TRUNC(SYSDATE)+2+14/24,  TRUNC(SYSDATE)+2+16/24,  'PENDING', TRUNC(SYSDATE)-1+13/24);
INSERT INTO reservation VALUES (723, 406, 502, 307, TRUNC(SYSDATE)+4+10/24,  TRUNC(SYSDATE)+4+12/24,  'PENDING', TRUNC(SYSDATE)+9/24);
INSERT INTO reservation VALUES (724, 404, 503, 307, TRUNC(SYSDATE)+5+9/24,   TRUNC(SYSDATE)+5+11/24,  'PENDING', TRUNC(SYSDATE)+10/24);
INSERT INTO reservation VALUES (725, 405, 503, 305, TRUNC(SYSDATE)+6+9/24,   TRUNC(SYSDATE)+6+11/24,  'PENDING', TRUNC(SYSDATE)+11/24);

-- ---------------------------------------------------------------------
-- USAGE_LOG (811 and 812 have no actual_end yet)
-- ---------------------------------------------------------------------
INSERT INTO usage_log VALUES (801, 701, TRUNC(SYSDATE)-14+9/24+5/1440,  TRUNC(SYSDATE)-14+10/24+50/1440);
INSERT INTO usage_log VALUES (802, 702, TRUNC(SYSDATE)-10+13/24,        TRUNC(SYSDATE)-10+14/24+30/1440);
INSERT INTO usage_log VALUES (803, 703, TRUNC(SYSDATE)-7+9/24+10/1440,  TRUNC(SYSDATE)-7+11/24+45/1440);
INSERT INTO usage_log VALUES (804, 704, TRUNC(SYSDATE)-12+14/24,        TRUNC(SYSDATE)-12+15/24+40/1440);
INSERT INTO usage_log VALUES (805, 705, TRUNC(SYSDATE)-9+10/24+5/1440,  TRUNC(SYSDATE)-9+11/24+30/1440);
INSERT INTO usage_log VALUES (806, 706, TRUNC(SYSDATE)-8+9/24,          TRUNC(SYSDATE)-8+12/24+30/1440);
INSERT INTO usage_log VALUES (807, 707, TRUNC(SYSDATE)-3+9/24+15/1440,  TRUNC(SYSDATE)-3+10/24+45/1440);
INSERT INTO usage_log VALUES (808, 708, TRUNC(SYSDATE)-6+15/24,         TRUNC(SYSDATE)-6+16/24+20/1440);
INSERT INTO usage_log VALUES (809, 709, TRUNC(SYSDATE)-5+9/24+5/1440,   TRUNC(SYSDATE)-5+9/24+50/1440);
INSERT INTO usage_log VALUES (810, 710, TRUNC(SYSDATE)-4+13/24+10/1440, TRUNC(SYSDATE)-4+14/24+40/1440);
INSERT INTO usage_log VALUES (811, 711, SYSDATE-115/1440,               NULL);
INSERT INTO usage_log VALUES (812, 712, TRUNC(SYSDATE)-1+9/24+10/1440,  NULL);
INSERT INTO usage_log VALUES (813, 726, DATE '2025-02-10'+9/24+5/1440,  DATE '2025-02-10'+10/24+50/1440);
INSERT INTO usage_log VALUES (814, 727, DATE '2025-03-05'+13/24,        DATE '2025-03-05'+14/24+30/1440);

-- ---------------------------------------------------------------------
-- MAINTENANCE
--   901 scheduled, 902 and 903 completed, 904 cancelled,
--   905 delayed and still in progress (blocks equipment 308).
-- ---------------------------------------------------------------------
INSERT INTO maintenance (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end,
                         actual_start, actual_end, status, description)
VALUES (901, 303, 'ROUTINE',
        TRUNC(SYSDATE)+10+9/24, TRUNC(SYSDATE)+10+12/24,
        NULL, NULL, 'SCHEDULED', 'Routine nozzle cleaning.');

INSERT INTO maintenance (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end,
                         actual_start, actual_end, status, description)
VALUES (902, 304, 'REPAIR',
        TRUNC(SYSDATE)-20+9/24, TRUNC(SYSDATE)-18+17/24,
        TRUNC(SYSDATE)-20+9/24+15/1440, TRUNC(SYSDATE)-18+16/24, 'COMPLETED', 'Replaced extruder motor.');

INSERT INTO maintenance (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end,
                         actual_start, actual_end, status, description)
VALUES (903, 301, 'CALIBRATION',
        TRUNC(SYSDATE)-30+10/24, TRUNC(SYSDATE)-30+12/24,
        TRUNC(SYSDATE)-30+10/24+10/1440, TRUNC(SYSDATE)-30+11/24+40/1440, 'COMPLETED', 'Calibrated arm joints.');

INSERT INTO maintenance (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end,
                         actual_start, actual_end, status, description)
VALUES (904, 306, 'INSPECTION',
        TRUNC(SYSDATE)-40+9/24, TRUNC(SYSDATE)-40+11/24,
        NULL, NULL, 'CANCELLED', 'Cancelled because the unit was retired.');

INSERT INTO maintenance (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end,
                         actual_start, actual_end, status, description)
VALUES (905, 308, 'REPAIR',
        TRUNC(SYSDATE)-3+9/24, TRUNC(SYSDATE)-2+17/24,
        TRUNC(SYSDATE)-3+9/24+20/1440, NULL, 'IN_PROGRESS', 'Waiting for a spare part; still blocking the unit.');

COMMIT;

ALTER TRIGGER trg_reservation_period   ENABLE;
ALTER TRIGGER trg_reservation_training ENABLE;

-- ---------------------------------------------------------------------
-- Quick check: row counts (expected 3, 4, 4, 8, 8, 4, 3, 4, 14, 12, 27, 14, 5)
-- ---------------------------------------------------------------------
SELECT 'department' AS tbl, COUNT(*) AS cnt FROM department       UNION ALL
SELECT 'lab',               COUNT(*)        FROM lab               UNION ALL
SELECT 'equipment_type',    COUNT(*)        FROM equipment_type    UNION ALL
SELECT 'equipment',         COUNT(*)        FROM equipment         UNION ALL
SELECT 'researcher',        COUNT(*)        FROM researcher        UNION ALL
SELECT 'project',           COUNT(*)        FROM project           UNION ALL
SELECT 'training',          COUNT(*)        FROM training          UNION ALL
SELECT 'type_requirement',  COUNT(*)        FROM type_requirement  UNION ALL
SELECT 'training_record',   COUNT(*)        FROM training_record   UNION ALL
SELECT 'project_record',    COUNT(*)        FROM project_record    UNION ALL
SELECT 'reservation',       COUNT(*)        FROM reservation       UNION ALL
SELECT 'usage_log',         COUNT(*)        FROM usage_log         UNION ALL
SELECT 'maintenance',       COUNT(*)        FROM maintenance;

-- The rule tests are in 08_tests.sql.
