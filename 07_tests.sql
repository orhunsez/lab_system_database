-- CENG 315 | Group 2 | Oracle PL/SQL | Section 6.2 regression tests
-- Run as the project owner in a fresh test session after 01-05, using
-- unchanged 02_seed_data.sql. SQL Developer: Run Script (F5) or SQLcl.
-- The tests use temporary IDs 9801-9899. No DDL, COMMIT or role changes.
-- A PASS requires the expected SQLCODE or the expected query result.
-- Each test restores its changes. ORA-20799 means one or more failed.
-- BR22 checks direct grants only. Real user and concurrent session tests
-- require separate accounts and connections.
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

DECLARE
    passed PLS_INTEGER := 0;
    failed PLS_INTEGER := 0;

    PROCEDURE report(p_name VARCHAR2, p_ok BOOLEAN, p_detail VARCHAR2) IS
    BEGIN
        IF p_ok THEN
            passed := passed + 1;
            DBMS_OUTPUT.PUT_LINE('PASS  ' || p_name);
        ELSE
            failed := failed + 1;
            DBMS_OUTPUT.PUT_LINE('FAIL  ' || p_name || '  ' || p_detail);
        END IF;
    END;

    -- Negative cases use exact error codes. Positive DML must affect one row.
    PROCEDURE attempt(p_name VARCHAR2, p_code NUMBER, p_sql VARCHAR2) IS
        actual_code NUMBER := 0;
        detail VARCHAR2(2000) := 'statement succeeded';
        affected NUMBER;
    BEGIN
        SAVEPOINT c315_case;
        BEGIN
            EXECUTE IMMEDIATE p_sql;
            affected := SQL%ROWCOUNT;
            detail := 'statement succeeded, rows=' || affected;
        EXCEPTION
            WHEN OTHERS THEN
                actual_code := SQLCODE;
                detail := SQLERRM;
        END;
        ROLLBACK TO c315_case;
        report(p_name, actual_code = p_code AND (p_code <> 0 OR affected = 1),
               'expected SQLCODE ' || p_code || ', got ' || detail);
    END;

    -- Run optional setup and check a scalar result before undoing the setup.
    PROCEDURE verify_value(p_name VARCHAR2, p_expected NUMBER, p_query VARCHAR2,
                           p_setup VARCHAR2 DEFAULT NULL) IS
        observed NUMBER;
    BEGIN
        SAVEPOINT c315_case;
        BEGIN
            IF p_setup IS NOT NULL THEN
                EXECUTE IMMEDIATE p_setup;
            END IF;
            EXECUTE IMMEDIATE p_query INTO observed;
            report(p_name, observed = p_expected,
                   'expected ' || p_expected || ', got ' || NVL(TO_CHAR(observed), 'NULL'));
        EXCEPTION
            WHEN OTHERS THEN report(p_name, FALSE, SQLERRM);
        END;
        ROLLBACK TO c315_case;
    END;
