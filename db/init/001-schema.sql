-- CSUN Campus Equipment Checkout and Inventory Management System
-- COMP 440 - Final Integrated Database System
-- MySQL 8.0+
-- App initialization script. Includes schema, sample data, indexes,
-- demonstration queries, view, EXPLAIN, transaction, and validation checks.

-- ================================================================
-- 1. DATABASE SETUP
-- ================================================================

CREATE DATABASE IF NOT EXISTS csun_equipment_checkout;
USE csun_equipment_checkout;

SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS MAINTENANCE;
DROP TABLE IF EXISTS RESERVATION;
DROP TABLE IF EXISTS CHECKOUT;
DROP TABLE IF EXISTS EQUIPMENT;
DROP TABLE IF EXISTS STAFF;
DROP TABLE IF EXISTS BORROWER;
DROP TABLE IF EXISTS EQUIPMENT_CATEGORY;
SET FOREIGN_KEY_CHECKS = 1;

-- ================================================================
-- 2. TABLE CREATION
-- ================================================================

CREATE TABLE EQUIPMENT_CATEGORY (
    CategoryID INT PRIMARY KEY,
    CategoryName VARCHAR(60) NOT NULL,
    Description VARCHAR(255),
    StandardLoanDays INT NOT NULL,
    CONSTRAINT chk_category_loan_days
        CHECK (StandardLoanDays > 0)
);

CREATE TABLE BORROWER (
    BorrowerID INT PRIMARY KEY,
    FirstName VARCHAR(50) NOT NULL,
    LastName VARCHAR(50) NOT NULL,
    CampusEmail VARCHAR(120) NOT NULL,
    BorrowerType VARCHAR(20) NOT NULL,
    CONSTRAINT uq_borrower_email UNIQUE (CampusEmail),
    CONSTRAINT chk_borrower_type
        CHECK (BorrowerType IN ('Student', 'Faculty', 'Staff'))
);

CREATE TABLE STAFF (
    StaffID INT PRIMARY KEY,
    StaffName VARCHAR(100) NOT NULL,
    WorkEmail VARCHAR(120) NOT NULL,
    Department VARCHAR(80) NOT NULL,
    CONSTRAINT uq_staff_email UNIQUE (WorkEmail)
);

CREATE TABLE EQUIPMENT (
    EquipmentID INT PRIMARY KEY,
    EquipmentName VARCHAR(100) NOT NULL,
    AssetTag VARCHAR(30) NOT NULL,
    CategoryID INT NOT NULL,
    EquipmentCondition VARCHAR(20) NOT NULL,
    AvailabilityStatus VARCHAR(20) NOT NULL,
    CONSTRAINT uq_equipment_asset_tag UNIQUE (AssetTag),
    CONSTRAINT fk_equipment_category
        FOREIGN KEY (CategoryID)
        REFERENCES EQUIPMENT_CATEGORY(CategoryID),
    CONSTRAINT chk_equipment_condition
        CHECK (EquipmentCondition IN ('Excellent', 'Good', 'Fair', 'Damaged')),
    CONSTRAINT chk_equipment_availability
        CHECK (AvailabilityStatus IN ('Available', 'Checked Out', 'Reserved', 'Maintenance', 'Out of Service'))
);

CREATE TABLE CHECKOUT (
    CheckoutID INT PRIMARY KEY,
    BorrowerID INT NOT NULL,
    EquipmentID INT NOT NULL,
    StaffID INT NOT NULL,
    CheckoutDate DATE NOT NULL,
    DueDate DATE NOT NULL,
    ReturnDate DATE NULL,
    ReturnCondition VARCHAR(20) NULL,
    CONSTRAINT fk_checkout_borrower
        FOREIGN KEY (BorrowerID)
        REFERENCES BORROWER(BorrowerID),
    CONSTRAINT fk_checkout_equipment
        FOREIGN KEY (EquipmentID)
        REFERENCES EQUIPMENT(EquipmentID),
    CONSTRAINT fk_checkout_staff
        FOREIGN KEY (StaffID)
        REFERENCES STAFF(StaffID),
    CONSTRAINT chk_checkout_due_date
        CHECK (DueDate > CheckoutDate),
    CONSTRAINT chk_checkout_return_date
        CHECK (ReturnDate IS NULL OR ReturnDate >= CheckoutDate),
    CONSTRAINT chk_checkout_return_pair
        CHECK ((ReturnDate IS NULL AND ReturnCondition IS NULL)
            OR (ReturnDate IS NOT NULL AND ReturnCondition IS NOT NULL)),
    CONSTRAINT chk_checkout_return_condition
        CHECK (ReturnCondition IS NULL
            OR ReturnCondition IN ('Excellent', 'Good', 'Fair', 'Damaged'))
);

