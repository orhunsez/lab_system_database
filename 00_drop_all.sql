-- CENG 315 | Group 2 | Oracle SQL Developer (Run Script / F5) or SQLcl
-- Use a fresh connection as the dedicated project owner in the project PDB.
-- 0 (default) shows the plan only. 1 removes schema objects and data.
-- 2 also removes the five PDB roles, including assignments to other users.
-- Choose 2 only for roles dedicated to this installation and managed by you.
-- With 1, retain the existing roles and skip their CREATE lines in 05_roles.
-- Oracle DDL commits implicitly. A failed reset can be partial. Back up first.
-- Fixed names only. No wildcard drops, DROP USER, PURGE or CASCADE CONSTRAINTS.
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT FAILURE ROLLBACK

SELECT SYS_CONTEXT('USERENV','CON_NAME') AS container_name,
       SYS_CONTEXT('USERENV','SESSION_USER') AS connected_user,
       SYS_CONTEXT('USERENV','CURRENT_SCHEMA') AS target_schema
FROM dual;

ACCEPT c315_mode NUMBER DEFAULT 0 PROMPT '0 preview (default), 1 drop project objects, 2 drop objects and dedicated roles: '

DECLARE
    mode_id CONSTANT NUMBER := &c315_mode;
    dropped PLS_INTEGER := 0;
    skipped PLS_INTEGER := 0;

    PROCEDURE remove_object(kind VARCHAR2, obj VARCHAR2) IS
        stmt VARCHAR2(200) := 'DROP ' || kind || ' ' || obj;
        present_count NUMBER;
    BEGIN
        IF kind = 'ROLE' THEN
            IF mode_id = 1 THEN
                DBMS_OUTPUT.PUT_LINE('KEEP ROLE ' || obj);
                RETURN;
            END IF;
            IF mode_id = 0 THEN
                DBMS_OUTPUT.PUT_LINE('MODE 2 ONLY  ' || stmt);
                RETURN;
            END IF;
        ELSE
            SELECT COUNT(*) INTO present_count FROM USER_OBJECTS
            WHERE object_type = kind AND object_name = obj;
            IF present_count = 0 THEN
                skipped := skipped + 1;
                DBMS_OUTPUT.PUT_LINE('ABSENT  ' || kind || ' ' || obj);
                RETURN;
            END IF;
        END IF;
        IF mode_id = 0 THEN
            DBMS_OUTPUT.PUT_LINE('PREVIEW  ' || stmt);
            RETURN;
        END IF;
        EXECUTE IMMEDIATE stmt;
        dropped := dropped + 1;
        DBMS_OUTPUT.PUT_LINE('DONE  ' || stmt);
    EXCEPTION
        WHEN OTHERS THEN
            IF kind = 'ROLE' AND SQLCODE = -1919 THEN
                skipped := skipped + 1;
                DBMS_OUTPUT.PUT_LINE('ABSENT  ROLE ' || obj);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAILED  ' || stmt || '  ' || SQLERRM);
                RAISE;
            END IF;
    END;
BEGIN
    IF mode_id IS NULL OR mode_id NOT IN (0,1,2) THEN
        RAISE_APPLICATION_ERROR(-20800, 'Choose 0, 1 or 2.');
    END IF;
    IF SYS_CONTEXT('USERENV','CURRENT_SCHEMA') <> SYS_CONTEXT('USERENV','SESSION_USER')
       OR SYS_CONTEXT('USERENV','SESSION_USER') IN ('SYS','SYSTEM')
       OR SYS_CONTEXT('USERENV','CON_NAME') = 'CDB$ROOT' THEN
        RAISE_APPLICATION_ERROR(-20801, 'Connect as the project owner in the project database.');
    END IF;

    -- 05. Remove interfaces before their source views and tables.
    remove_object('VIEW', 'MY_USAGE_V');
    remove_object('VIEW', 'MY_RESERVATIONS_V');
    remove_object('VIEW', 'MY_CERTIFICATES_V');
    remove_object('VIEW', 'MY_PROJECTS_V');
    remove_object('VIEW', 'MAINTENANCE_BOOKINGS_V');
    remove_object('VIEW', 'EQUIPMENT_BUSY_V');
    remove_object('VIEW', 'TRAINING_ROSTER_V');
    remove_object('PACKAGE', 'RESEARCHER_BOOKING');

    -- 04. Drop triggers before the attendance package and certificate view.
    remove_object('TRIGGER', 'TRG_EQUIPMENT_UNAVAILABLE');
    remove_object('TRIGGER', 'TRG_USAGE_OVERLAP');
    remove_object('TRIGGER', 'TRG_USAGE_RULES');
    remove_object('TRIGGER', 'TRG_MAINTENANCE_RULES');
    remove_object('TRIGGER', 'TRG_RESERVATION_OVERLAP');
    remove_object('TRIGGER', 'TRG_RESERVATION_RULES');
    remove_object('TRIGGER', 'TRG_TRAINING_ORDER');
    remove_object('TRIGGER', 'TRG_TRAINING_DATES');
    remove_object('TRIGGER', 'TRG_PROJECT_MEMBERS');
    -- DROP PACKAGE removes the specification and body together.
    remove_object('PACKAGE', 'LAB_ATTENDANCE');
    remove_object('PROCEDURE', 'CREATE_PROJECT_WITH_MEMBER');

    -- 03. Shared reporting views.
    remove_object('VIEW', 'USAGE_DURATION_VIEW');
    remove_object('VIEW', 'MAINTENANCE_STATUS_VIEW');
    remove_object('VIEW', 'RESERVATION_VIEW');
    remove_object('VIEW', 'CERTIFICATE_EXPIRY_VIEW');

    -- 01. Children first. Dropping the tables also removes the seed rows.
    remove_object('TABLE', 'USAGE_LOG');
    remove_object('TABLE', 'RESERVATION');
    remove_object('TABLE', 'MAINTENANCE');
    remove_object('TABLE', 'TYPE_REQUIREMENT');
    remove_object('TABLE', 'TRAINING_RECORD');
    remove_object('TABLE', 'PROJECT_RECORD');
    remove_object('TABLE', 'TRAINING');
    remove_object('TABLE', 'PROJECT');
    remove_object('TABLE', 'RESEARCHER');
    remove_object('TABLE', 'EQUIPMENT');
    remove_object('TABLE', 'EQUIPMENT_TYPE');
    remove_object('TABLE', 'LAB');
    remove_object('TABLE', 'DEPARTMENT');

    -- 05. Optional PDB-wide cleanup. Requires ADMIN OPTION or DROP ANY ROLE.
    remove_object('ROLE', 'C315_MAINTENANCE_STAFF');
    remove_object('ROLE', 'C315_TRAINING_STAFF');
    remove_object('ROLE', 'C315_LAB_STAFF');
    remove_object('ROLE', 'C315_RESEARCHER');
    remove_object('ROLE', 'C315_PROJECT_DBA');

    DBMS_OUTPUT.PUT_LINE('Mode ' || mode_id || ' | dropped ' || dropped ||
                         ' | already absent ' || skipped);
END;
/
UNDEFINE c315_mode
SET VERIFY ON
WHENEVER SQLERROR CONTINUE NONE