BEGIN
    SAVEPOINT c315_suite;
    -- BR1-BR4. Keys, required references and project membership.
    attempt('BR1 duplicate department ID', -1,
        q'[INSERT INTO DEPARTMENT VALUES (10, 'Test Department')]');
    attempt('BR2 duplicate department name', -1,
        q'[INSERT INTO DEPARTMENT VALUES (9801, 'Computer Engineering')]');
    attempt('BR3 equipment without lab', -1407,
        q'[UPDATE EQUIPMENT SET lab_id = NULL WHERE equipment_id = 301]');
    attempt('BR3 unknown type', -2291,
        q'[UPDATE EQUIPMENT SET type_id = 9899 WHERE equipment_id = 301]');
    attempt('BR4 duplicate membership', -1,
        q'[INSERT INTO PROJECT_RECORD VALUES (401, 501)]');
    attempt('BR4 remove last member', -20004,
        q'[DELETE FROM PROJECT_RECORD WHERE project_id = 501 AND researcher_id = 401]');
    verify_value('BR4 project and first member', 1,
        q'[SELECT COUNT(*) FROM PROJECT_RECORD WHERE project_id = 9801 AND researcher_id = 401]',
        q'[BEGIN create_project_with_member(9801, 'Test', SYSDATE, NULL, 401); END;]');

    -- BR5-BR10. Each booking specifies created_at explicitly.
    attempt('BR5 researcher outside project', -20005,
        q'[INSERT INTO RESERVATION VALUES
           (9802,401,503,301,SYSDATE+14,SYSDATE+15,'PENDING',SYSDATE)]');
    attempt('BR6 duplicate training requirement', -1,
        q'[INSERT INTO TYPE_REQUIREMENT VALUES (201,601)]');
    attempt('BR7 non-integer version', -2290,
        q'[INSERT INTO TRAINING_RECORD VALUES (401,601,2.5,SYSDATE)]');
    attempt('BR7 new version predates previous one', -20007,
        q'[INSERT INTO TRAINING_RECORD
           SELECT 401,601,3,complete_date-1 FROM TRAINING_RECORD
           WHERE researcher_id=401 AND training_id=601 AND version=2]');
    attempt('BR8 future completion', -20008,
        q'[INSERT INTO TRAINING_RECORD VALUES (401,601,3,SYSDATE+1)]');
    attempt('BR8 nonpositive validity', -2290,
        q'[UPDATE TRAINING SET validity_months=0 WHERE training_id=601]');
    verify_value('BR8 permanent certificate', 1,
        q'[SELECT COUNT(*) FROM certificate_expiry_view
           WHERE researcher_id=401 AND training_id=602 AND expire_date IS NULL]');
    attempt('BR9 missing training', -20009,
        q'[INSERT INTO RESERVATION VALUES
           (9802,402,502,301,SYSDATE+14,SYSDATE+15,'PENDING',SYSDATE)]');
    attempt('BR9 expired certificate', -20009,
        q'[BEGIN
             UPDATE TRAINING SET validity_months=1 WHERE training_id=601;
             INSERT INTO RESERVATION VALUES
               (9802,401,501,301,SYSDATE+14,SYSDATE+15,'PENDING',SYSDATE);
           END;]');
    attempt('BR10 past start', -20010,
        q'[INSERT INTO RESERVATION VALUES
           (9802,401,501,301,SYSDATE-1,SYSDATE+1,'PENDING',SYSDATE)]');
    attempt('BR10 zero-length interval', -2290,
        q'[INSERT INTO RESERVATION VALUES
           (9802,401,501,301,SYSDATE+14,SYSDATE+14,'PENDING',SYSDATE)]');
    attempt('BR10 beyond project finish', -20100,
        q'[INSERT INTO RESERVATION VALUES
           (9802,401,501,301,SYSDATE+200,SYSDATE+201,'PENDING',SYSDATE)]');

    -- Stable future booking and maintenance window, independent of seed hour.
    INSERT INTO RESERVATION VALUES
        (9810,401,501,301,TRUNC(SYSDATE)+20,TRUNC(SYSDATE)+21,'PENDING',SYSDATE);
    INSERT INTO MAINTENANCE (maintenance_id,equipment_id,maintenance_type,planned_start,planned_end)
    VALUES (9811,301,'ROUTINE',TRUNC(SYSDATE)+25,TRUNC(SYSDATE)+26);

    -- BR11-BR13. Test both sides of the interval boundary and state rules.
    attempt('BR11 overlapping reservations', -20011,
        q'[INSERT INTO RESERVATION
           SELECT 9812,401,501,301,planned_end-1/24,planned_end+1/24,'PENDING',SYSDATE
           FROM RESERVATION WHERE reservation_id=9810]');
    attempt('BR11 adjacent reservations allowed', 0,
        q'[INSERT INTO RESERVATION
           SELECT 9812,401,501,301,planned_end,planned_end+1/24,'PENDING',SYSDATE
           FROM RESERVATION WHERE reservation_id=9810]');
    attempt('BR12 invalid initial status', -20012,
        q'[INSERT INTO RESERVATION VALUES
           (9812,401,501,301,SYSDATE+14,SYSDATE+15,'NO_SHOW',SYSDATE)]');
    attempt('BR12 premature staff absence', -20122,
        q'[BEGIN lab_attendance.mark_no_show(9810); END;]');
    attempt('BR12 direct NO_SHOW update', -20122,
        q'[UPDATE RESERVATION SET status='NO_SHOW' WHERE reservation_id=708]');
    attempt('BR12 cancel logged reservation', -20121,
        q'[UPDATE RESERVATION SET status='CANCELLED' WHERE reservation_id=701]');
    verify_value('BR12 overdue stays awaiting staff', 1,
        q'[SELECT COUNT(*) FROM reservation_view
           WHERE reservation_id=708 AND display_status='AWAITING_LOG']');
    verify_value('BR12 staff confirms absence', 1,
        q'[SELECT COUNT(*) FROM reservation_view
           WHERE reservation_id=708 AND display_status='NO_SHOW']',
        q'[BEGIN lab_attendance.mark_no_show(708); END;]');
    verify_value('BR12 late log overrides stored NO_SHOW', 1,
        q'[SELECT COUNT(*) FROM reservation_view WHERE reservation_id=706
           AND stored_status='NO_SHOW' AND display_status='COMPLETED']',
        q'[INSERT INTO USAGE_LOG SELECT 9813,706,planned_start,planned_end
           FROM RESERVATION WHERE reservation_id=706]');
    attempt('BR13 out-of-service unit', -20013,
        q'[INSERT INTO RESERVATION VALUES
           (9812,401,501,306,SYSDATE+14,SYSDATE+15,'PENDING',SYSDATE)]');

    -- BR14-BR16. Scheduled conflicts must be rejected in both directions.
    attempt('BR14 invalid initial maintenance status', -20014,
        q'[INSERT INTO MAINTENANCE
           (maintenance_id,equipment_id,maintenance_type,planned_start,planned_end,status)
           VALUES (9814,301,'REPAIR',SYSDATE+30,SYSDATE+31,'CANCELLED')]');
    attempt('BR15 change original plan', -20015,
        q'[UPDATE MAINTENANCE SET planned_end=planned_end+1 WHERE maintenance_id=9811]');
    attempt('BR15 maintenance without actual start', -20150,
        q'[UPDATE MAINTENANCE SET status='IN_PROGRESS' WHERE maintenance_id=9811]');
    attempt('BR16 maintenance blocks reservation', -20016,
        q'[INSERT INTO RESERVATION
           SELECT 9812,401,501,301,planned_start,planned_end,'PENDING',SYSDATE
           FROM MAINTENANCE WHERE maintenance_id=9811]');
    attempt('BR16 reservation blocks maintenance', -20160,
        q'[INSERT INTO MAINTENANCE
           (maintenance_id,equipment_id,maintenance_type,planned_start,planned_end)
           SELECT 9814,301,'REPAIR',planned_start,planned_end
           FROM RESERVATION WHERE reservation_id=9810]');
    verify_value('BR16 outage cancels future slot and preserves logged slot', 2,
        q'[SELECT COUNT(*) FROM RESERVATION
           WHERE (reservation_id=9810 AND status='CANCELLED')
              OR (reservation_id=701 AND status='PENDING')]',
        q'[UPDATE EQUIPMENT SET status='OUT_OF_SERVICE' WHERE equipment_id=301]');

    -- BR17-BR21. Log integrity, derived duration and historical ownership.
    attempt('BR17 second log', -1,
        q'[INSERT INTO USAGE_LOG SELECT 9813,701,actual_start,actual_end
           FROM USAGE_LOG WHERE log_id=801]');
    attempt('BR17 log for cancelled booking', -20017,
        q'[INSERT INTO USAGE_LOG SELECT 9813,707,planned_start,planned_end
           FROM RESERVATION WHERE reservation_id=707]');
    attempt('BR17 future handover', -20018,
        q'[INSERT INTO USAGE_LOG VALUES (9813,708,SYSDATE+1,NULL)]');
    attempt('BR18 zero-length usage', -2290,
        q'[UPDATE USAGE_LOG SET actual_end=actual_start WHERE log_id=801]');
    verify_value('BR19 closed session lasts 105 minutes', 105,
        q'[SELECT ROUND(duration_minutes, 4) FROM usage_duration_view WHERE log_id=801]');
    verify_value('BR19 open session has no final duration', 1,
        q'[SELECT COUNT(*) FROM usage_duration_view WHERE log_id=805 AND duration_minutes IS NULL]');
    attempt('BR20 recheck training after equipment change', -20009,
        q'[UPDATE RESERVATION SET equipment_id=302 WHERE reservation_id=9810]');
    attempt('BR21 change researcher after usage', -20021,
        q'[UPDATE RESERVATION SET researcher_id=402 WHERE reservation_id=701]');
    attempt('BR21 remove referenced department', -2292,
        q'[DELETE FROM DEPARTMENT WHERE department_id=10]');

    -- BR22. Privilege checks in the owner's dictionary, no login switching.
    verify_value('BR22 researcher has booking API', 1,
        q'[SELECT COUNT(*) FROM USER_TAB_PRIVS_MADE
           WHERE grantee='C315_RESEARCHER' AND table_name='RESEARCHER_BOOKING'
             AND privilege='EXECUTE']');
    verify_value('BR22 researcher has no direct sensitive grants', 0,
        q'[SELECT COUNT(*) FROM (
             SELECT grantee,table_name FROM USER_TAB_PRIVS_MADE
             UNION ALL SELECT grantee,table_name FROM USER_COL_PRIVS_MADE
           ) WHERE grantee='C315_RESEARCHER' AND table_name IN
           ('RESERVATION','RESEARCHER','TRAINING_RECORD','USAGE_LOG','LAB_ATTENDANCE',
            'RESERVATION_VIEW','CERTIFICATE_EXPIRY_VIEW','USAGE_DURATION_VIEW')]');
    verify_value('BR22 lab staff can record attendance', 2,
        q'[SELECT COUNT(*) FROM USER_TAB_PRIVS_MADE WHERE grantee='C315_LAB_STAFF'
           AND ((table_name='LAB_ATTENDANCE' AND privilege='EXECUTE')
             OR (table_name='USAGE_LOG' AND privilege='INSERT'))]');
    attempt('BR23 unknown department', -2291,
        q'[UPDATE LAB SET department_id=9899 WHERE lab_id=101]');
    attempt('BR23 optional department allowed', 0,
        q'[UPDATE LAB SET department_id=NULL WHERE lab_id=101]');

    ROLLBACK TO c315_suite;
    DBMS_OUTPUT.PUT_LINE('TOTAL ' || (passed+failed) || '  PASS ' || passed || '  FAIL ' || failed);
    IF failed > 0 THEN
        RAISE_APPLICATION_ERROR(-20799, 'Regression failures. See DBMS_OUTPUT.');
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO c315_suite;
        RAISE;
END;
/
SET DEFINE ON