CREATE TABLE RESERVATION (
    ReservationID INT PRIMARY KEY,
    BorrowerID INT NOT NULL,
    EquipmentID INT NOT NULL,
    RequestedStart DATE NOT NULL,
    RequestedEnd DATE NOT NULL,
    ReservationStatus VARCHAR(20) NOT NULL,
    CONSTRAINT fk_reservation_borrower
        FOREIGN KEY (BorrowerID)
        REFERENCES BORROWER(BorrowerID),
    CONSTRAINT fk_reservation_equipment
        FOREIGN KEY (EquipmentID)
        REFERENCES EQUIPMENT(EquipmentID),
    CONSTRAINT chk_reservation_dates
        CHECK (RequestedEnd >= RequestedStart),
    CONSTRAINT chk_reservation_status
        CHECK (ReservationStatus IN ('Pending', 'Approved', 'Canceled', 'Fulfilled'))
);

CREATE TABLE MAINTENANCE (
    MaintenanceID INT PRIMARY KEY,
    EquipmentID INT NOT NULL,
    ReportedDate DATE NOT NULL,
    IssueDescription VARCHAR(255) NOT NULL,
    ServiceStatus VARCHAR(20) NOT NULL,
    CompletionDate DATE NULL,
    CONSTRAINT fk_maintenance_equipment
        FOREIGN KEY (EquipmentID)
        REFERENCES EQUIPMENT(EquipmentID),
    CONSTRAINT chk_maintenance_status
        CHECK (ServiceStatus IN ('Reported', 'In Progress', 'Completed')),
    CONSTRAINT chk_maintenance_completion
        CHECK ((ServiceStatus = 'Completed' AND CompletionDate IS NOT NULL)
            OR (ServiceStatus IN ('Reported', 'In Progress') AND CompletionDate IS NULL)),
    CONSTRAINT chk_maintenance_dates
        CHECK (CompletionDate IS NULL OR CompletionDate >= ReportedDate)
);

-- ================================================================
-- 3. INDEXES AND PHYSICAL DESIGN
-- ================================================================

-- Supports active-checkout lookups for a specific equipment item and
-- ordering/filtering by return and due dates.
CREATE INDEX idx_checkout_equipment_active
    ON CHECKOUT (EquipmentID, ReturnDate, DueDate);

-- Supports reservation overlap checks for one item across a requested date range.
CREATE INDEX idx_reservation_equipment_dates
    ON RESERVATION (EquipmentID, ReservationStatus, RequestedStart, RequestedEnd);

-- ================================================================
-- 4. SAMPLE DATA
-- ================================================================

INSERT INTO EQUIPMENT_CATEGORY
    (CategoryID, CategoryName, Description, StandardLoanDays)
VALUES
    (1, 'Laptops', 'Portable computers for coursework and presentations', 14),
    (2, 'Cameras', 'Digital cameras and photography equipment', 7),
    (3, 'Projectors', 'Portable projectors for classrooms and events', 7),
    (4, 'Audio Equipment', 'Microphones, speakers, and wireless audio kits', 5),
    (5, 'Lighting', 'Portable lighting kits for media production', 5),
    (6, 'Accessories', 'Cables, adapters, tripods, and related accessories', 3);

INSERT INTO BORROWER
    (BorrowerID, FirstName, LastName, CampusEmail, BorrowerType)
VALUES
    (1001, 'Maya', 'Patel', 'maya.patel@csun.edu', 'Student'),
    (1002, 'Luis', 'Garcia', 'luis.garcia@csun.edu', 'Student'),
    (1003, 'Aisha', 'Khan', 'aisha.khan@csun.edu', 'Faculty'),
    (1004, 'Jordan', 'Lee', 'jordan.lee@csun.edu', 'Staff'),
    (1005, 'Elena', 'Rodriguez', 'elena.rodriguez@csun.edu', 'Student'),
    (1006, 'Marcus', 'Chen', 'marcus.chen@csun.edu', 'Faculty'),
    (1007, 'Priya', 'Shah', 'priya.shah@csun.edu', 'Student');

