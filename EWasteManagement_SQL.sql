-- ================================================================
-- E-WASTE MANAGEMENT SYSTEM  -  COMPLETE SQL (Phase 2 + 3 + 4)
-- Yogesh Chugh | Roll No. 2510992858 | Section G8
-- Database Management Systems | Chitkara University | 2026-2027
-- MySQL 8.0.16 or later (CHECK constraints are enforced from 8.0.16)
--
-- ORDER OF THIS FILE
--   Part 1 : Database + 14 tables + derived-attribute view
--   Part 2 : Sample data (loaded BEFORE the triggers on purpose)
--   Part 3 : Six business-rule triggers (Phase 2 / Phase 3)
--   Part 4 : Phase 4 stored programs (2 cursors, 2 procedures,
--            2 functions, 2 triggers)
--   Part 5 : JOIN / relationship queries and verification
--   Part 6 : Phase 4 execution commands (commented out)
--
-- Run in MySQL Workbench or the mysql client (DELIMITER is needed).
-- Run Parts 1-3 on an EMPTY database, once only.
-- ================================================================

-- WARNING: the next line deletes the whole database. Leave it commented
-- out unless you really want a clean rebuild (take a backup first).
-- DROP DATABASE IF EXISTS EWasteManagement;

CREATE DATABASE IF NOT EXISTS EWasteManagement;
USE EWasteManagement;

-- ================================================================
-- PART 1: TABLES
-- ================================================================

-- 1. Customer (Address is composite: Street, City, Pincode)
CREATE TABLE Customer (
   CustomerID INT AUTO_INCREMENT PRIMARY KEY,
   Name VARCHAR(100) NOT NULL,
   Email VARCHAR(100) NOT NULL UNIQUE,
   Phone VARCHAR(20),
   Street VARCHAR(150),
   City VARCHAR(60),
   Pincode VARCHAR(10)
);

-- 2. E-Waste Category
CREATE TABLE EWasteCategory (
   CategoryID INT AUTO_INCREMENT PRIMARY KEY,
   CategoryName VARCHAR(80) NOT NULL UNIQUE,
   HazardLevel VARCHAR(30) NOT NULL
);

-- 3. Collector
CREATE TABLE Collector (
   CollectorID INT AUTO_INCREMENT PRIMARY KEY,
   Name VARCHAR(100) NOT NULL,
   Phone VARCHAR(20),
   VehicleNumber VARCHAR(30) NOT NULL UNIQUE
);

-- 4. Collection Center (Location is composite: City, State, Pincode)
CREATE TABLE CollectionCenter (
   CenterID INT AUTO_INCREMENT PRIMARY KEY,
   CenterName VARCHAR(100) NOT NULL,
   City VARCHAR(60),
   State VARCHAR(60),
   Pincode VARCHAR(10),
   Capacity DECIMAL(10,2) NOT NULL,
   CONSTRAINT chk_center_capacity CHECK (Capacity > 0)
);

-- 5. Recycler
CREATE TABLE Recycler (
   RecyclerID INT AUTO_INCREMENT PRIMARY KEY,
   CompanyName VARCHAR(120) NOT NULL,
   LicenseNumber VARCHAR(60) NOT NULL UNIQUE,
   LicenseStatus VARCHAR(20) NOT NULL DEFAULT 'Active',
   LicenseExpiryDate DATE,
   CONSTRAINT chk_recycler_license_status
     CHECK (LicenseStatus IN ('Active','Expired','Suspended'))
);

-- 6. Collection Request (SUBMITS: Customer 1:N Request)
CREATE TABLE CollectionRequest (
   RequestID INT AUTO_INCREMENT PRIMARY KEY,
   CustomerID INT NOT NULL,
   RequestDate DATE NOT NULL,
   Status VARCHAR(20) NOT NULL DEFAULT 'Pending',
   PickupAddress VARCHAR(255) NOT NULL,
   CONSTRAINT fk_request_customer FOREIGN KEY (CustomerID)
     REFERENCES Customer(CustomerID),
   CONSTRAINT chk_request_status
     CHECK (Status IN ('Pending','Assigned','Completed','Cancelled'))
);

-- 7. Pickup (RESULTS-IN: Request 1:1 Pickup ; PERFORMS: Collector 1:N Pickup)
CREATE TABLE Pickup (
   PickupID INT AUTO_INCREMENT PRIMARY KEY,
   RequestID INT NOT NULL UNIQUE,
   CollectorID INT NOT NULL,
   ScheduledDate DATETIME NOT NULL,
   ActualPickupTime DATETIME,
   Status VARCHAR(20) NOT NULL DEFAULT 'Scheduled',
   CONSTRAINT fk_pickup_request FOREIGN KEY (RequestID)
     REFERENCES CollectionRequest(RequestID),
   CONSTRAINT fk_pickup_collector FOREIGN KEY (CollectorID)
     REFERENCES Collector(CollectorID),
   CONSTRAINT chk_pickup_status
     CHECK (Status IN ('Scheduled','Completed','Cancelled'))
);

