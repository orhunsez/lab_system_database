# lab_system_database

CENG 315 Group 2 – University Research Lab Equipment & Reservation System (Oracle). The files follow the final design report.

## Running

Connect as the schema owner and run `run_all.sql` from the `G2_SQL_Project` folder, or run the files one by one in number order. In SQL Developer or its VS Code extension use **Run Script** (F5), not Run Statement. The schema owner needs the CREATE ROLE privilege for `05_roles.sql`.

| File | Content |
|---|---|
| `00_reset.sql` | Drops all roles, views and tables, so the scripts can run again. "Does not exist" errors on the first run are normal |
| `01_tables.sql` | 13 tables with keys and CHECK constraints (Sections 3, 4, 7) |
| `02_views.sql` | The four views of Section 7.1 |
| `03_triggers.sql` | 16 triggers for the rules that constraints cannot express |
| `04_data.sql` | Sample data, relative to SYSDATE |
| `05_roles.sql` | Five roles with their privileges (Section 2, BR22) |
| `06_queries.sql` | Eight queries: usage, reservation counts, joins, maintenance and open sessions |
| `07_checks.sql` | Object, privilege and row-count checks with expected results |
| `08_tests.sql` | Rule checks: statements that must fail with the code written above them, and short scenarios for usage logs and automatic cancellation. Not part of `run_all.sql`; run one statement at a time soon after `04_data.sql` |

## Where each business rule is enforced

| Rule | Constraint | Trigger (error code) |
|---|---|---|
| BR1, BR2, BR3, BR6, BR14, BR18, BR23 | PK, UNIQUE, NOT NULL, FK, CHECK | – |
| BR4 | PK, FK | T12 (-20021); first member: application transaction, query 10 in `07_checks.sql` |
| BR5 | FK, NOT NULL | T3 (-20004) |
| BR7 | PK, CHECK | T13 (-20022) |
| BR8 | CHECK | T1 (-20001) |
| BR9 | – | T5 (-20008) |
| BR10 | CHECK | T4 (-20005, -20006) |
| BR11 | – | T9 (-20015) |
| BR12 | CHECK, DEFAULT | T6 (-20009 to -20012, -20018, -20026), T11 (-20020), `reservation_view` |
| BR13 | CHECK | T4 (-20007) |
| BR15 | CHECK | T8 (-20013, -20027, -20028) |
| BR16 | – | T2 (-20023), T7, T8 (-20014), T9 (-20016), T14 |
| BR17 | FK, UNIQUE, NOT NULL | T2 (-20002, -20003, -20024, -20025), grants in `05_roles.sql` |
| BR19 | – | derived in `usage_duration_view` |
| BR20 | – | T3, T4, T5, T9 also run when the related columns change |
| BR21 | FK without CASCADE | T10 (-20017) |
| BR22 | – | T11 (-20019), equipment row lock in T4, T8 and T9, grants in `05_roles.sql` |