INSERT INTO STAFF
    (StaffID, StaffName, WorkEmail, Department)
VALUES
    (3001, 'Nina Brooks', 'nina.brooks@csun.edu', 'Media Services'),
    (3002, 'Omar Wilson', 'omar.wilson@csun.edu', 'Media Services'),
    (3003, 'Grace Kim', 'grace.kim@csun.edu', 'Equipment Desk'),
    (3004, 'Victor Hernandez', 'victor.hernandez@csun.edu', 'Equipment Desk'),
    (3005, 'Samira Davis', 'samira.davis@csun.edu', 'Inventory Administration');

INSERT INTO EQUIPMENT
    (EquipmentID, EquipmentName, AssetTag, CategoryID, EquipmentCondition, AvailabilityStatus)
VALUES
    (2001, 'Dell Latitude 7440', 'LT-1001', 1, 'Good', 'Checked Out'),
    (2002, 'MacBook Pro 14-inch', 'LT-1002', 1, 'Excellent', 'Available'),
    (2003, 'Canon EOS R50', 'CAM-2001', 2, 'Good', 'Reserved'),
    (2004, 'Sony A7 IV', 'CAM-2002', 2, 'Fair', 'Maintenance'),
    (2005, 'Epson PowerLite 2250', 'PROJ-3001', 3, 'Good', 'Available'),
    (2006, 'Shure Wireless Microphone Kit', 'AUD-4001', 4, 'Good', 'Checked Out'),
    (2007, 'Yamaha Portable Speaker', 'AUD-4002', 4, 'Excellent', 'Available'),
    (2008, 'Godox LED Light Kit', 'LIGHT-5001', 5, 'Good', 'Available');

INSERT INTO CHECKOUT
    (CheckoutID, BorrowerID, EquipmentID, StaffID, CheckoutDate, DueDate, ReturnDate, ReturnCondition)
VALUES
    (5001, 1001, 2001, 3001, '2026-10-20', '2026-11-03', NULL, NULL),
    (5002, 1002, 2002, 3002, '2026-08-17', '2026-08-24', '2026-08-24', 'Good'),
    (5003, 1003, 2003, 3001, '2026-08-25', '2026-09-01', '2026-09-01', 'Good'),
    (5004, 1004, 2005, 3003, '2026-09-03', '2026-09-10', '2026-09-12', 'Fair'),
    (5005, 1005, 2006, 3002, '2026-10-25', '2026-11-01', NULL, NULL),
    (5006, 1006, 2007, 3001, '2026-07-15', '2026-07-22', '2026-07-21', 'Good'),
    (5007, 1007, 2002, 3004, '2026-09-15', '2026-09-22', '2026-09-22', 'Excellent'),
    (5008, 1001, 2005, 3002, '2026-10-01', '2026-10-08', '2026-10-08', 'Good'),
    (5009, 1002, 2008, 3001, '2026-10-12', '2026-10-19', '2026-10-20', 'Fair'),
    (5010, 1003, 2006, 3003, '2026-08-01', '2026-08-07', '2026-08-09', 'Good');

INSERT INTO RESERVATION
    (ReservationID, BorrowerID, EquipmentID, RequestedStart, RequestedEnd, ReservationStatus)
VALUES
    (6001, 1002, 2003, '2026-12-05', '2026-12-07', 'Approved'),
    (6002, 1005, 2005, '2026-11-28', '2026-11-30', 'Pending'),
    (6003, 1006, 2002, '2026-09-20', '2026-09-22', 'Canceled'),
    (6004, 1007, 2008, '2026-12-01', '2026-12-03', 'Approved'),
    (6005, 1001, 2005, '2026-11-15', '2026-11-17', 'Fulfilled'),
    (6006, 1003, 2001, '2026-12-10', '2026-12-12', 'Approved'),
    (6007, 1004, 2004, '2026-11-10', '2026-11-12', 'Canceled'),
    (6008, 1002, 2007, '2026-10-31', '2026-11-02', 'Approved');