-- 8. E-Waste Item (INCLUDES, BELONGS-TO, RECEIVES; CenterID is NULL until received)
CREATE TABLE EWasteItem (
   ItemID INT AUTO_INCREMENT PRIMARY KEY,
   RequestID INT NOT NULL,
   CategoryID INT NOT NULL,
   CenterID INT NULL,
   ItemType VARCHAR(80) NOT NULL,
   Brand VARCHAR(80),
   Model VARCHAR(80),
   Weight DECIMAL(10,2) NOT NULL,
   CONSTRAINT fk_item_request FOREIGN KEY (RequestID)
     REFERENCES CollectionRequest(RequestID),
   CONSTRAINT fk_item_category FOREIGN KEY (CategoryID)
     REFERENCES EWasteCategory(CategoryID),
   CONSTRAINT fk_item_center FOREIGN KEY (CenterID)
     REFERENCES CollectionCenter(CenterID),
   CONSTRAINT chk_item_weight CHECK (Weight > 0)
);

-- 9. Processing Record (UNDERGOES: Item 1:1 Record ; PERFORMS: Recycler 1:N Record)
--    ProcessingDuration is derived, so it is NOT stored (see the view below)
CREATE TABLE ProcessingRecord (
   ProcessID INT AUTO_INCREMENT PRIMARY KEY,
   ItemID INT NOT NULL UNIQUE,
   RecyclerID INT NOT NULL,
   ProcessDate DATE NOT NULL,
   ProcessingMethod VARCHAR(100) NOT NULL,
   StartTime DATETIME,
   EndTime DATETIME,
   Status VARCHAR(20) NOT NULL DEFAULT 'InProgress',
   CONSTRAINT fk_process_item FOREIGN KEY (ItemID)
     REFERENCES EWasteItem(ItemID),
   CONSTRAINT fk_process_recycler FOREIGN KEY (RecyclerID)
     REFERENCES Recycler(RecyclerID),
   CONSTRAINT chk_process_status
     CHECK (Status IN ('InProgress','Completed','Failed')),
   CONSTRAINT chk_process_time
     CHECK (EndTime IS NULL OR StartTime IS NULL OR EndTime >= StartTime)
);

-- 10. Recycling Certificate (GENERATES: Record 1:1 Certificate)
CREATE TABLE RecyclingCertificate (
   CertificateID INT AUTO_INCREMENT PRIMARY KEY,
   ProcessID INT NOT NULL UNIQUE,
   IssueDate DATE NOT NULL,
   CertificateNumber VARCHAR(80) NOT NULL UNIQUE,
   CONSTRAINT fk_certificate_process FOREIGN KEY (ProcessID)
     REFERENCES ProcessingRecord(ProcessID)
);

-- 11. Payment (RECEIVES: Customer 1:N Payment)
CREATE TABLE Payment (
  PaymentID INT AUTO_INCREMENT PRIMARY KEY,
  CustomerID INT NOT NULL,
  Amount DECIMAL(10,2) NOT NULL,
  PaymentDate DATE,
  PaymentMode VARCHAR(30) NOT NULL,
  Status VARCHAR(20) NOT NULL DEFAULT 'Pending',
  CONSTRAINT fk_payment_customer FOREIGN KEY (CustomerID)
    REFERENCES Customer(CustomerID),
  CONSTRAINT chk_payment_amount CHECK (Amount >= 0),
  CONSTRAINT chk_payment_status
    CHECK (Status IN ('Pending','Completed','Failed'))
);

-- 12. RecyclerCertification (multivalued attribute Recycler.CertificationTypes)
CREATE TABLE RecyclerCertification (
   RecyclerID INT NOT NULL,
   CertificationType VARCHAR(100) NOT NULL,
   PRIMARY KEY (RecyclerID, CertificationType),
   CONSTRAINT fk_cert_recycler FOREIGN KEY (RecyclerID)
     REFERENCES Recycler(RecyclerID) ON DELETE CASCADE
);

-- 13. ProcessingOutputMaterial (multivalued attribute ProcessingRecord.OutputMaterials)
CREATE TABLE ProcessingOutputMaterial (
   ProcessID INT NOT NULL,
   OutputMaterial VARCHAR(100) NOT NULL,
   PRIMARY KEY (ProcessID, OutputMaterial),
   CONSTRAINT fk_output_process FOREIGN KEY (ProcessID)
     REFERENCES ProcessingRecord(ProcessID) ON DELETE CASCADE
);

