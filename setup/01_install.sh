#!/bin/bash
# Oracle Free first-setup hook. Keep changes local if Oracle sources this file.
(
    set -eu
    umask 077
    data=/opt/oracle/oradata
    scripts=/opt/c315
    if [ -e "$data/.c315-ready" ]; then
        echo "CENG315 already initialized."
        exit 0
    fi
    for script in 01_tables 02_seed_data 03_views 04_triggers 05_roles 06_queries 07_tests; do
        if [ ! -s "$scripts/$script.sql" ] || [ ! -f "$scripts/$script.sql" ]; then
            echo "Missing or empty file: $script.sql" >&2
            exit 1
        fi
    done
    if [ -e "$data/.c315-password" ]; then
        echo "Incomplete installation. Inspect the database before retrying." >&2
        exit 1
    fi
    set +x
    pw="C3x$(od -An -N12 -tx1 /dev/urandom | tr -d '[:space:]')"
    [ "${#pw}" -eq 27 ] || exit 1
    printf '%s\n' "$pw" > "$data/.c315-password"
    cd "$scripts"
    echo "CENG315 creating project schema in FREEPDB1"
    sqlplus -s -L / as sysdba <<SQL
SET ECHO OFF VERIFY OFF
WHENEVER OSERROR EXIT FAILURE ROLLBACK
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
ALTER SESSION SET CONTAINER = FREEPDB1;
CREATE USER CENG315 IDENTIFIED BY "$pw" DEFAULT TABLESPACE USERS QUOTA 100M ON USERS;
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE PROCEDURE, CREATE TRIGGER, CREATE ROLE TO CENG315;
EXIT SUCCESS
SQL
    # Use a separate process so a failed app login cannot run scripts as SYS.
    log=$(mktemp)
    trap 'rm -f "$log"' EXIT
    if ! sqlplus -s -L /nolog > "$log" 2>&1 <<SQL
SET ECHO OFF VERIFY OFF
WHENEVER OSERROR EXIT FAILURE ROLLBACK
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
CONNECT CENG315/$pw@FREEPDB1
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET PAGESIZE 100
SET LINESIZE 250
@01_tables.sql
@02_seed_data.sql
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
@03_views.sql
@04_triggers.sql
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
@05_roles.sql
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
@06_queries.sql
@07_tests.sql
PROMPT C315_END
EXIT SUCCESS
SQL
    then
        sed "s/$pw/[hidden]/g" "$log" | tail -60
        echo "CENG315 setup failed." >&2
        exit 1
    fi
    if grep -Eq '^[[:space:]]*(SP2-|ORA-|PLS-|FAIL )' "$log" ||
       ! grep -Eq '^TOTAL +49 +PASS +49 +FAIL +0[[:space:]]*$' "$log" ||
       ! grep -q '^C315_END' "$log"; then
        sed "s/$pw/[hidden]/g" "$log" | grep -E 'SP2-|ORA-|PLS-|FAIL|TOTAL|C315_END' || true
        echo "CENG315 installation incomplete. Check SQL files and logs." >&2
        exit 1
    fi
    grep '^TOTAL ' "$log"
    touch "$data/.c315-ready"
    echo "CENG315 READY"
)