INSERT INTO MAINTENANCE
    (MaintenanceID, EquipmentID, ReportedDate, IssueDescription, ServiceStatus, CompletionDate)
VALUES
    (7001, 2004, '2026-10-18', 'Autofocus sensor intermittently fails', 'In Progress', NULL),
    (7002, 2001, '2026-07-10', 'Battery replacement', 'Completed', '2026-07-13'),
    (7003, 2003, '2026-06-01', 'Sensor cleaning and inspection', 'Completed', '2026-06-02'),
    (7004, 2005, '2026-05-20', 'Lens alignment', 'Completed', '2026-05-22'),
    (7005, 2006, '2026-09-12', 'Damaged microphone cable', 'Completed', '2026-09-15'),
    (7006, 2008, '2026-08-05', 'LED bulb replacement', 'Completed', '2026-08-06');

-- ================================================================
-- 5. CORE DEMONSTRATION QUERIES
-- ================================================================

-- Query 1: Which equipment is currently available and in usable condition?
SELECT
    e.EquipmentID,
    e.EquipmentName,
    c.CategoryName,
    e.AssetTag,
    e.EquipmentCondition
FROM EQUIPMENT AS e
JOIN EQUIPMENT_CATEGORY AS c
    ON c.CategoryID = e.CategoryID
WHERE e.AvailabilityStatus = 'Available'
  AND e.EquipmentCondition IN ('Excellent', 'Good')
ORDER BY c.CategoryName, e.EquipmentName;

-- Query 2: Which active checkouts were overdue as of November 30, 2026?
SELECT
    c.CheckoutID,
    CONCAT(b.FirstName, ' ', b.LastName) AS BorrowerName,
    e.EquipmentName,
    e.AssetTag,
    c.DueDate,
    DATEDIFF('2026-11-30', c.DueDate) AS DaysOverdue
FROM CHECKOUT AS c
JOIN BORROWER AS b
    ON b.BorrowerID = c.BorrowerID
JOIN EQUIPMENT AS e
    ON e.EquipmentID = c.EquipmentID
WHERE c.ReturnDate IS NULL
  AND c.DueDate < '2026-11-30'
  AND e.AvailabilityStatus = 'Checked Out'
ORDER BY DaysOverdue DESC;

-- Query 3: How many checkouts occurred in each category during Fall 2026?
SELECT
    ec.CategoryName,
    COUNT(co.CheckoutID) AS TotalCheckouts
FROM EQUIPMENT_CATEGORY AS ec
LEFT JOIN EQUIPMENT AS e
    ON e.CategoryID = ec.CategoryID
LEFT JOIN CHECKOUT AS co
    ON co.EquipmentID = e.EquipmentID
   AND co.CheckoutDate BETWEEN '2026-08-01' AND '2026-11-30'
GROUP BY ec.CategoryID, ec.CategoryName
HAVING COUNT(co.CheckoutID) > 0
ORDER BY TotalCheckouts DESC, ec.CategoryName;

-- Query 4: Which equipment has been borrowed more often than the average item?
SELECT
    e.EquipmentID,
    e.EquipmentName,
    COUNT(co.CheckoutID) AS CheckoutCount
FROM EQUIPMENT AS e
JOIN CHECKOUT AS co
    ON co.EquipmentID = e.EquipmentID
GROUP BY e.EquipmentID, e.EquipmentName
HAVING COUNT(co.CheckoutID) > (
    SELECT AVG(item_checkout_count)
    FROM (
        SELECT
            e2.EquipmentID,
            COUNT(co2.CheckoutID) AS item_checkout_count
        FROM EQUIPMENT AS e2
        LEFT JOIN CHECKOUT AS co2
            ON co2.EquipmentID = e2.EquipmentID
        GROUP BY e2.EquipmentID
    ) AS item_counts
)
ORDER BY CheckoutCount DESC, e.EquipmentName;

-- Query 5: Which approved reservations overlap December 1-6, 2026?
SELECT
    r.ReservationID,
    CONCAT(b.FirstName, ' ', b.LastName) AS BorrowerName,
    e.EquipmentName,
    r.RequestedStart,
    r.RequestedEnd,
    r.ReservationStatus
FROM RESERVATION AS r
JOIN BORROWER AS b
    ON b.BorrowerID = r.BorrowerID
JOIN EQUIPMENT AS e
    ON e.EquipmentID = r.EquipmentID
