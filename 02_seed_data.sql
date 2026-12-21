WHENEVER SQLERROR EXIT FAILURE ROLLBACK

-- 1. DEPARTMENT
INSERT INTO DEPARTMENT (department_id, department_name)
VALUES (10, 'Computer Engineering');
INSERT INTO DEPARTMENT (department_id, department_name)
VALUES (20, 'Mechanical Engineering');
INSERT INTO DEPARTMENT (department_id, department_name)
VALUES (30, 'Physics');
INSERT INTO DEPARTMENT (department_id, department_name)
VALUES (40, 'Chemistry');
INSERT INTO DEPARTMENT (department_id, department_name)
VALUES (50, 'Materials Science');

-- 2. LAB
INSERT INTO LAB (lab_id, lab_name, building, room_no, department_id, phone)
VALUES (101, 'Robotics Lab', 'Engineering A', 'A-204', 10, 'Ext. 4101');
INSERT INTO LAB (lab_id, lab_name, building, room_no, department_id, phone)
VALUES (102, 'Prototyping Lab', 'Engineering B', 'B-101', 20, 'Ext. 4102');
INSERT INTO LAB (lab_id, lab_name, building, room_no, department_id, phone)
VALUES (103, 'Optics Lab', 'Science A', 'A-210', 30, NULL);
INSERT INTO LAB (lab_id, lab_name, building, room_no, department_id, phone)
VALUES (104, 'Analysis Lab', 'Science B', 'B-102', 40, 'Ext. 4104');
INSERT INTO LAB (lab_id, lab_name, building, room_no, department_id, phone)
VALUES (105, 'Central Lab', 'Main', 'G-01', NULL, NULL);

-- 3. EQUIPMENT_TYPE
INSERT INTO EQUIPMENT_TYPE (type_id, type_name, description)
VALUES (201, 'Robotic Arm', 'Pick and place');
INSERT INTO EQUIPMENT_TYPE (type_id, type_name, description)
VALUES (202, '3D Printer', 'Filament printing');
INSERT INTO EQUIPMENT_TYPE (type_id, type_name, description)
VALUES (203, 'Microscope', 'Optical imaging');
INSERT INTO EQUIPMENT_TYPE (type_id, type_name, description)
VALUES (204, 'Centrifuge', 'Sample separation');
INSERT INTO EQUIPMENT_TYPE (type_id, type_name, description)
VALUES (205, 'Digital Scale', 'Mass measurement');

-- 4. EQUIPMENT
INSERT INTO EQUIPMENT (equipment_id, serial_no, status, type_id, lab_id)
VALUES (301, 'RA-00301', 'OPERATIONAL', 201, 101);
INSERT INTO EQUIPMENT (equipment_id, serial_no, status, type_id, lab_id)
VALUES (302, 'PR-00302', 'OPERATIONAL', 202, 102);
INSERT INTO EQUIPMENT (equipment_id, serial_no, status, type_id, lab_id)
VALUES (303, 'MI-00303', 'OPERATIONAL', 203, 103);
INSERT INTO EQUIPMENT (equipment_id, serial_no, status, type_id, lab_id)
VALUES (304, 'CE-00304', 'OPERATIONAL', 204, 104);
INSERT INTO EQUIPMENT (equipment_id, serial_no, status, type_id, lab_id)
VALUES (305, 'DS-00305', 'OPERATIONAL', 205, 105);
INSERT INTO EQUIPMENT (equipment_id, serial_no, status, type_id, lab_id)
VALUES (306, 'RA-00306', 'OUT_OF_SERVICE', 201, 101);

-- 5. RESEARCHER
INSERT INTO RESEARCHER (researcher_id, first_name, last_name, email, title, department_id)
VALUES (401, 'Ada', 'Kaya', 'ada@example.org', 'PHD_STUDENT', 10);
INSERT INTO RESEARCHER (researcher_id, first_name, last_name, email, title, department_id)
VALUES (402, 'Can', 'Ak', 'can@example.org', 'MSC_STUDENT', 20);
INSERT INTO RESEARCHER (researcher_id, first_name, last_name, email, title, department_id)
VALUES (403, 'Ece', 'Tan', 'ece@example.org', 'UNDERGRADUATE', 30);
INSERT INTO RESEARCHER (researcher_id, first_name, last_name, email, title, department_id)
VALUES (404, 'Ali', 'Sen', 'ali@example.org', 'PROFESSOR', 40);
INSERT INTO RESEARCHER (researcher_id, first_name, last_name, email, title, department_id)
VALUES (405, 'Su', 'Gul', 'su@example.org', 'RESEARCH_ASSISTANT', 50);

