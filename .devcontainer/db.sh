#!/usr/bin/env bash
# Oracle Database for this codespace. Type "db" to see the commands.
#
# The database runs in a Docker container inside the codespace. Its password is
# random, is created at the first start and never leaves the container.
set -uo pipefail

IMAGE="gvenzl/oracle-free:slim-faststart"
NAME="oracle-lab"
SCHEMA="labdb"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$HERE")"
RESULTS="$ROOT/db_results.txt"

usage() {
  cat <<TXT
db all               reset, run every file (00 to 08) and show the test result
db load              reset, then load tables, views, triggers, data and roles (00 to 05)
db run FILE...       run one or more files, for example: db run 04_data.sql
db reset             drop the project's tables, views and roles
db sql               open an SQL prompt (type EXIT to leave)
db start | db stop   start or stop the database
db wipe              delete the whole database and create an empty one
TXT
}

die() { echo "ERROR: $*" >&2; exit 1; }

# The SQL folder is the one that holds run_all.sql and 08_tests.sql
sql_dir() {
  local f
  while IFS= read -r f; do
    if [ -f "$(dirname "$f")/08_tests.sql" ]; then dirname "$f"; return 0; fi
  done < <(find "$ROOT" -name run_all.sql -not -path '*/.git/*' | sort)
  return 1
}

running() { [ "$(docker inspect -f '{{.State.Running}}' "$NAME" 2>/dev/null)" = "true" ]; }

ready() { docker exec "$NAME" healthcheck.sh >/dev/null 2>&1; }

# Creates the project user once. It may create roles, which 05_roles.sql needs.
create_schema() {
  docker exec -i "$NAME" bash -c 'sqlplus -s -L / as sysdba' >/tmp/db_setup.log 2>&1 <<SQL
WHENEVER SQLERROR EXIT FAILURE
ALTER SESSION SET CONTAINER = FREEPDB1;
DECLARE
    v_exists NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_exists FROM dba_users WHERE username = UPPER('$SCHEMA');
    IF v_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE USER $SCHEMA IDENTIFIED BY "$(docker exec "$NAME" printenv ORACLE_PASSWORD)" QUOTA UNLIMITED ON users';
    END IF;
END;
/
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE TRIGGER, CREATE PROCEDURE, CREATE SEQUENCE, CREATE ROLE TO $SCHEMA;
EXIT
SQL
}

start() {
  local i
  # Docker itself needs a few seconds after the codespace opens
  for i in $(seq 1 30); do docker info >/dev/null 2>&1 && break; sleep 2; done
  docker info >/dev/null 2>&1 || die "Docker is not running. Reload the page and try again."
  if running && ready; then return 0; fi

  if docker inspect "$NAME" >/dev/null 2>&1; then
    docker start "$NAME" >/dev/null || die "the database container could not start"
  else
    echo "First start: downloading Oracle (about 1.3 GB). This takes a few minutes."
    docker run -d --name "$NAME" -e ORACLE_PASSWORD="Lab_$(openssl rand -hex 8)" "$IMAGE" >/dev/null \
      || die "the database container could not be created"
  fi

  echo "Waiting for the database..."
  for i in $(seq 1 120); do
    if ready; then
      create_schema || { cat /tmp/db_setup.log >&2; die "the project user could not be created"; }
      echo "The database is ready. Type: db all"
      return 0
    fi
    running || { docker logs --tail 20 "$NAME" >&2; die "the database stopped while starting"; }
    sleep 5
  done
  die "the database was not ready after 10 minutes. See: docker logs $NAME"
}

# Copies the current SQL files into the container (with Linux line endings)
copy_files() {
  local dir tmp f
  dir="$(sql_dir)" || die "no folder with run_all.sql and 08_tests.sql was found in this repo"
  echo "Using the files in: ${dir#"$ROOT"/}"
  tmp="$(mktemp -d)"
  mkdir "$tmp/g2sql"
  for f in "$dir"/*.sql; do tr -d '\r' < "$f" > "$tmp/g2sql/$(basename "$f")"; done
  chmod -R a+rX "$tmp"
  docker exec -u 0 "$NAME" rm -rf /tmp/g2sql
  docker cp "$tmp/g2sql" "$NAME:/tmp/g2sql" >/dev/null || die "the SQL files could not be copied"
  rm -rf "$tmp"
}

sqlplus_in_container() { # extra docker flags come first, then "--", then sqlplus flags
  local flags=()
  while [ "$1" != "--" ]; do flags+=("$1"); shift; done
  shift
  docker exec "${flags[@]}" -w /tmp/g2sql -e NLS_LANG=AMERICAN_AMERICA.AL32UTF8 "$NAME" \
    bash -c "sqlplus $* $SCHEMA/\$ORACLE_PASSWORD@//localhost/FREEPDB1"
}

run_files() {
  local f script="" errors tests
  start; copy_files
  for f in "$@"; do
    f="$(basename "$f")"
    docker exec "$NAME" test -f "/tmp/g2sql/$f" || die "there is no file called $f"
    script+="PROMPT"$'\n'"PROMPT ===== $f ====="$'\n'"@$f"$'\n'
  done

  sqlplus_in_container -i -- -s -L <<SQL | tee "$RESULTS"
SET DEFINE OFF
SET SQLBLANKLINES ON
SET PAGESIZE 100
SET LINESIZE 160
SET TRIMOUT ON
$script
EXIT
SQL

  errors="$(grep -c -E '^(ORA-|SP2-|PLS-|Warning: .*compilation errors)' "$RESULTS")"
  tests="$(grep -E '^[0-9]+ passed, [0-9]+ failed' "$RESULTS" | tail -1)"
  echo
  echo "==================== SUMMARY ===================="
  echo "Error lines: $errors"
  [ -n "$tests" ] && echo "Tests:       $tests"
  echo "Full output: db_results.txt"
  if [ "$errors" -gt 0 ] || grep -q '^FAIL ' "$RESULTS"; then
    echo "First problems:"
    grep -n -E '^(ORA-|SP2-|PLS-|Warning: .*compilation errors|FAIL )' "$RESULTS" | head -10
    return 1
  fi
}

case "${1:-help}" in
  install)
    printf '#!/usr/bin/env bash\nexec bash "%s/db.sh" "$@"\n' "$HERE" | sudo tee /usr/local/bin/db >/dev/null
    sudo chmod +x /usr/local/bin/db
    # Keep the result file out of commits
    if [ -d "$ROOT/.git" ] && ! grep -qx 'db_results.txt' "$ROOT/.git/info/exclude" 2>/dev/null; then
      mkdir -p "$ROOT/.git/info"; echo 'db_results.txt' >> "$ROOT/.git/info/exclude"
    fi
    ;;
  start) start ;;
  stop)  docker stop "$NAME" ;;
  all)   run_files 00_reset.sql 01_tables.sql 02_views.sql 03_triggers.sql 04_data.sql \
                   05_roles.sql 06_queries.sql 07_checks.sql 08_tests.sql ;;
  load)  run_files 00_reset.sql 01_tables.sql 02_views.sql 03_triggers.sql 04_data.sql 05_roles.sql ;;
  reset) run_files 00_reset.sql ;;
  run)   shift; [ $# -gt 0 ] || die "name a file, for example: db run 04_data.sql"; run_files "$@" ;;
  sql)   start; copy_files; sqlplus_in_container -it -- -L ;;
  wipe)  docker rm -fv "$NAME" >/dev/null 2>&1; start ;;
  *)     usage ;;
esac