-- 14. Handles (M:N Recycler - E-Waste Category, with relationship attributes)
CREATE TABLE Handles (
   RecyclerID INT NOT NULL,
   CategoryID INT NOT NULL,
   ProcessingMethod VARCHAR(100) NOT NULL,
   ApprovedCapacity DECIMAL(10,2) NOT NULL,
   ApprovalStatus VARCHAR(30) NOT NULL,
   PRIMARY KEY (RecyclerID, CategoryID),
   CONSTRAINT fk_handles_recycler FOREIGN KEY (RecyclerID)
     REFERENCES Recycler(RecyclerID),
   CONSTRAINT fk_handles_category FOREIGN KEY (CategoryID)
     REFERENCES EWasteCategory(CategoryID),
   CONSTRAINT chk_handles_capacity CHECK (ApprovedCapacity > 0)
);

-- Derived attribute ProcessingDuration (calculated, not stored)
CREATE OR REPLACE VIEW vw_ProcessingRecord AS
SELECT p.*,
       TIMESTAMPDIFF(MINUTE, p.StartTime, p.EndTime) AS ProcessingDuration
FROM ProcessingRecord p;

-- ================================================================
-- PART 2: SAMPLE DATA
-- Loaded before the triggers: some rows (completed requests with
-- pickups, a pending payment for a customer whose item is still
-- InProgress) would be rejected by the Part 3 triggers.
-- Insert order follows the foreign keys.
-- ================================================================
INSERT INTO Customer (Name,Email,Phone,Street,City,Pincode) VALUES
('Aman Sharma','aman@example.com','9876500001','12 Model Town','Chandigarh','160017'),
('Riya Verma','riya@example.com','9876500002','45 Sector 15','Panchkula','134113'),
('Karan Singh','karan@example.com','9876500003','8 Green Avenue','Rajpura','140401');

INSERT INTO EWasteCategory (CategoryName,HazardLevel) VALUES
('Computers and Laptops','Medium'),
('Batteries','High'),
('Mobile Phones','Medium');

INSERT INTO Collector (Name,Phone,VehicleNumber) VALUES
('Rohit Kumar','9876511001','PB-01-AB-1234'),
('Neha Gupta','9876511002','CH-01-CD-5678');

INSERT INTO CollectionCenter (CenterName,City,State,Pincode,Capacity) VALUES
('Green Collection Hub','Chandigarh','Chandigarh','160017',5000),
('Eco Recovery Center','Rajpura','Punjab','140401',3500);

INSERT INTO Recycler (CompanyName,LicenseNumber,LicenseStatus,LicenseExpiryDate) VALUES
('EcoCycle Recyclers','LIC-EC-1001','Active','2027-12-31'),
('GreenTech Recovery','LIC-GT-1002','Active','2027-10-31');

INSERT INTO CollectionRequest (CustomerID,RequestDate,Status,PickupAddress) VALUES
(1,'2026-10-01','Completed','12 Model Town, Chandigarh'),
(2,'2026-10-03','Assigned','45 Sector 15, Panchkula'),
(3,'2026-10-05','Completed','8 Green Avenue, Rajpura');

INSERT INTO Pickup (RequestID,CollectorID,ScheduledDate,ActualPickupTime,Status) VALUES
(1,1,'2026-10-02 10:00:00','2026-10-02 10:15:00','Completed'),
(2,2,'2026-10-04 11:00:00',NULL,'Scheduled'),
(3,1,'2026-10-06 09:00:00','2026-10-06 09:05:00','Completed');

INSERT INTO EWasteItem (RequestID,CategoryID,CenterID,ItemType,Brand,Model,Weight) VALUES
(1,1,1,'Laptop','Dell','Inspiron 15',2.40),
(1,3,1,'Mobile Phone','Samsung','Galaxy A52',0.19),
(2,2,NULL,'Battery','Exide','Lithium Pack',8.50),
(3,1,2,'Desktop Computer','HP','ProDesk 400',6.20);

INSERT INTO ProcessingRecord (ItemID,RecyclerID,ProcessDate,ProcessingMethod,StartTime,EndTime,Status) VALUES
(1,1,'2026-10-08','Dismantling','2026-10-08 09:00:00','2026-10-08 11:30:00','Completed'),
(2,1,'2026-10-08','Material Recovery','2026-10-08 12:00:00','2026-10-08 13:00:00','Completed'),
(4,2,'2026-10-10','Component Separation','2026-10-10 10:00:00',NULL,'InProgress');

INSERT INTO RecyclingCertificate (ProcessID,IssueDate,CertificateNumber) VALUES
(1,'2026-10-09','EW-CERT-2026-001'),
(2,'2026-10-09','EW-CERT-2026-002');

INSERT INTO Payment (CustomerID,Amount,PaymentDate,PaymentMode,Status) VALUES
(1,450.00,'2026-10-09','UPI','Completed'),
(3,700.00,'2026-10-11','Bank Transfer','Pending');

