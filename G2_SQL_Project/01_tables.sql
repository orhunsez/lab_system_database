-- =====================================================
-- CENG315 G2 - 01_tables.sql  (entity and relationship tables)
-- University Research Lab Equipment & Reservation System
-- =====================================================

-- 1. DEPARTMENT
CREATE TABLE department (
    department_id   NUMBER,
    department_name VARCHAR2(100) NOT NULL,
    CONSTRAINT pk_department      PRIMARY KEY (department_id),
    CONSTRAINT uq_department_name UNIQUE (department_name)
);

-- 2. LAB
CREATE TABLE lab (
    lab_id        NUMBER,
    lab_name      VARCHAR2(50)  NOT NULL,
    building      VARCHAR2(100) NOT NULL,
    room_no       VARCHAR2(10),
    department_id NUMBER,
    phone         VARCHAR2(20),
    CONSTRAINT pk_lab            PRIMARY KEY (lab_id),
    CONSTRAINT uq_lab_name       UNIQUE (lab_name),
    CONSTRAINT fk_lab_department FOREIGN KEY (department_id)
        REFERENCES department (department_id)
);

-- 3. EQUIPMENT_TYPE
CREATE TABLE equipment_type (
    type_id     NUMBER,
    type_name   VARCHAR2(100) NOT NULL,
    description VARCHAR2(300),
    CONSTRAINT pk_equipment_type      PRIMARY KEY (type_id),
    CONSTRAINT uq_equipment_type_name UNIQUE (type_name)
);

-- 4. EQUIPMENT
CREATE TABLE equipment (
    equipment_id NUMBER,
    serial_no    VARCHAR2(50) NOT NULL,
    status       VARCHAR2(50) NOT NULL,
    type_id      NUMBER       NOT NULL,
    lab_id       NUMBER       NOT NULL,
    CONSTRAINT pk_equipment        PRIMARY KEY (equipment_id),
    CONSTRAINT uq_equipment_serial UNIQUE (serial_no),
    CONSTRAINT ck_equipment_status CHECK (status IN ('OPERATIONAL', 'OUT_OF_SERVICE', 'RETIRED')),
    CONSTRAINT fk_equipment_type   FOREIGN KEY (type_id) REFERENCES equipment_type (type_id),
    CONSTRAINT fk_equipment_lab    FOREIGN KEY (lab_id)  REFERENCES lab (lab_id)
);

-- 5. RESEARCHER
CREATE TABLE researcher (
    researcher_id NUMBER,
    first_name    VARCHAR2(50)  NOT NULL,
    last_name     VARCHAR2(50)  NOT NULL,
    email         VARCHAR2(100) NOT NULL,
    title         VARCHAR2(100),
    department_id NUMBER,
    CONSTRAINT pk_researcher            PRIMARY KEY (researcher_id),
    CONSTRAINT uq_researcher_email      UNIQUE (email),
    CONSTRAINT ck_researcher_title      CHECK (title IN ('UNDERGRADUATE', 'MSC_STUDENT', 'PHD_STUDENT',
                                                         'RESEARCH_ASSISTANT', 'LECTURER', 'ASSISTANT_PROFESSOR',
                                                         'ASSOCIATE_PROFESSOR', 'PROFESSOR')),
    CONSTRAINT fk_researcher_department FOREIGN KEY (department_id) REFERENCES department (department_id)
);

-- 6. PROJECT
CREATE TABLE project (
    project_id    NUMBER,
    project_title VARCHAR2(200) NOT NULL,
    start_date    DATE          NOT NULL,
    finish_date   DATE,
    CONSTRAINT pk_project       PRIMARY KEY (project_id),
    CONSTRAINT ck_project_dates CHECK (finish_date > start_date)
);

-- 7. TRAINING
CREATE TABLE training (
    training_id     NUMBER,
    training_name   VARCHAR2(50) NOT NULL,
    description     VARCHAR2(500),
    validity_months NUMBER,
    CONSTRAINT pk_training          PRIMARY KEY (training_id),
    CONSTRAINT uq_training_name     UNIQUE (training_name),
    CONSTRAINT ck_training_validity CHECK (validity_months > 0 AND validity_months = TRUNC(validity_months))
);

-- 8. RESERVATION
CREATE TABLE reservation (
    reservation_id NUMBER,
    researcher_id  NUMBER       NOT NULL,
    project_id     NUMBER       NOT NULL,
    equipment_id   NUMBER       NOT NULL,
    planned_start  DATE         NOT NULL,
    planned_end    DATE         NOT NULL,
    status         VARCHAR2(20) DEFAULT 'PENDING' NOT NULL,
    created_at     DATE         NOT NULL,
    CONSTRAINT pk_reservation            PRIMARY KEY (reservation_id),
    CONSTRAINT fk_reservation_researcher FOREIGN KEY (researcher_id) REFERENCES researcher (researcher_id),
    CONSTRAINT fk_reservation_project    FOREIGN KEY (project_id)    REFERENCES project (project_id),
    CONSTRAINT fk_reservation_equipment  FOREIGN KEY (equipment_id)  REFERENCES equipment (equipment_id),
    CONSTRAINT ck_reservation_period     CHECK (planned_end > planned_start),
    CONSTRAINT ck_reservation_status     CHECK (status IN ('PENDING', 'CANCELLED', 'NO_SHOW'))
);