-- 6. PROJECT
INSERT INTO PROJECT (project_id, project_title, start_date, finish_date)
VALUES (501, 'Robotic Grasping', TRUNC(SYSDATE) - 500, TRUNC(SYSDATE) + 180);
INSERT INTO PROJECT (project_id, project_title, start_date, finish_date)
VALUES (502, 'Rapid Prototyping', TRUNC(SYSDATE) - 500, TRUNC(SYSDATE) + 180);
INSERT INTO PROJECT (project_id, project_title, start_date, finish_date)
VALUES (503, 'Optical Imaging', TRUNC(SYSDATE) - 500, TRUNC(SYSDATE) + 180);
INSERT INTO PROJECT (project_id, project_title, start_date, finish_date)
VALUES (504, 'Sample Analysis', TRUNC(SYSDATE) - 500, TRUNC(SYSDATE) + 180);
INSERT INTO PROJECT (project_id, project_title, start_date, finish_date)
VALUES (505, 'Material Density', TRUNC(SYSDATE) - 500, NULL);

-- 7. PROJECT_RECORD
INSERT INTO PROJECT_RECORD (researcher_id, project_id)
VALUES (401, 501);
INSERT INTO PROJECT_RECORD (researcher_id, project_id)
VALUES (402, 502);
INSERT INTO PROJECT_RECORD (researcher_id, project_id)
VALUES (403, 503);
INSERT INTO PROJECT_RECORD (researcher_id, project_id)
VALUES (404, 504);
INSERT INTO PROJECT_RECORD (researcher_id, project_id)
VALUES (405, 505);
INSERT INTO PROJECT_RECORD (researcher_id, project_id)
VALUES (401, 502);

-- 8. TRAINING
INSERT INTO TRAINING (training_id, training_name, description, validity_months)
VALUES (601, 'Robotic Arm Safety', 'Emergency stops', 12);
INSERT INTO TRAINING (training_id, training_name, description, validity_months)
VALUES (602, 'General Lab Safety', 'Lab procedures', NULL);
INSERT INTO TRAINING (training_id, training_name, description, validity_months)
VALUES (603, 'Printer Safety', 'Hot surfaces', 24);
INSERT INTO TRAINING (training_id, training_name, description, validity_months)
VALUES (604, 'Optics Basics', 'Lens handling', 12);
INSERT INTO TRAINING (training_id, training_name, description, validity_months)
VALUES (605, 'Centrifuge Safety', 'Rotor balance', 6);

-- 9. TRAINING_RECORD
-- 401 renewed training 601 before the original certificate expired.
INSERT INTO TRAINING_RECORD (researcher_id, training_id, version, complete_date)
VALUES (401, 601, 1, TRUNC(SYSDATE) - 370);
INSERT INTO TRAINING_RECORD (researcher_id, training_id, version, complete_date)
VALUES (401, 601, 2, TRUNC(SYSDATE) - 30);
INSERT INTO TRAINING_RECORD (researcher_id, training_id, version, complete_date)
VALUES (401, 602, 1, TRUNC(SYSDATE) - 400);
INSERT INTO TRAINING_RECORD (researcher_id, training_id, version, complete_date)
VALUES (402, 603, 1, TRUNC(SYSDATE) - 60);
INSERT INTO TRAINING_RECORD (researcher_id, training_id, version, complete_date)
VALUES (403, 604, 1, TRUNC(SYSDATE) - 60);
INSERT INTO TRAINING_RECORD (researcher_id, training_id, version, complete_date)
VALUES (404, 605, 1, TRUNC(SYSDATE) - 60);

-- 10. TYPE_REQUIREMENT
-- Type 205 requires no training.
INSERT INTO TYPE_REQUIREMENT (type_id, training_id)
VALUES (201, 601);
INSERT INTO TYPE_REQUIREMENT (type_id, training_id)
VALUES (201, 602);
INSERT INTO TYPE_REQUIREMENT (type_id, training_id)
VALUES (202, 603);
INSERT INTO TYPE_REQUIREMENT (type_id, training_id)
VALUES (203, 604);
INSERT INTO TYPE_REQUIREMENT (type_id, training_id)
VALUES (204, 605);