INSERT INTO RecyclerCertification (RecyclerID,CertificationType) VALUES
(1,'E-Waste Dismantling'),
(1,'Material Recovery'),
(2,'Component Separation');

INSERT INTO ProcessingOutputMaterial (ProcessID,OutputMaterial) VALUES
(1,'Copper'),
(1,'Aluminium'),
(2,'Recovered Plastics');

INSERT INTO Handles (RecyclerID,CategoryID,ProcessingMethod,ApprovedCapacity,ApprovalStatus) VALUES
(1,1,'Dismantling',1000,'Approved'),
(1,3,'Material Recovery',500,'Approved'),
(2,1,'Component Separation',800,'Approved'),
(2,2,'Battery Treatment',600,'Approved');

-- ================================================================
-- PART 3: BUSINESS-RULE TRIGGERS (Phase 2 / Phase 3, six triggers)
-- ================================================================
DELIMITER $$

-- A pickup can be created only once the request status is Assigned
DROP TRIGGER IF EXISTS trg_pickup_requires_assigned$$
CREATE TRIGGER trg_pickup_requires_assigned
BEFORE INSERT ON Pickup
FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM CollectionRequest
        WHERE RequestID = NEW.RequestID
           AND Status = 'Assigned'
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Pickup needs a request with status Assigned';
    END IF;
END$$

