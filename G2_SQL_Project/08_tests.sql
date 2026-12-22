-- =====================================================================
-- CENG315 G2 - 08_tests.sql
-- Automatic tests for the business rules, with the data from 04_data.sql.
--
-- Run order: last, soon after 04_data.sql. Some sample rows are "in use
-- now", so results can change if the data is some hours old.
-- Run it as the schema owner. Every test undoes its own changes.
--
-- Output: one PASS or FAIL line per test, then the totals.
--
-- How a test works
--   expect_error  the statement must fail with exactly the given code
--   expect_ok     the statement must succeed
--   expect_value  the query must return the given value
--   p_setup       an optional statement that prepares the situation first
--
-- To test the rules for researchers (T11), the setup changes a researcher's
-- email to the current login name. The trigger then treats this session as
-- that researcher until the test is undone.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    v_pass PLS_INTEGER := 0;
    v_fail PLS_INTEGER := 0;

    c_as_402 CONSTANT VARCHAR2(200) := 'UPDATE researcher SET email = USER WHERE researcher_id = 402';
    c_as_405 CONSTANT VARCHAR2(200) := 'UPDATE researcher SET email = USER WHERE researcher_id = 405';

    PROCEDURE log_result (p_name VARCHAR2, p_ok BOOLEAN, p_detail VARCHAR2 DEFAULT NULL) IS
    BEGIN
        IF p_ok THEN
            v_pass := v_pass + 1;
            DBMS_OUTPUT.PUT_LINE('PASS  ' || p_name);
        ELSE
            v_fail := v_fail + 1;
            DBMS_OUTPUT.PUT_LINE('FAIL  ' || p_name || ' -> ' || p_detail);
        END IF;
    END log_result;

    -- Runs the setup statement; a failing setup is reported as a failed test
    FUNCTION setup_ok (p_name VARCHAR2, p_setup VARCHAR2) RETURN BOOLEAN IS
    BEGIN
        IF p_setup IS NOT NULL THEN
            EXECUTE IMMEDIATE p_setup;
        END IF;
        RETURN TRUE;
    EXCEPTION
        WHEN OTHERS THEN
            log_result(p_name, FALSE, 'setup failed: ' || SQLERRM);
            RETURN FALSE;
    END setup_ok;

    PROCEDURE expect_error (p_name VARCHAR2, p_code NUMBER, p_sql VARCHAR2, p_setup VARCHAR2 DEFAULT NULL) IS
    BEGIN
        SAVEPOINT before_test;
        IF setup_ok(p_name, p_setup) THEN
            BEGIN
                EXECUTE IMMEDIATE p_sql;
                log_result(p_name, FALSE, 'the statement was accepted');
            EXCEPTION
                WHEN OTHERS THEN
                    log_result(p_name, SQLCODE = p_code, SQLERRM);
            END;
        END IF;
        ROLLBACK TO before_test;
    END expect_error;

    PROCEDURE expect_ok (p_name VARCHAR2, p_sql VARCHAR2, p_setup VARCHAR2 DEFAULT NULL) IS
    BEGIN
        SAVEPOINT before_test;
        IF setup_ok(p_name, p_setup) THEN
            BEGIN
                EXECUTE IMMEDIATE p_sql;
                log_result(p_name, TRUE);
            EXCEPTION
                WHEN OTHERS THEN
                    log_result(p_name, FALSE, SQLERRM);
            END;
        END IF;
        ROLLBACK TO before_test;
    END expect_ok;

    PROCEDURE expect_value (p_name VARCHAR2, p_expected VARCHAR2, p_query VARCHAR2, p_setup VARCHAR2 DEFAULT NULL) IS
        v_actual VARCHAR2(4000);
    BEGIN
        SAVEPOINT before_test;
        IF setup_ok(p_name, p_setup) THEN
            BEGIN
                EXECUTE IMMEDIATE p_query INTO v_actual;
                log_result(p_name,
                           NVL(v_actual, '(null)') = NVL(p_expected, '(null)'),
                           'expected ' || NVL(p_expected, '(null)') || ', got ' || NVL(v_actual, '(null)'));
            EXCEPTION
                WHEN OTHERS THEN
                    log_result(p_name, FALSE, SQLERRM);
            END;
        END IF;
        ROLLBACK TO before_test;
    END expect_value;