WHERE r.ReservationStatus = 'Approved'
  AND r.RequestedStart <= '2026-12-06'
  AND r.RequestedEnd >= '2026-12-01'
ORDER BY r.RequestedStart, e.EquipmentName;

-- Query 6: Which equipment items currently have unfinished maintenance?
SELECT
    m.MaintenanceID,
    e.EquipmentName,
    e.AssetTag,
    m.ReportedDate,
    m.IssueDescription,
    m.ServiceStatus
FROM MAINTENANCE AS m
JOIN EQUIPMENT AS e
    ON e.EquipmentID = m.EquipmentID
WHERE m.ServiceStatus IN ('Reported', 'In Progress')
  AND m.CompletionDate IS NULL
ORDER BY m.ReportedDate;

-- Query 7: Which borrowers have completed more than one checkout event?
SELECT
    b.BorrowerID,
    CONCAT(b.FirstName, ' ', b.LastName) AS BorrowerName,
    COUNT(c.CheckoutID) AS CheckoutCount
FROM BORROWER AS b
JOIN CHECKOUT AS c
    ON c.BorrowerID = b.BorrowerID
GROUP BY b.BorrowerID, b.FirstName, b.LastName
HAVING COUNT(c.CheckoutID) > 1
ORDER BY CheckoutCount DESC, BorrowerName;

-- Query 8: Which items were returned in fair or damaged condition?
SELECT
    c.CheckoutID,
    CONCAT(b.FirstName, ' ', b.LastName) AS BorrowerName,
    e.EquipmentName,
    c.ReturnDate,
    c.ReturnCondition
FROM CHECKOUT AS c
JOIN BORROWER AS b
    ON b.BorrowerID = c.BorrowerID
JOIN EQUIPMENT AS e
    ON e.EquipmentID = c.EquipmentID
WHERE c.ReturnCondition IN ('Fair', 'Damaged')
ORDER BY c.ReturnDate;

-- ================================================================
-- 6. ADVANCED DATABASE FEATURE: VIEW
-- ================================================================

CREATE OR REPLACE VIEW V_ACTIVE_CHECKOUTS AS
SELECT
    c.CheckoutID,
    c.BorrowerID,
    CONCAT(b.FirstName, ' ', b.LastName) AS BorrowerName,
    c.EquipmentID,
    e.EquipmentName,
    e.AssetTag,
    c.CheckoutDate,
    c.DueDate,
    DATEDIFF(CURRENT_DATE, c.DueDate) AS DaysPastDue
FROM CHECKOUT AS c
JOIN BORROWER AS b ON b.BorrowerID = c.BorrowerID
JOIN EQUIPMENT AS e ON e.EquipmentID = c.EquipmentID
WHERE c.ReturnDate IS NULL;

-- View demonstration: one reusable query for active loans and overdue days.
SELECT *
FROM V_ACTIVE_CHECKOUTS
ORDER BY DueDate;

-- ================================================================
-- 7. QUERY PLAN DEMONSTRATION
-- ================================================================

-- The composite index should be considered for a specific equipment item's
-- active-checkout lookup. Run this with EXPLAIN in MySQL Workbench.
EXPLAIN
SELECT CheckoutID, BorrowerID, CheckoutDate, DueDate
FROM CHECKOUT
WHERE EquipmentID = 2006
  AND ReturnDate IS NULL
ORDER BY DueDate;

-- ================================================================
-- 8. TRANSACTION AND CONCURRENCY DEMONSTRATION
-- ================================================================

-- The following transaction temporarily creates a checkout and updates the
-- equipment status, then rolls both changes back so the sample database stays
-- unchanged. In the real application, COMMIT would be used after both changes
-- succeed. SELECT ... FOR UPDATE prevents two checkouts from claiming the
-- same item at the same time.
START TRANSACTION;

SELECT AvailabilityStatus
FROM EQUIPMENT
WHERE EquipmentID = 2002
FOR UPDATE;

INSERT INTO CHECKOUT
    (CheckoutID, BorrowerID, EquipmentID, StaffID, CheckoutDate, DueDate)
VALUES
    (5011, 1004, 2002, 3005, '2026-12-01', '2026-12-08');

UPDATE EQUIPMENT
SET AvailabilityStatus = 'Checked Out'
WHERE EquipmentID = 2002;