-- An item can be received at a center only after its pickup is completed
DROP TRIGGER IF EXISTS trg_item_received_after_pickup_ins$$
CREATE TRIGGER trg_item_received_after_pickup_ins
BEFORE INSERT ON EWasteItem
FOR EACH ROW
BEGIN
    IF NEW.CenterID IS NOT NULL
       AND NOT EXISTS (
            SELECT 1
            FROM Pickup
            WHERE RequestID = NEW.RequestID
              AND Status = 'Completed'
       ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Item can be received only after pickup';
    END IF;
END$$

DROP TRIGGER IF EXISTS trg_item_received_after_pickup_upd$$
CREATE TRIGGER trg_item_received_after_pickup_upd
BEFORE UPDATE ON EWasteItem
FOR EACH ROW
BEGIN
    IF NEW.CenterID IS NOT NULL
       AND NOT EXISTS (
            SELECT 1
            FROM Pickup
            WHERE RequestID = NEW.RequestID
              AND Status = 'Completed'
       ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Item can be received only after pickup';
    END IF;
END$$

-- Processing needs a received item and a recycler with a valid active license
DROP TRIGGER IF EXISTS trg_process_rules$$
CREATE TRIGGER trg_process_rules
BEFORE INSERT ON ProcessingRecord
FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM EWasteItem
        WHERE ItemID = NEW.ItemID
           AND CenterID IS NOT NULL
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Item must be received at a center first';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM Recycler
        WHERE RecyclerID = NEW.RecyclerID
           AND LicenseStatus = 'Active'
           AND (LicenseExpiryDate IS NULL
                OR LicenseExpiryDate >= CURDATE())
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Recycler needs a valid, active license';
    END IF;
END$$

-- A certificate can be issued only for a Completed processing record
DROP TRIGGER IF EXISTS trg_certificate_requires_completed$$
CREATE TRIGGER trg_certificate_requires_completed
BEFORE INSERT ON RecyclingCertificate
FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM ProcessingRecord
        WHERE ProcessID = NEW.ProcessID
           AND Status = 'Completed'
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Certificate needs a Completed processing record';
    END IF;
END$$

-- A payment can be issued only after one of the customer's items is processed
DROP TRIGGER IF EXISTS trg_payment_requires_processing$$
CREATE TRIGGER trg_payment_requires_processing
BEFORE INSERT ON Payment
FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM CollectionRequest r
        JOIN EWasteItem i ON i.RequestID = r.RequestID
        JOIN ProcessingRecord p ON p.ItemID = i.ItemID
        WHERE r.CustomerID = NEW.CustomerID
           AND p.Status = 'Completed'
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'No Completed processing record for this customer';
    END IF;
END$$

DELIMITER ;

-- ================================================================
-- PART 4: PHASE 4 - STORED PROGRAMMING (MySQL 8.0+)
-- 2 cursor programs, 2 stored procedures, 2 stored functions, 2 triggers
-- ================================================================

-- ---------------------------------------------------------------
-- PROGRAM 1: Cursor Program 1 - Pending Collection Requests Report
-- ---------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_cursor_pending_requests;
DELIMITER $$
CREATE PROCEDURE sp_cursor_pending_requests()
BEGIN
    DECLARE v_done            INT DEFAULT 0;
    DECLARE v_request_id      INT;
    DECLARE v_customer_id     INT;
    DECLARE v_customer_name   VARCHAR(100);
    DECLARE v_request_date    DATE;
    DECLARE v_pickup_address VARCHAR(255);

    DECLARE cur_pending CURSOR FOR
        SELECT cr.RequestID, cr.CustomerID, c.Name,
               cr.RequestDate, cr.PickupAddress
        FROM CollectionRequest cr
        JOIN Customer c ON c.CustomerID = cr.CustomerID
        WHERE cr.Status = 'Pending'
        ORDER BY cr.RequestDate, cr.RequestID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
         RESIGNAL;
    END;

    DROP TEMPORARY TABLE IF EXISTS tmp_pending_request_report;
    CREATE TEMPORARY TABLE tmp_pending_request_report (
        RequestID      INT,
        CustomerID     INT,
        CustomerName   VARCHAR(100),
        RequestDate    DATE,
        PickupAddress VARCHAR(255),
        ProcessingNote VARCHAR(100)
    );

    OPEN cur_pending;
    read_loop: LOOP
        FETCH cur_pending
            INTO v_request_id, v_customer_id, v_customer_name,
                 v_request_date, v_pickup_address;
        IF v_done = 1 THEN
            LEAVE read_loop;
        END IF;

        INSERT INTO tmp_pending_request_report
        VALUES (v_request_id, v_customer_id, v_customer_name,
                v_request_date, v_pickup_address,
                'Awaiting collector assignment');
    END LOOP;
    CLOSE cur_pending;

    SELECT * FROM tmp_pending_request_report
    ORDER BY RequestDate, RequestID;

    DROP TEMPORARY TABLE IF EXISTS tmp_pending_request_report;
END$$
DELIMITER ;

-- ---------------------------------------------------------------
-- PROGRAM 2: Cursor Program 2 - Recycler-Wise Processing Summary
-- ---------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_cursor_recycler_summary;
DELIMITER $$
CREATE PROCEDURE sp_cursor_recycler_summary()
BEGIN
    DECLARE v_done           INT DEFAULT 0;
    DECLARE v_recycler_id    INT;
    DECLARE v_company_name   VARCHAR(120);
    DECLARE v_total          INT;
    DECLARE v_completed      INT;
    DECLARE v_in_progress    INT;
    DECLARE v_total_minutes BIGINT;

    DECLARE cur_recycler CURSOR FOR
        SELECT r.RecyclerID,
               r.CompanyName,
               COUNT(pr.ProcessID),
               COALESCE(SUM(CASE WHEN pr.Status = 'Completed'
                                 THEN 1 ELSE 0 END), 0),
               COALESCE(SUM(CASE WHEN pr.Status = 'InProgress'
                                 THEN 1 ELSE 0 END), 0),
               COALESCE(SUM(CASE WHEN pr.StartTime IS NOT NULL
                                  AND pr.EndTime IS NOT NULL
                                 THEN TIMESTAMPDIFF(MINUTE,
                                           pr.StartTime, pr.EndTime)
                                 ELSE 0 END), 0)
        FROM Recycler r
        LEFT JOIN ProcessingRecord pr ON pr.RecyclerID = r.RecyclerID
        GROUP BY r.RecyclerID, r.CompanyName
        ORDER BY r.RecyclerID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
         RESIGNAL;
    END;

    DROP TEMPORARY TABLE IF EXISTS tmp_recycler_processing_report;
    CREATE TEMPORARY TABLE tmp_recycler_processing_report (
        RecyclerID             INT,
        RecyclerName           VARCHAR(120),
        TotalProcesses         INT,
        CompletedProcesses     INT,
        InProgressProcesses    INT,
        TotalProcessingMinutes BIGINT
    );

    OPEN cur_recycler;
    recycler_loop: LOOP
        FETCH cur_recycler
            INTO v_recycler_id, v_company_name, v_total, v_completed,
                 v_in_progress, v_total_minutes;
        IF v_done = 1 THEN
            LEAVE recycler_loop;
        END IF;

        INSERT INTO tmp_recycler_processing_report
        VALUES (v_recycler_id, v_company_name, v_total, v_completed,
                v_in_progress, v_total_minutes);
    END LOOP;
    CLOSE cur_recycler;

    SELECT * FROM tmp_recycler_processing_report
    ORDER BY RecyclerID;

    DROP TEMPORARY TABLE IF EXISTS tmp_recycler_processing_report;
END$$
DELIMITER ;

-- ---------------------------------------------------------------
-- PROGRAM 3: Stored Procedure 1 - Register Collection Request
-- ---------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_register_collection_request;
DELIMITER $$
CREATE PROCEDURE sp_register_collection_request(
    IN p_customer_id      INT,
    IN p_request_date     DATE,
    IN p_pickup_address VARCHAR(255),
    OUT p_new_request_id INT,
    OUT p_result_message VARCHAR(255)
)
BEGIN
    DECLARE v_error_message VARCHAR(255);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
         GET DIAGNOSTICS CONDITION 1 v_error_message = MESSAGE_TEXT;
         ROLLBACK;
         SET p_new_request_id = NULL;
         SET p_result_message = CONCAT('Request was not registered: ',
                                       COALESCE(v_error_message, 'SQL error'));
    END;

    SET p_new_request_id = NULL;
    SET p_result_message = NULL;

    START TRANSACTION;

    IF NOT EXISTS (SELECT 1 FROM Customer
                   WHERE CustomerID = p_customer_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Customer ID does not exist';
    END IF;

    IF p_request_date IS NULL OR p_pickup_address IS NULL
       OR CHAR_LENGTH(TRIM(p_pickup_address)) = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Request date and pickup address are required';
    END IF;

    INSERT INTO CollectionRequest
        (CustomerID, RequestDate, Status, PickupAddress)
    VALUES
        (p_customer_id, p_request_date, 'Pending',
         TRIM(p_pickup_address));

    SET p_new_request_id = LAST_INSERT_ID();
    SET p_result_message = 'Collection request registered successfully';

    COMMIT;
END$$
DELIMITER ;

-- ---------------------------------------------------------------
-- PROGRAM 4: Stored Procedure 2 - Complete Processing and
--            Issue Recycling Certificate
-- ---------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_complete_processing;
DELIMITER $$
CREATE PROCEDURE sp_complete_processing(
    IN p_process_id       INT,
    IN p_end_time         DATETIME,
    OUT p_result_message VARCHAR(255)
)
BEGIN
    DECLARE v_start_time     DATETIME;
    DECLARE v_status         VARCHAR(20);
    DECLARE v_found          INT DEFAULT 1;
    DECLARE v_error_message VARCHAR(255);

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found = 0;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
         GET DIAGNOSTICS CONDITION 1 v_error_message = MESSAGE_TEXT;
         ROLLBACK;
         SET p_result_message = CONCAT('Processing was not completed: ',
                                       COALESCE(v_error_message, 'SQL error'));
    END;

    SET p_result_message = NULL;

    START TRANSACTION;

    SET v_found = 1;
    SELECT StartTime, Status
    INTO v_start_time, v_status
    FROM ProcessingRecord
    WHERE ProcessID = p_process_id
    FOR UPDATE;

    IF v_found = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Processing record does not exist';
    END IF;

    IF v_status <> 'InProgress' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Only an InProgress record can be completed';
    END IF;

    IF p_end_time IS NULL OR v_start_time IS NULL
       OR p_end_time < v_start_time THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A valid end time after the start time is required';
    END IF;

    UPDATE ProcessingRecord
    SET EndTime = p_end_time,
        Status = 'Completed'
    WHERE ProcessID = p_process_id;

    IF NOT EXISTS (SELECT 1 FROM RecyclingCertificate
                   WHERE ProcessID = p_process_id) THEN
        INSERT INTO RecyclingCertificate
            (ProcessID, IssueDate, CertificateNumber)
        VALUES
            (p_process_id, CURDATE(),
             CONCAT('EW-PROC-', p_process_id, '-',
                    DATE_FORMAT(NOW(), '%Y%m%d%H%i%s')));
    END IF;

    COMMIT;
    SET p_result_message =
        'Processing completed and recycling certificate issued';
END$$
DELIMITER ;

-- ---------------------------------------------------------------
-- PROGRAM 5: Stored Function 1 - Calculate Processing Duration (minutes)
-- ---------------------------------------------------------------
DROP FUNCTION IF EXISTS fn_processing_duration_minutes;
DELIMITER $$
CREATE FUNCTION fn_processing_duration_minutes(p_process_id INT)
RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_start_time DATETIME;
    DECLARE v_end_time    DATETIME;
    DECLARE v_found       INT DEFAULT 1;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found = 0;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION RETURN -1;

    SELECT StartTime, EndTime
    INTO v_start_time, v_end_time
    FROM ProcessingRecord
    WHERE ProcessID = p_process_id;

    IF v_found = 0 OR v_start_time IS NULL OR v_end_time IS NULL THEN
        RETURN -1;
    END IF;

    RETURN TIMESTAMPDIFF(MINUTE, v_start_time, v_end_time);
END$$
DELIMITER ;

-- ---------------------------------------------------------------
-- PROGRAM 6: Stored Function 2 - Check Recycler License Validity
-- ---------------------------------------------------------------
DROP FUNCTION IF EXISTS fn_is_recycler_license_valid;
DELIMITER $$
CREATE FUNCTION fn_is_recycler_license_valid(p_recycler_id INT)
RETURNS TINYINT
READS SQL DATA
BEGIN
    DECLARE v_license_status VARCHAR(20);
    DECLARE v_expiry_date     DATE;
    DECLARE v_found           INT DEFAULT 1;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found = 0;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION RETURN 0;

    SELECT LicenseStatus, LicenseExpiryDate
    INTO v_license_status, v_expiry_date
    FROM Recycler
    WHERE RecyclerID = p_recycler_id;

    IF v_found = 0 THEN
        RETURN 0;
    END IF;

    IF v_license_status = 'Active'
       AND (v_expiry_date IS NULL OR v_expiry_date >= CURDATE()) THEN
        RETURN 1;
    END IF;

    RETURN 0;
END$$
DELIMITER ;

-- ---------------------------------------------------------------
-- PROGRAM 7: Trigger 1 - Complete Collection Request when Pickup
--            is Completed
-- ---------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_phase4_complete_request_after_pickup;
DELIMITER $$
CREATE TRIGGER trg_phase4_complete_request_after_pickup
AFTER UPDATE ON Pickup
FOR EACH ROW
BEGIN
    IF NEW.Status = 'Completed' AND OLD.Status <> 'Completed' THEN
        UPDATE CollectionRequest
        SET Status = 'Completed'
        WHERE RequestID = NEW.RequestID;
    END IF;
END$$
DELIMITER ;

-- ---------------------------------------------------------------
-- PROGRAM 8: Trigger 2 - Validate Processing Timestamps before
--            Completing Processing
-- ---------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_phase4_validate_processing_completion;
DELIMITER $$
CREATE TRIGGER trg_phase4_validate_processing_completion
BEFORE UPDATE ON ProcessingRecord
FOR EACH ROW
BEGIN
    IF NEW.Status = 'Completed' THEN
        IF NEW.StartTime IS NULL OR NEW.EndTime IS NULL THEN
             SIGNAL SQLSTATE '45000'
                 SET MESSAGE_TEXT =
                     'Completed processing requires both start and end times';
        END IF;
        IF NEW.EndTime < NEW.StartTime THEN
             SIGNAL SQLSTATE '45000'
                 SET MESSAGE_TEXT =
                     'Processing end time cannot be earlier than start time';
        END IF;
    END IF;
END$$
DELIMITER ;

-- ================================================================
-- PART 5: JOIN / RELATIONSHIP QUERIES AND VERIFICATION
-- Run each query separately.
-- ================================================================

-- Q1. Requests with customer details
SELECT cr.RequestID, c.Name, cr.RequestDate, cr.Status
FROM CollectionRequest cr
JOIN Customer c ON c.CustomerID = cr.CustomerID;

-- Q2. Items with request and category details
SELECT i.ItemID, i.ItemType, i.Brand, cr.RequestID,
       ec.CategoryName, ec.HazardLevel
FROM EWasteItem i
JOIN CollectionRequest cr ON cr.RequestID = i.RequestID
JOIN EWasteCategory ec ON ec.CategoryID = i.CategoryID;

-- Q3. Pickups with collector details
SELECT p.PickupID, p.ScheduledDate, p.Status, col.Name AS CollectorName
FROM Pickup p
JOIN Collector col ON col.CollectorID = p.CollectorID;

-- Q4. Items and their collection centers (items without a center remain visible)
SELECT i.ItemID, i.ItemType, cc.CenterName, cc.City
FROM EWasteItem i
LEFT JOIN CollectionCenter cc ON cc.CenterID = i.CenterID;

-- Q5. Processing details with item and recycler
SELECT pr.ProcessID, i.ItemID, i.ItemType, r.CompanyName,
       pr.ProcessingMethod, pr.Status
FROM ProcessingRecord pr
JOIN EWasteItem i ON i.ItemID = pr.ItemID
JOIN Recycler r ON r.RecyclerID = pr.RecyclerID;

-- Q6. Recycling certificates and processing status
SELECT rc.CertificateNumber, rc.IssueDate, pr.ProcessID, pr.Status
FROM RecyclingCertificate rc
JOIN ProcessingRecord pr ON pr.ProcessID = rc.ProcessID;

-- Q7. Customer payments
SELECT c.Name, p.PaymentID, p.Amount, p.PaymentMode, p.Status
FROM Customer c
JOIN Payment p ON p.CustomerID = c.CustomerID;

-- Q8. Recycler-category M:N relationship
SELECT r.CompanyName, ec.CategoryName, h.ProcessingMethod,
       h.ApprovedCapacity, h.ApprovalStatus
FROM Handles h
JOIN Recycler r ON r.RecyclerID = h.RecyclerID
JOIN EWasteCategory ec ON ec.CategoryID = h.CategoryID;

-- Q9. Recycler certifications
SELECT r.CompanyName, rc.CertificationType
FROM Recycler r
LEFT JOIN RecyclerCertification rc ON rc.RecyclerID = r.RecyclerID;

-- Q10. Processing output materials
SELECT pr.ProcessID, i.ItemType, pom.OutputMaterial
FROM ProcessingRecord pr
JOIN EWasteItem i ON i.ItemID = pr.ItemID
LEFT JOIN ProcessingOutputMaterial pom ON pom.ProcessID = pr.ProcessID;

-- Q11. Derived processing duration in minutes
SELECT ProcessID, ItemID,
       TIMESTAMPDIFF(MINUTE,StartTime,EndTime) AS ProcessingDurationMinutes
FROM ProcessingRecord
WHERE StartTime IS NOT NULL AND EndTime IS NOT NULL;

-- Q12. Derived duration through the view
SELECT v.ProcessID, v.ItemID, v.RecyclerID, v.Status, v.ProcessingDuration
FROM vw_ProcessingRecord v;

-- ----------------------------------------------------------------
-- VERIFICATION
-- ----------------------------------------------------------------
SHOW TABLES;
SHOW TRIGGERS FROM EWasteManagement;
SHOW PROCEDURE STATUS WHERE Db = 'EWasteManagement';
SHOW FUNCTION STATUS WHERE Db = 'EWasteManagement';

SELECT 'Customer' AS TableName, COUNT(*) AS RowCount FROM Customer
UNION ALL SELECT 'EWasteCategory', COUNT(*) FROM EWasteCategory
UNION ALL SELECT 'Collector', COUNT(*) FROM Collector
UNION ALL SELECT 'CollectionCenter', COUNT(*) FROM CollectionCenter
UNION ALL SELECT 'Recycler', COUNT(*) FROM Recycler
UNION ALL SELECT 'CollectionRequest', COUNT(*) FROM CollectionRequest
UNION ALL SELECT 'Pickup', COUNT(*) FROM Pickup
UNION ALL SELECT 'EWasteItem', COUNT(*) FROM EWasteItem
UNION ALL SELECT 'ProcessingRecord', COUNT(*) FROM ProcessingRecord
UNION ALL SELECT 'RecyclingCertificate', COUNT(*) FROM RecyclingCertificate
UNION ALL SELECT 'Payment', COUNT(*) FROM Payment
UNION ALL SELECT 'RecyclerCertification', COUNT(*) FROM RecyclerCertification
UNION ALL SELECT 'ProcessingOutputMaterial', COUNT(*) FROM ProcessingOutputMaterial
UNION ALL SELECT 'Handles', COUNT(*) FROM Handles;

-- Processing records without a received item (should return 0 rows)
SELECT pr.ProcessID
FROM ProcessingRecord pr
JOIN EWasteItem i ON i.ItemID = pr.ItemID
WHERE i.CenterID IS NULL;

-- ================================================================
-- PART 6: PHASE 4 EXECUTION COMMANDS
-- Commented out so running the file does not change data.
-- Remove the leading "-- " and run one program at a time.
-- ================================================================

-- Program 1
-- CALL sp_cursor_pending_requests();

-- Program 2
-- CALL sp_cursor_recycler_summary();

-- Program 3
-- SET @new_request_id = NULL;
-- SET @request_message = NULL;
-- CALL sp_register_collection_request(1, CURDATE(), 'Sector 12, Rajpura',
--                                     @new_request_id, @request_message);
-- SELECT @new_request_id AS NewRequestID, @request_message AS Result;

-- Program 4
-- SET @completion_message = NULL;
-- CALL sp_complete_processing(3, '2026-10-10 12:30:00', @completion_message);
-- SELECT @completion_message AS Result;
-- SELECT ProcessID, Status, StartTime, EndTime
-- FROM ProcessingRecord WHERE ProcessID = 3;
-- SELECT CertificateID, ProcessID, IssueDate, CertificateNumber
-- FROM RecyclingCertificate WHERE ProcessID = 3;

-- Program 5
-- SELECT ProcessID,
--        fn_processing_duration_minutes(ProcessID) AS DurationMinutes
-- FROM ProcessingRecord;
-- SELECT fn_processing_duration_minutes(999) AS UnknownProcess;

-- Program 6
-- SELECT RecyclerID, CompanyName,
--        fn_is_recycler_license_valid(RecyclerID) AS LicenseValid
-- FROM Recycler;
-- SELECT fn_is_recycler_license_valid(999) AS UnknownRecycler;

-- Program 7
-- SELECT RequestID, Status FROM CollectionRequest WHERE RequestID = 2;
-- UPDATE Pickup
-- SET Status = 'Completed', ActualPickupTime = NOW()
-- WHERE PickupID = 2;
-- SELECT RequestID, Status FROM CollectionRequest WHERE RequestID = 2;

-- Program 8
-- -- Rejected: EndTime removed while the status is Completed
-- UPDATE ProcessingRecord SET EndTime = NULL WHERE ProcessID = 1;
-- -- Rejected: EndTime earlier than StartTime
-- UPDATE ProcessingRecord SET EndTime = '2026-10-08 08:00:00'
-- WHERE ProcessID = 1;

-- End of script.