-- 11. RESERVATION
-- BR12 at load: 701-704 COMPLETED, 705 IN_USE, 706 NO_SHOW, 707 CANCELLED,
-- 708 AWAITING_LOG, 709 PENDING. Only stored states are inserted.
INSERT INTO RESERVATION (reservation_id, researcher_id, project_id, equipment_id, planned_start, planned_end, status, created_at)
VALUES (701, 401, 501, 301, TRUNC(SYSDATE) -8 + 10/24, TRUNC(SYSDATE) -8 + 12/24, 'PENDING', TRUNC(SYSDATE) - 10);
INSERT INTO RESERVATION (reservation_id, researcher_id, project_id, equipment_id, planned_start, planned_end, status, created_at)
VALUES (702, 402, 502, 302, TRUNC(SYSDATE) -7 + 10/24, TRUNC(SYSDATE) -7 + 12/24, 'PENDING', TRUNC(SYSDATE) - 10);
INSERT INTO RESERVATION (reservation_id, researcher_id, project_id, equipment_id, planned_start, planned_end, status, created_at)
VALUES (703, 403, 503, 303, TRUNC(SYSDATE) -6 + 10/24, TRUNC(SYSDATE) -6 + 12/24, 'PENDING', TRUNC(SYSDATE) - 10);
INSERT INTO RESERVATION (reservation_id, researcher_id, project_id, equipment_id, planned_start, planned_end, status, created_at)
VALUES (704, 404, 504, 304, TRUNC(SYSDATE) -5 + 10/24, TRUNC(SYSDATE) -5 + 12/24, 'PENDING', TRUNC(SYSDATE) - 10);
INSERT INTO RESERVATION (reservation_id, researcher_id, project_id, equipment_id, planned_start, planned_end, status, created_at)
VALUES (705, 405, 505, 305, SYSDATE - 1/24, SYSDATE + 1/24, 'PENDING', TRUNC(SYSDATE) - 10);
INSERT INTO RESERVATION (reservation_id, researcher_id, project_id, equipment_id, planned_start, planned_end, status, created_at)
VALUES (706, 401, 501, 301, TRUNC(SYSDATE) -4 + 10/24, TRUNC(SYSDATE) -4 + 12/24, 'NO_SHOW', TRUNC(SYSDATE) - 10);
INSERT INTO RESERVATION (reservation_id, researcher_id, project_id, equipment_id, planned_start, planned_end, status, created_at)
VALUES (707, 402, 502, 302, TRUNC(SYSDATE) -3 + 10/24, TRUNC(SYSDATE) -3 + 12/24, 'CANCELLED', TRUNC(SYSDATE) - 10);
INSERT INTO RESERVATION (reservation_id, researcher_id, project_id, equipment_id, planned_start, planned_end, status, created_at)
VALUES (708, 403, 503, 303, TRUNC(SYSDATE) -2 + 10/24, TRUNC(SYSDATE) -2 + 12/24, 'PENDING', TRUNC(SYSDATE) - 10);
INSERT INTO RESERVATION (reservation_id, researcher_id, project_id, equipment_id, planned_start, planned_end, status, created_at)
VALUES (709, 401, 501, 301, TRUNC(SYSDATE) +2 + 10/24, TRUNC(SYSDATE) +2 + 12/24, 'PENDING', TRUNC(SYSDATE) - 10);

-- 12. USAGE_LOG
-- Closed sessions last 105 minutes. Log 805 is still open.
INSERT INTO USAGE_LOG (log_id, reservation_id, actual_start, actual_end)
VALUES (801, 701, TRUNC(SYSDATE) -8 + 10/24 + 5/1440, TRUNC(SYSDATE) -8 + 12/24 - 10/1440);
INSERT INTO USAGE_LOG (log_id, reservation_id, actual_start, actual_end)
VALUES (802, 702, TRUNC(SYSDATE) -7 + 10/24 + 5/1440, TRUNC(SYSDATE) -7 + 12/24 - 10/1440);
INSERT INTO USAGE_LOG (log_id, reservation_id, actual_start, actual_end)
VALUES (803, 703, TRUNC(SYSDATE) -6 + 10/24 + 5/1440, TRUNC(SYSDATE) -6 + 12/24 - 10/1440);
INSERT INTO USAGE_LOG (log_id, reservation_id, actual_start, actual_end)
VALUES (804, 704, TRUNC(SYSDATE) -5 + 10/24 + 5/1440, TRUNC(SYSDATE) -5 + 12/24 - 10/1440);
INSERT INTO USAGE_LOG (log_id, reservation_id, actual_start, actual_end)
VALUES (805, 705, SYSDATE - 30/1440, NULL);

-- 13. MAINTENANCE
-- 901 preserves both planned and actual times.
INSERT INTO MAINTENANCE (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end, actual_start, actual_end, status, description)
VALUES (901, 301, 'CALIBRATION', TRUNC(SYSDATE) -12 + 10/24, TRUNC(SYSDATE) -12 + 12/24, TRUNC(SYSDATE) -12 + 10/24 + 15/1440, TRUNC(SYSDATE) -12 + 12/24 + 30/1440, 'COMPLETED', 'Finished 30 minutes late');
INSERT INTO MAINTENANCE (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end, actual_start, actual_end, status, description)
VALUES (902, 302, 'ROUTINE', TRUNC(SYSDATE) +3 + 9/24, TRUNC(SYSDATE) +3 + 11/24, NULL, NULL, 'SCHEDULED', 'Clean nozzle');
INSERT INTO MAINTENANCE (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end, actual_start, actual_end, status, description)
VALUES (903, 303, 'INSPECTION', TRUNC(SYSDATE) -11 + 9/24, TRUNC(SYSDATE) -11 + 11/24, NULL, NULL, 'CANCELLED', 'Inspection cancelled');
INSERT INTO MAINTENANCE (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end, actual_start, actual_end, status, description)
VALUES (904, 304, 'ROUTINE', TRUNC(SYSDATE) -13 + 9/24, TRUNC(SYSDATE) -13 + 11/24, TRUNC(SYSDATE) -13 + 9/24, TRUNC(SYSDATE) -13 + 10/24, 'COMPLETED', 'Clean rotor');
INSERT INTO MAINTENANCE (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end, actual_start, actual_end, status, description)
VALUES (905, 306, 'REPAIR', SYSDATE - 2/24, SYSDATE + 2/24, SYSDATE - 1/24, NULL, 'IN_PROGRESS', 'Replace motor');

COMMIT;
WHENEVER SQLERROR CONTINUE NONE
