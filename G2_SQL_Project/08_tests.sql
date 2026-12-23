-- CENG315 G2 - 08_tests.sql
-- Run one statement at a time
-- Every statement must FAIL with the code above it

-- 20001 future training date
INSERT INTO training_record VALUES (406, 601, 1, SYSDATE+1);

-- 20004 not a project member
INSERT INTO reservation VALUES (799, 406, 501, 307, TRUNC(SYSDATE)+8+9/24, TRUNC(SYSDATE)+8+11/24, 'PENDING', SYSDATE);

-- 20005 start in the past
INSERT INTO reservation VALUES (799, 406, 502, 307, SYSDATE-1, SYSDATE-1+2/24, 'PENDING', SYSDATE);

-- 20007 equipment out of service
INSERT INTO reservation VALUES (799, 403, 502, 304, TRUNC(SYSDATE)+8+9/24, TRUNC(SYSDATE)+8+11/24, 'PENDING', SYSDATE);

-- 20008 expired certificate
INSERT INTO reservation VALUES (799, 405, 501, 302, TRUNC(SYSDATE)+8+9/24, TRUNC(SYSDATE)+8+11/24, 'PENDING', SYSDATE);

-- 20015 overlaps booking 721
INSERT INTO reservation VALUES (799, 403, 502, 303, TRUNC(SYSDATE)+2+10/24, TRUNC(SYSDATE)+2+11/24, 'PENDING', SYSDATE);

-- 20016 equipment under maintenance
INSERT INTO reservation VALUES (799, 403, 502, 303, TRUNC(SYSDATE)+10+10/24, TRUNC(SYSDATE)+10+11/24, 'PENDING', SYSDATE);

-- 20014 maintenance over booking 721
INSERT INTO maintenance (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end, status)
VALUES (998, 303, 'ROUTINE', TRUNC(SYSDATE)+2+8/24, TRUNC(SYSDATE)+2+13/24, 'SCHEDULED');

-- 20012 no show before the end
UPDATE reservation SET status = 'NO_SHOW' WHERE reservation_id = 719;

-- 20002 log for a cancelled booking
INSERT INTO usage_log (log_id, reservation_id, actual_start) VALUES (899, 718, SYSDATE-1/24);

-- 20017 change a used booking
UPDATE reservation SET planned_end = planned_end + 1/24 WHERE reservation_id = 701;

-- 20013 change planned maintenance time
UPDATE maintenance SET planned_end = planned_end + 1 WHERE maintenance_id = 905;

ROLLBACK;


-- Usage log opens and closes
-- Expected IN_USE then COMPLETED
INSERT INTO usage_log (log_id, reservation_id, actual_start) VALUES (899, 713, TRUNC(SYSDATE)-1+14/24);
SELECT status FROM reservation_view WHERE reservation_id = 713;
UPDATE usage_log SET actual_end = TRUNC(SYSDATE)-1+15/24 WHERE log_id = 899;
SELECT status FROM reservation_view WHERE reservation_id = 713;
ROLLBACK;

-- 20003 actual start in the future
INSERT INTO usage_log (log_id, reservation_id, actual_start) VALUES (899, 719, SYSDATE+1);

-- 20023 session during maintenance
INSERT INTO maintenance (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end, actual_start, status)
VALUES (998, 305, 'REPAIR', TRUNC(SYSDATE)-1+16/24, TRUNC(SYSDATE)-1+18/24, TRUNC(SYSDATE)-1+13/24, 'IN_PROGRESS');
INSERT INTO usage_log (log_id, reservation_id, actual_start) VALUES (899, 713, TRUNC(SYSDATE)-1+14/24);
ROLLBACK;

-- Maintenance delay cancels booking 721
-- Expected CANCELLED
INSERT INTO maintenance (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end, actual_start, actual_end, status)
VALUES (998, 303, 'REPAIR', SYSDATE-2/24, SYSDATE+2/24, SYSDATE-2/24, TRUNC(SYSDATE)+2+12/24, 'IN_PROGRESS');
SELECT status FROM reservation WHERE reservation_id = 721;
ROLLBACK;

-- Out of service cancels booking 719
-- Expected CANCELLED
UPDATE equipment SET status = 'OUT_OF_SERVICE' WHERE equipment_id = 301;
SELECT status FROM reservation WHERE reservation_id = 719;
ROLLBACK;

-- Retired equipment cancels booking 719
-- Expected CANCELLED
UPDATE equipment SET status = 'RETIRED' WHERE equipment_id = 301;
SELECT status FROM reservation WHERE reservation_id = 719;
ROLLBACK;

-- 20024 session before the reserved time
INSERT INTO usage_log (log_id, reservation_id, actual_start) VALUES (899, 719, SYSDATE-1/24);

-- 20025 actual end in the future
UPDATE usage_log SET actual_end = SYSDATE+1 WHERE log_id = 811;

-- 20026 cancel after the planned end
UPDATE reservation SET status = 'CANCELLED' WHERE reservation_id = 714;

-- 20027 maintenance started in the future
UPDATE maintenance SET actual_start = SYSDATE+1 WHERE maintenance_id = 901;

-- 20028 completed maintenance ends in the future
UPDATE maintenance SET status = 'COMPLETED', actual_end = SYSDATE+1 WHERE maintenance_id = 905;

-- Booking on the project finish date is accepted
UPDATE project SET finish_date = TRUNC(SYSDATE)+8 WHERE project_id = 502;
INSERT INTO reservation VALUES (799, 406, 502, 307, TRUNC(SYSDATE)+8+9/24, TRUNC(SYSDATE)+8+11/24, 'PENDING', SYSDATE);
ROLLBACK;