SELECT EquipmentID, AvailabilityStatus
FROM EQUIPMENT
WHERE EquipmentID = 2002;

ROLLBACK;

-- Confirm the rollback restored the original availability status.
SELECT EquipmentID, AvailabilityStatus
FROM EQUIPMENT
WHERE EquipmentID = 2002;

-- ================================================================
-- 9. VALIDATION AND TESTING
-- ================================================================

-- Check 1: Every checkout has matching borrower, equipment, and staff rows.
-- Expected result: 0 orphaned checkout rows.
SELECT COUNT(*) AS OrphanedCheckoutRows
FROM CHECKOUT AS co
LEFT JOIN BORROWER AS b ON b.BorrowerID = co.BorrowerID
LEFT JOIN EQUIPMENT AS e ON e.EquipmentID = co.EquipmentID
LEFT JOIN STAFF AS s ON s.StaffID = co.StaffID
WHERE b.BorrowerID IS NULL
   OR e.EquipmentID IS NULL
   OR s.StaffID IS NULL;

-- Check 2: Unique alternate keys contain no duplicates.
-- Expected result: no rows.
SELECT AssetTag, COUNT(*) AS DuplicateCount
FROM EQUIPMENT
GROUP BY AssetTag
HAVING COUNT(*) > 1;

SELECT CampusEmail, COUNT(*) AS DuplicateCount
FROM BORROWER
GROUP BY CampusEmail
HAVING COUNT(*) > 1;

SELECT WorkEmail, COUNT(*) AS DuplicateCount
FROM STAFF
GROUP BY WorkEmail
HAVING COUNT(*) > 1;

-- Check 3: Required foreign-key relationships are populated.
-- Expected result: all three counts equal 0.
SELECT
    (SELECT COUNT(*) FROM EQUIPMENT AS e
        LEFT JOIN EQUIPMENT_CATEGORY AS ec ON ec.CategoryID = e.CategoryID
        WHERE ec.CategoryID IS NULL) AS EquipmentCategoryErrors,
    (SELECT COUNT(*) FROM RESERVATION AS r
        LEFT JOIN BORROWER AS b ON b.BorrowerID = r.BorrowerID
        LEFT JOIN EQUIPMENT AS e ON e.EquipmentID = r.EquipmentID
        WHERE b.BorrowerID IS NULL OR e.EquipmentID IS NULL) AS ReservationReferenceErrors,
    (SELECT COUNT(*) FROM MAINTENANCE AS m
        LEFT JOIN EQUIPMENT AS e ON e.EquipmentID = m.EquipmentID
        WHERE e.EquipmentID IS NULL) AS MaintenanceReferenceErrors;

-- The following examples are intentionally commented out because they should fail.
-- They document the constraint behavior without preventing the script from
-- executing from top to bottom.
-- Duplicate email should fail because of uq_borrower_email:
-- INSERT INTO BORROWER VALUES (1099, 'Test', 'Duplicate', 'maya.patel@csun.edu', 'Student');
-- Missing category should fail because of fk_equipment_category:
-- INSERT INTO EQUIPMENT VALUES (2099, 'Invalid Equipment', 'BAD-9999', 999, 'Good', 'Available');

-- Additional invalid cases to execute individually in MySQL Workbench:
-- NOT NULL should fail because AssetTag is required:
-- INSERT INTO EQUIPMENT
--     (EquipmentID, EquipmentName, CategoryID, EquipmentCondition, AvailabilityStatus)
-- VALUES (2098, 'Missing Asset Tag', 1, 'Good', 'Available');

-- CHECK constraint should fail because DueDate is not after CheckoutDate:
-- INSERT INTO CHECKOUT
--     (CheckoutID, BorrowerID, EquipmentID, StaffID, CheckoutDate, DueDate)
-- VALUES (5099, 1001, 2002, 3001, '2026-12-10', '2026-12-09');

-- CHECK constraint should fail because an unfinished service record cannot
-- have a completion date:
-- INSERT INTO MAINTENANCE
--     (MaintenanceID, EquipmentID, ReportedDate, IssueDescription, ServiceStatus, CompletionDate)
-- VALUES (7099, 2002, '2026-12-01', 'Invalid test record', 'In Progress', '2026-12-02');

