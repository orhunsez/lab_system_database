CENG 315 | Information Management | Group 2
University Research Lab Equipment and Reservation System

Group members
  Abidin Zengin
  Orhun Sezgin
  Emir Kağan Yiğit
  Umut Saraç
  Doğan Şengül

Tested environment
  Database    Oracle AI Database 26ai Free, version 23.26.4.0.0
  Client      SQL*Plus 23.26.4.0.0
  Host        Fedora 44 (x86_64), Podman 5.8.9
  Service     FREEPDB1
  Schema      CENG315

First installation
  Use a fresh, dedicated project schema in the target PDB. The owner needs
  CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE TRIGGER, CREATE PROCEDURE,
  CREATE ROLE and a quota on the default tablespace. Use the project owner
  for all scripts. The five C315_ role names must be available. If the DBA
  has already created these project roles, skip the five CREATE ROLE lines
  in 05_roles.sql and run the remaining statements as the owner.

  In SQL*Plus, verify the account and PDB. Allow blank lines in SQL.
    SHOW USER
    SHOW CON_NAME
    SET SQLBLANKLINES ON
    SET SERVEROUTPUT ON SIZE UNLIMITED

  Run the scripts below in order from the directory containing the files.
  For the tested container, replace @ with @/tmp/ceng315/ on each line.
  Skip 00_drop_all.sql for a fresh installation. Check for errors after
  each script. Load historical records before installing the triggers.

    @01_tables.sql
    @02_seed_data.sql
    @03_views.sql
    @04_triggers.sql
    @05_roles.sql
    @06_queries.sql
    @07_tests.sql

  01 creates the 13 tables with named integrity constraints.
  02 inserts 72 rows and commits them. Run it once on empty tables.
  03 defines four reporting views.
  04 installs nine triggers, a procedure and the attendance package.
  05 defines five roles, seven access views and the booking package.
  06 runs eight reports without modifying data.
  07 checks business rules and direct grants using temporary changes
     and savepoints. Run it as the owner with the original seed data.

Access and reporting
  University accounts and role assignments are managed separately.
  Researcher logins must match RESEARCHER.email exactly. Researchers use
  RESEARCHER_BOOKING to book or cancel their own reservations. Cancellation
  through this package requires an unlogged PENDING booking before its end.
  After the slot ends, an unlogged PENDING booking displays AWAITING_LOG.
  Lab staff may record usage or call LAB_ATTENDANCE.MARK_NO_SHOW.
  A late usage log takes precedence over NO_SHOW in RESERVATION_VIEW.
  Open sessions contribute to session counts. Only closed sessions contribute
  to completed minutes. Time-sensitive results change with the database clock.

Validation on 23 December 2026
  Oracle reported 13 tables and 72 seed rows. All four reporting views
  returned the expected results. No invalid schema objects were reported
  after role setup. The eight reports returned 5, 6, 5, 4, 6, 5, 2 and 1
  rows respectively. Four closed sessions accounted for 420 minutes.
  The owner test suite reported TOTAL 49  PASS 49  FAIL 0.
  The LAB definition was corrected during setup and missing tables were
  created separately. A clean reinstall of the final scripts, real role
  logins and concurrent booking attempts remain untested.

Optional reset
  Run @00_drop_all.sql in a fresh owner session. Review the target PDB and
  schema first. Back up any data you need. Oracle DDL commits implicitly.
  Mode 0 (default) previews the plan. The tested preview listed 36 schema
  objects and five optional roles. It dropped nothing.
  Mode 1 removes project schema objects and data while keeping roles.
  Skip the CREATE ROLE statements when reinstalling with retained roles.
  Mode 2 also removes the five project roles and their assignments.
  Use only for dedicated roles with authority to remove them.
  Modes 1 and 2 were not executed during validation.