BEGIN
    -- -----------------------------------------------------------------
    -- BR4: project membership (T12)
    -- -----------------------------------------------------------------
    expect_error('BR4  remove all members of project 504', -20021,
        q'[DELETE FROM project_record WHERE project_id = 504]');
    expect_ok('BR4  remove one of the two members of project 504',
        q'[DELETE FROM project_record WHERE project_id = 504 AND researcher_id = 403]');

    -- -----------------------------------------------------------------
    -- BR5: researcher must be a project member (T3)
    -- -----------------------------------------------------------------
    expect_error('BR5  researcher 406 is not in project 501', -20004,
        q'[INSERT INTO reservation VALUES (799, 406, 501, 307,
             TRUNC(SYSDATE)+8+9/24, TRUNC(SYSDATE)+8+11/24, 'PENDING', SYSDATE)]');

    -- -----------------------------------------------------------------
    -- BR7, BR8: training completions (T13, T1)
    -- -----------------------------------------------------------------
    expect_error('BR7  version 3 completed before version 2', -20022,
        q'[INSERT INTO training_record VALUES (401, 601, 3, ADD_MONTHS(TRUNC(SYSDATE), -6))]');
    expect_ok('BR7  version 3 completed after version 2',
        q'[INSERT INTO training_record VALUES (401, 601, 3, TRUNC(SYSDATE) - 1)]');
    expect_error('BR8  completion date in the future', -20001,
        q'[INSERT INTO training_record VALUES (406, 602, 1, SYSDATE + 30)]');

    -- -----------------------------------------------------------------
    -- BR9: valid certificates until planned_end (T5)
    -- -----------------------------------------------------------------
    expect_error('BR9  expired certificate of researcher 405', -20008,
        q'[INSERT INTO reservation VALUES (799, 405, 501, 302,
             TRUNC(SYSDATE)+8+9/24, TRUNC(SYSDATE)+8+11/24, 'PENDING', SYSDATE)]');
    expect_ok('BR9  oscilloscope needs no training',
        q'[INSERT INTO reservation VALUES (799, 406, 502, 307,
             TRUNC(SYSDATE)+8+9/24, TRUNC(SYSDATE)+8+11/24, 'PENDING', SYSDATE)]');

    -- -----------------------------------------------------------------
    -- BR10, BR20: reservation period (T4)
    -- -----------------------------------------------------------------
    expect_error('BR10 booking in the past', -20005,
        q'[INSERT INTO reservation VALUES (799, 401, 501, 301,
             TRUNC(SYSDATE)-3+9/24, TRUNC(SYSDATE)-3+11/24, 'PENDING', SYSDATE)]');
    expect_error('BR10 project 504 is already finished', -20006,
        q'[INSERT INTO reservation VALUES (799, 407, 504, 307,
             TRUNC(SYSDATE)+8+9/24, TRUNC(SYSDATE)+8+11/24, 'PENDING', SYSDATE)]');
    expect_ok('BR10 booking that ends exactly at the project finish date',
        q'[INSERT INTO reservation VALUES (799, 406, 502, 307,
             TRUNC(SYSDATE)+7+22/24, TRUNC(SYSDATE)+8, 'PENDING', SYSDATE)]',
        q'[UPDATE project SET finish_date = TRUNC(SYSDATE)+8 WHERE project_id = 502]');
    expect_error('BR10 booking that ends after the project finish date', -20006,
        q'[INSERT INTO reservation VALUES (799, 406, 502, 307,
             TRUNC(SYSDATE)+8+9/24, TRUNC(SYSDATE)+8+11/24, 'PENDING', SYSDATE)]',
        q'[UPDATE project SET finish_date = TRUNC(SYSDATE)+8 WHERE project_id = 502]');
    expect_error('BR20 move booking 722 to a finished project', -20006,
        q'[UPDATE reservation SET project_id = 504 WHERE reservation_id = 722]');

    -- -----------------------------------------------------------------
    -- BR11: no overlapping pending reservations (T9)
    -- -----------------------------------------------------------------
    expect_error('BR11 10:00-12:00 overlaps booking 719', -20015,
        q'[INSERT INTO reservation VALUES (799, 402, 501, 301,
             TRUNC(SYSDATE)+1+10/24, TRUNC(SYSDATE)+1+12/24, 'PENDING', SYSDATE)]');
    expect_ok('BR11 11:00-12:00 starts when booking 719 ends',
        q'[INSERT INTO reservation VALUES (799, 402, 501, 301,
             TRUNC(SYSDATE)+1+11/24, TRUNC(SYSDATE)+1+12/24, 'PENDING', SYSDATE)]');
    expect_ok('BR11 same interval as the cancelled booking 717',
        q'[INSERT INTO reservation VALUES (799, 407, 503, 305,
             TRUNC(SYSDATE)+3+9/24, TRUNC(SYSDATE)+3+11/24, 'PENDING', SYSDATE)]');

    -- -----------------------------------------------------------------
    -- BR12: reservation states (T6)
    -- -----------------------------------------------------------------
    expect_error('BR12 new reservation stored as NO_SHOW', -20018,
        q'[INSERT INTO reservation VALUES (799, 406, 502, 307,
             TRUNC(SYSDATE)+8+9/24, TRUNC(SYSDATE)+8+11/24, 'NO_SHOW', SYSDATE)]');
    expect_error('BR12 reopen the cancelled booking 717', -20009,
        q'[UPDATE reservation SET status = 'PENDING' WHERE reservation_id = 717]');
    expect_error('BR12 cancel the no-show booking 715', -20010,
        q'[UPDATE reservation SET status = 'CANCELLED' WHERE reservation_id = 715]');
    expect_error('BR12 cancel booking 701, which has a usage log', -20011,
        q'[UPDATE reservation SET status = 'CANCELLED' WHERE reservation_id = 701]');
    expect_error('BR12 NO_SHOW before the booking has ended', -20012,
        q'[UPDATE reservation SET status = 'NO_SHOW' WHERE reservation_id = 719]');
    expect_ok('BR12 NO_SHOW for booking 713, which ended without a log',
        q'[UPDATE reservation SET status = 'NO_SHOW' WHERE reservation_id = 713]');

    -- -----------------------------------------------------------------
    -- BR12, BR22: researchers manage only their own bookings (T11)
    -- -----------------------------------------------------------------
    expect_ok('BR22 researcher 402 cancels their own booking 720',
        q'[UPDATE reservation SET status = 'CANCELLED' WHERE reservation_id = 720]', c_as_402);
    expect_error('BR22 researcher 402 cancels booking 719 of researcher 401', -20019,
        q'[UPDATE reservation SET status = 'CANCELLED' WHERE reservation_id = 719]', c_as_402);
    expect_error('BR22 researcher 402 books in the name of researcher 406', -20019,
        q'[INSERT INTO reservation VALUES (799, 406, 502, 307,
             TRUNC(SYSDATE)+8+9/24, TRUNC(SYSDATE)+8+11/24, 'PENDING', SYSDATE)]', c_as_402);
    expect_error('BR12 researcher 405 sets NO_SHOW on their own booking 713', -20020,
        q'[UPDATE reservation SET status = 'NO_SHOW' WHERE reservation_id = 713]', c_as_405);

    -- -----------------------------------------------------------------
    -- BR13, BR16: equipment condition (T4, T7)
    -- -----------------------------------------------------------------
    expect_error('BR13 book equipment 304, which is OUT_OF_SERVICE', -20007,
        q'[INSERT INTO reservation VALUES (799, 403, 502, 304,
             TRUNC(SYSDATE)+8+9/24, TRUNC(SYSDATE)+8+11/24, 'PENDING', SYSDATE)]');
    expect_value('BR16 OUT_OF_SERVICE cancels the future booking 721', 'CANCELLED',
        q'[SELECT status FROM reservation WHERE reservation_id = 721]',
        q'[UPDATE equipment SET status = 'OUT_OF_SERVICE' WHERE equipment_id = 303]');

    -- -----------------------------------------------------------------
    -- BR15: planned maintenance times stay fixed (T8)
    -- -----------------------------------------------------------------
    expect_error('BR15 change the planned end of running maintenance 905', -20013,
        q'[UPDATE maintenance SET planned_end = planned_end + 1 WHERE maintenance_id = 905]');

    -- -----------------------------------------------------------------
    -- BR16: maintenance and bookings block each other (T8, T9)
    -- -----------------------------------------------------------------
    expect_error('BR16 schedule maintenance over booking 721', -20014,
        q'[INSERT INTO maintenance (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end, status)
           VALUES (998, 303, 'ROUTINE', TRUNC(SYSDATE)+2+8/24, TRUNC(SYSDATE)+2+13/24, 'SCHEDULED')]');
    expect_error('BR16 reactivate cancelled maintenance over booking 721', -20014,
        q'[UPDATE maintenance SET status = 'SCHEDULED' WHERE maintenance_id = 998]',
        q'[INSERT INTO maintenance (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end, status)
           VALUES (998, 303, 'ROUTINE', TRUNC(SYSDATE)+2+8/24, TRUNC(SYSDATE)+2+13/24, 'CANCELLED')]');
    expect_error('BR16 book during the scheduled maintenance 901', -20016,
        q'[INSERT INTO reservation VALUES (799, 403, 502, 303,
             TRUNC(SYSDATE)+10+10/24, TRUNC(SYSDATE)+10+11/24, 'PENDING', SYSDATE)]');
    expect_error('BR16 book equipment 308 during overdue maintenance', -20016,
        q'[INSERT INTO reservation VALUES (799, 404, 503, 308,
             TRUNC(SYSDATE)+8+9/24, TRUNC(SYSDATE)+8+11/24, 'PENDING', SYSDATE)]');
    expect_error('BR16 running maintenance without a known end blocks later days', -20016,
        q'[INSERT INTO reservation VALUES (799, 406, 502, 307,
             TRUNC(SYSDATE)+8+9/24, TRUNC(SYSDATE)+8+11/24, 'PENDING', SYSDATE)]',
        q'[INSERT INTO maintenance (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end, actual_start, status)
           VALUES (998, 307, 'REPAIR', SYSDATE-1/24, SYSDATE+1/24, SYSDATE-1/24, 'IN_PROGRESS')]');
    expect_ok('BR16 book equipment 308 after the expected end is recorded',
        q'[INSERT INTO reservation VALUES (799, 404, 503, 308,
             TRUNC(SYSDATE)+8+9/24, TRUNC(SYSDATE)+8+11/24, 'PENDING', SYSDATE)]',
        q'[UPDATE maintenance SET actual_end = SYSDATE + 2 WHERE maintenance_id = 905]');

    -- -----------------------------------------------------------------
    -- BR16: maintenance delays (T14). Booking 721 is 09:00-12:00.
    -- -----------------------------------------------------------------
    expect_value('BR16 delay covers booking 721 completely', 'CANCELLED',
        q'[SELECT status FROM reservation WHERE reservation_id = 721]',
        q'[INSERT INTO maintenance (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end, actual_start, actual_end, status)
           VALUES (998, 303, 'REPAIR', SYSDATE-2/24, SYSDATE+2/24, SYSDATE-2/24, TRUNC(SYSDATE)+2+12/24, 'IN_PROGRESS')]');
    expect_value('BR16 delay until 11:00 leaves booking 721 pending', 'PENDING',
        q'[SELECT status FROM reservation WHERE reservation_id = 721]',
        q'[INSERT INTO maintenance (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end, actual_start, actual_end, status)
           VALUES (998, 303, 'REPAIR', SYSDATE-2/24, SYSDATE+2/24, SYSDATE-2/24, TRUNC(SYSDATE)+2+11/24, 'IN_PROGRESS')]');

    -- -----------------------------------------------------------------
    -- BR16, BR17: usage logs (T2)
    -- -----------------------------------------------------------------
    expect_error('BR17 usage log for the cancelled booking 718', -20002,
        q'[INSERT INTO usage_log (log_id, reservation_id, actual_start) VALUES (899, 718, SYSDATE - 1)]');
    expect_error('BR17 usage log that starts in the future', -20003,
        q'[INSERT INTO usage_log (log_id, reservation_id, actual_start) VALUES (899, 713, SYSDATE + 1)]');
    expect_error('BR17 second usage log for booking 701', -1,
        q'[INSERT INTO usage_log (log_id, reservation_id, actual_start) VALUES (899, 701, SYSDATE - 1)]');
    expect_error('BR16 session that begins during maintenance', -20023,
        q'[INSERT INTO usage_log (log_id, reservation_id, actual_start)
           VALUES (899, 713, TRUNC(SYSDATE)-1+14/24)]',
        q'[INSERT INTO maintenance (maintenance_id, equipment_id, maintenance_type, planned_start, planned_end, actual_start, status)
           VALUES (998, 305, 'REPAIR', TRUNC(SYSDATE)-1+16/24, TRUNC(SYSDATE)-1+18/24, TRUNC(SYSDATE)-1+13/24, 'IN_PROGRESS')]');
    expect_ok('BR17 close the open log 812',
        q'[UPDATE usage_log SET actual_end = SYSDATE WHERE log_id = 812]');

    -- -----------------------------------------------------------------
    -- BR21: history stays intact (T10, foreign keys)
    -- -----------------------------------------------------------------
    expect_error('BR21 change booking 701 after its usage was logged', -20017,
        q'[UPDATE reservation SET planned_end = planned_end + 1/24 WHERE reservation_id = 701]');
    expect_error('BR21 delete equipment that has reservations', -2292,
        q'[DELETE FROM equipment WHERE equipment_id = 301]');

    -- -----------------------------------------------------------------
    -- Section 7.1: views
    -- -----------------------------------------------------------------
    expect_value('View 701 has a closed log', 'COMPLETED',
        q'[SELECT status FROM reservation_view WHERE reservation_id = 701]');
    expect_value('View 711 has an open log', 'IN_USE',
        q'[SELECT status FROM reservation_view WHERE reservation_id = 711]');
    expect_value('View 713 ended without a log', 'AWAITING_LOG',
        q'[SELECT status FROM reservation_view WHERE reservation_id = 713]');
    expect_value('View 715 was set to NO_SHOW', 'NO_SHOW',
        q'[SELECT status FROM reservation_view WHERE reservation_id = 715]');
    expect_value('View 715 with a late log', 'COMPLETED',
        q'[SELECT status FROM reservation_view WHERE reservation_id = 715]',
        q'[INSERT INTO usage_log VALUES (899, 715, TRUNC(SYSDATE)-11+9/24, TRUNC(SYSDATE)-11+10/24)]');
    expect_value('View 717 was cancelled', 'CANCELLED',
        q'[SELECT status FROM reservation_view WHERE reservation_id = 717]');
    expect_value('View 719 is in the future', 'PENDING',
        q'[SELECT status FROM reservation_view WHERE reservation_id = 719]');
    expect_value('View training 602 never expires', NULL,
        q'[SELECT TO_CHAR(expire_date) FROM certificate_expiry_view
            WHERE researcher_id = 401 AND training_id = 602]');
    expect_value('View version 2 is the latest of 401 for training 601', '2',
        q'[SELECT TO_CHAR(version) FROM certificate_expiry_view
            WHERE researcher_id = 401 AND training_id = 601 AND is_latest = 'Y']');
    expect_value('View maintenance 905 blocks its unit', 'Y',
        q'[SELECT blocks_unit FROM maintenance_status_view WHERE maintenance_id = 905]');
    expect_value('View usage log 801 lasted 105 minutes', '105',
        q'[SELECT TO_CHAR(usage_minutes) FROM usage_duration_view WHERE log_id = 801]');

    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE(v_pass || ' passed, ' || v_fail || ' failed');
    ROLLBACK;
END;
/