-- 9. USAGE_LOG
CREATE TABLE usage_log (
    log_id         NUMBER,
    reservation_id NUMBER NOT NULL,
    actual_start   DATE   NOT NULL,
    actual_end     DATE,
    CONSTRAINT pk_usage_log             PRIMARY KEY (log_id),
    CONSTRAINT uq_usage_log_reservation UNIQUE (reservation_id),
    CONSTRAINT fk_usage_log_reservation FOREIGN KEY (reservation_id) REFERENCES reservation (reservation_id),
    CONSTRAINT ck_usage_log_period      CHECK (actual_end IS NULL OR actual_end > actual_start)
);

-- 10. MAINTENANCE
CREATE TABLE maintenance (
    maintenance_id   NUMBER,
    equipment_id     NUMBER       NOT NULL,
    maintenance_type VARCHAR2(30) NOT NULL,
    planned_start    DATE         NOT NULL,
    planned_end      DATE         NOT NULL,
    actual_start     DATE,
    actual_end       DATE,
    status           VARCHAR2(20) DEFAULT 'SCHEDULED' NOT NULL,
    description      VARCHAR2(200),
    CONSTRAINT pk_maintenance              PRIMARY KEY (maintenance_id),
    CONSTRAINT fk_maintenance_equipment    FOREIGN KEY (equipment_id) REFERENCES equipment (equipment_id),
    CONSTRAINT ck_maintenance_type         CHECK (maintenance_type IN ('ROUTINE', 'REPAIR', 'CALIBRATION', 'INSPECTION')),
    CONSTRAINT ck_maintenance_status       CHECK (status IN ('SCHEDULED', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED')),
    CONSTRAINT ck_maintenance_planned      CHECK (planned_end > planned_start),
    CONSTRAINT ck_maintenance_actual_start CHECK (actual_start < planned_end),
    CONSTRAINT ck_maintenance_actual_end   CHECK (actual_end > actual_start),
    CONSTRAINT ck_maintenance_in_progress  CHECK (status <> 'IN_PROGRESS' OR actual_start IS NOT NULL),
    CONSTRAINT ck_maintenance_completed    CHECK (status <> 'COMPLETED' OR (actual_start IS NOT NULL AND actual_end IS NOT NULL))
);


-- RELATIONSHIP SETS

-- 11. TYPE_REQUIREMENT  (EQUIPMENT_TYPE <-> TRAINING, requires)   (M:N)
CREATE TABLE type_requirement (
    type_id     NUMBER NOT NULL,
    training_id NUMBER NOT NULL,
    CONSTRAINT pk_type_requirement          PRIMARY KEY (type_id, training_id),
    CONSTRAINT fk_type_requirement_type     FOREIGN KEY (type_id)     REFERENCES equipment_type (type_id),
    CONSTRAINT fk_type_requirement_training FOREIGN KEY (training_id) REFERENCES training (training_id)
);

-- 12. TRAINING_RECORD (TRAINING <-> RESEARCHER, completes)  (M:N)
CREATE TABLE training_record (
    researcher_id NUMBER NOT NULL,
    training_id   NUMBER NOT NULL,
    version       NUMBER NOT NULL,
    complete_date DATE   NOT NULL,
    CONSTRAINT pk_training_record          PRIMARY KEY (researcher_id, training_id, version),
    CONSTRAINT fk_training_record_researcher FOREIGN KEY (researcher_id) REFERENCES researcher (researcher_id),
    CONSTRAINT fk_training_record_training   FOREIGN KEY (training_id)   REFERENCES training (training_id),
    CONSTRAINT ck_training_record_version  CHECK (version > 0 AND version = TRUNC(version))
);

-- 13. PROJECT_RECORD (RESEARCHER <-> PROJECT, works on)  (M:N)
CREATE TABLE project_record (
    researcher_id NUMBER NOT NULL,
    project_id    NUMBER NOT NULL,
    CONSTRAINT pk_project_record            PRIMARY KEY (researcher_id, project_id),
    CONSTRAINT fk_project_record_researcher FOREIGN KEY (researcher_id) REFERENCES researcher (researcher_id),
    CONSTRAINT fk_project_record_project    FOREIGN KEY (project_id)    REFERENCES project (project_id)
);
