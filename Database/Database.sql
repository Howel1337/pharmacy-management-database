-- ============================================================================
-- PHARMACY MANAGEMENT DATABASE SYSTEM — COMPLETE SQLITE SCRIPT (Database.sql)
-- Course Reference: Fundamentals of Database Systems (Elmasri & Navathe, 7th Ed.)
-- Topic #11: Pharmacy Management Database
-- Normalization: All 11 relations verified in 3NF & BCNF
-- ============================================================================

PRAGMA foreign_keys = ON;

-- ----------------------------------------------------------------------------
-- SECTION 0: CLEANUP (IDEMPOTENT RE-EXECUTION)
-- ----------------------------------------------------------------------------
DROP VIEW IF EXISTS v_prescription_overview;
DROP VIEW IF EXISTS v_sales_report;
DROP VIEW IF EXISTS v_inventory_status;
DROP VIEW IF EXISTS v_expiring_medicines;

DROP TRIGGER IF EXISTS trg_restore_inventory_after_delete;
DROP TRIGGER IF EXISTS trg_update_sale_total_after_insert;
DROP TRIGGER IF EXISTS trg_deduct_inventory_after_sale;
DROP TRIGGER IF EXISTS trg_validate_sale_stock_and_expiry;

DROP TABLE IF EXISTS Sale_Items;
DROP TABLE IF EXISTS Sales;
DROP TABLE IF EXISTS Prescription_Items;
DROP TABLE IF EXISTS Prescriptions;
DROP TABLE IF EXISTS Pharmacy_Technicians;
DROP TABLE IF EXISTS Pharmacists;
DROP TABLE IF EXISTS Employees;
DROP TABLE IF EXISTS Customers;
DROP TABLE IF EXISTS Inventory;
DROP TABLE IF EXISTS Medicines;
DROP TABLE IF EXISTS Suppliers;

-- ----------------------------------------------------------------------------
-- SECTION 1: DATA DEFINITION LANGUAGE (DDL) — 11 NORMALIZED TABLES (3NF/BCNF)
-- ----------------------------------------------------------------------------

-- 1. Suppliers (Pharmaceutical Distributors)
CREATE TABLE Suppliers (
    supplier_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    supplier_name   VARCHAR(120) NOT NULL,
    contact_person  VARCHAR(100) NOT NULL,
    phone           VARCHAR(25)  NOT NULL,
    email           VARCHAR(120) NOT NULL UNIQUE,
    city            VARCHAR(60)  NOT NULL,
    address         TEXT         NOT NULL
);

-- 2. Medicines (Product Catalog)
CREATE TABLE Medicines (
    medicine_id           INTEGER PRIMARY KEY AUTOINCREMENT,
    barcode               VARCHAR(40)   NOT NULL UNIQUE,
    medicine_name         VARCHAR(120)  NOT NULL,
    generic_name          VARCHAR(120)  NOT NULL,
    category              VARCHAR(60)   NOT NULL,
    dosage_form           VARCHAR(40)   NOT NULL,
    strength              VARCHAR(40)   NOT NULL,
    unit_price            DECIMAL(10,2) NOT NULL CHECK (unit_price > 0),
    requires_prescription INTEGER       NOT NULL DEFAULT 0 CHECK (requires_prescription IN (0, 1)),
    reorder_level         INTEGER       NOT NULL DEFAULT 20 CHECK (reorder_level >= 0),
    supplier_id           INTEGER       NOT NULL,
    FOREIGN KEY (supplier_id) REFERENCES Suppliers(supplier_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

-- 3. Inventory (Batch-Level Stock & Expiration Tracking)
CREATE TABLE Inventory (
    inventory_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    medicine_id       INTEGER     NOT NULL,
    batch_number      VARCHAR(50) NOT NULL,
    quantity_in_stock INTEGER     NOT NULL CHECK (quantity_in_stock >= 0),
    manufacture_date  DATE        NOT NULL,
    expiry_date       DATE        NOT NULL,
    shelf_location    VARCHAR(30) NOT NULL,
    last_updated      TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (medicine_id, batch_number),
    CHECK (expiry_date > manufacture_date),
    FOREIGN KEY (medicine_id) REFERENCES Medicines(medicine_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

-- 4. Customers (Patients & Walk-In Buyers)
CREATE TABLE Customers (
    customer_id        INTEGER PRIMARY KEY AUTOINCREMENT,
    first_name         VARCHAR(60)  NOT NULL,
    last_name          VARCHAR(60)  NOT NULL,
    national_id        VARCHAR(20)  NOT NULL UNIQUE,
    phone              VARCHAR(25)  NOT NULL,
    email              VARCHAR(120) UNIQUE,
    date_of_birth      DATE         NOT NULL,
    insurance_provider VARCHAR(80)  DEFAULT 'None',
    address            TEXT
);

-- 5. Employees (EER Superclass — Disjoint & Total Specialization)
CREATE TABLE Employees (
    employee_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    first_name    VARCHAR(60)   NOT NULL,
    last_name     VARCHAR(60)   NOT NULL,
    email         VARCHAR(120)  NOT NULL UNIQUE,
    phone         VARCHAR(25)   NOT NULL,
    hire_date     DATE          NOT NULL,
    salary        DECIMAL(10,2) NOT NULL CHECK (salary > 0),
    employee_type VARCHAR(20)   NOT NULL CHECK (employee_type IN ('Pharmacist', 'Technician'))
);

-- 6. Pharmacists (EER Subclass — Option 8A Mapping)
CREATE TABLE Pharmacists (
    employee_id            INTEGER PRIMARY KEY,
    license_number         VARCHAR(40) NOT NULL UNIQUE,
    specialization         VARCHAR(80) NOT NULL,
    can_approve_controlled INTEGER     NOT NULL DEFAULT 1 CHECK (can_approve_controlled IN (0, 1)),
    FOREIGN KEY (employee_id) REFERENCES Employees(employee_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE
);

-- 7. Pharmacy_Technicians (EER Subclass — Option 8A Mapping)
CREATE TABLE Pharmacy_Technicians (
    employee_id        INTEGER PRIMARY KEY,
    certification_code VARCHAR(40) NOT NULL UNIQUE,
    shift_type         VARCHAR(20) NOT NULL CHECK (shift_type IN ('Morning', 'Evening', 'Night', 'Rotating')),
    register_assigned  VARCHAR(20) NOT NULL,
    FOREIGN KEY (employee_id) REFERENCES Employees(employee_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE
);

-- 8. Prescriptions (Verified Exclusively by Pharmacists)
CREATE TABLE Prescriptions (
    prescription_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    prescription_code  VARCHAR(30)  NOT NULL UNIQUE,
    customer_id        INTEGER      NOT NULL,
    pharmacist_id      INTEGER      NOT NULL,
    prescribing_doctor VARCHAR(100) NOT NULL,
    issue_date         DATE         NOT NULL,
    expiry_date        DATE         NOT NULL,
    status             VARCHAR(20)  NOT NULL DEFAULT 'Pending'
                       CHECK (status IN ('Pending', 'Dispensed', 'Expired', 'Cancelled')),
    notes              TEXT,
    CHECK (expiry_date >= issue_date),
    FOREIGN KEY (customer_id) REFERENCES Customers(customer_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    FOREIGN KEY (pharmacist_id) REFERENCES Pharmacists(employee_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

-- 9. Prescription_Items (M:N Resolution: Prescriptions <-> Medicines)
CREATE TABLE Prescription_Items (
    prescription_id     INTEGER      NOT NULL,
    medicine_id         INTEGER      NOT NULL,
    prescribed_qty      INTEGER      NOT NULL CHECK (prescribed_qty > 0),
    dosage_instructions VARCHAR(180) NOT NULL,
    PRIMARY KEY (prescription_id, medicine_id),
    FOREIGN KEY (prescription_id) REFERENCES Prescriptions(prescription_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    FOREIGN KEY (medicine_id) REFERENCES Medicines(medicine_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

-- 10. Sales (Point-of-Sale Transactions)
CREATE TABLE Sales (
    sale_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    customer_id     INTEGER,
    employee_id     INTEGER       NOT NULL,
    prescription_id INTEGER       UNIQUE,
    sale_date       TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    payment_method  VARCHAR(30)   NOT NULL CHECK (payment_method IN ('Cash', 'Credit Card', 'Debit Card', 'Insurance')),
    total_amount    DECIMAL(10,2) NOT NULL DEFAULT 0.00 CHECK (total_amount >= 0),
    FOREIGN KEY (customer_id) REFERENCES Customers(customer_id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    FOREIGN KEY (employee_id) REFERENCES Employees(employee_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    FOREIGN KEY (prescription_id) REFERENCES Prescriptions(prescription_id)
        ON UPDATE CASCADE
        ON DELETE SET NULL
);

-- 11. Sale_Items (M:N Resolution: Sales <-> Inventory Batches)
CREATE TABLE Sale_Items (
    sale_item_id INTEGER PRIMARY KEY AUTOINCREMENT,
    sale_id      INTEGER       NOT NULL,
    inventory_id INTEGER       NOT NULL,
    quantity     INTEGER       NOT NULL CHECK (quantity > 0),
    unit_price   DECIMAL(10,2) NOT NULL CHECK (unit_price > 0),
    FOREIGN KEY (sale_id) REFERENCES Sales(sale_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    FOREIGN KEY (inventory_id) REFERENCES Inventory(inventory_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

-- Helpful Indexes for Performance on High-Frequency Lookups
CREATE INDEX idx_inventory_expiry    ON Inventory(expiry_date);
CREATE INDEX idx_inventory_medicine  ON Inventory(medicine_id);
CREATE INDEX idx_sales_date          ON Sales(sale_date);
CREATE INDEX idx_medicines_category  ON Medicines(category);

-- ----------------------------------------------------------------------------
-- SECTION 2: VIEWS (4 ANALYTICAL & OPERATIONAL VIEWS — Min 2 Required)
-- ----------------------------------------------------------------------------

-- View 1: Expiring & Expired Medicines Tracker (Topic #11 Core Requirement)
CREATE VIEW v_expiring_medicines AS
SELECT
    i.inventory_id,
    m.medicine_id,
    m.medicine_name,
    m.category,
    i.batch_number,
    i.quantity_in_stock,
    i.expiry_date,
    CAST(JULIANDAY(i.expiry_date) - JULIANDAY(DATE('now')) AS INTEGER) AS days_until_expiry,
    CASE
        WHEN i.expiry_date < DATE('now') THEN 'Expired'
        WHEN i.expiry_date <= DATE('now', '+30 days') THEN 'Critical (<30d)'
        WHEN i.expiry_date <= DATE('now', '+90 days') THEN 'Warning (<90d)'
        ELSE 'Valid'
    END AS expiry_status,
    i.shelf_location,
    s.supplier_name,
    s.phone AS supplier_phone
FROM Inventory i
JOIN Medicines m ON i.medicine_id = m.medicine_id
JOIN Suppliers s ON m.supplier_id = s.supplier_id
WHERE i.expiry_date <= DATE('now', '+90 days')
  AND i.quantity_in_stock > 0
ORDER BY i.expiry_date ASC;

-- View 2: Aggregated Inventory Stock & Reorder Status
CREATE VIEW v_inventory_status AS
SELECT
    m.medicine_id,
    m.barcode,
    m.medicine_name,
    m.generic_name,
    m.category,
    m.unit_price,
    m.requires_prescription,
    m.reorder_level,
    s.supplier_name,
    COALESCE(SUM(CASE WHEN i.expiry_date >= DATE('now') THEN i.quantity_in_stock ELSE 0 END), 0) AS usable_stock,
    COALESCE(SUM(CASE WHEN i.expiry_date < DATE('now') THEN i.quantity_in_stock ELSE 0 END), 0)  AS expired_stock,
    COUNT(i.inventory_id) AS batch_count,
    MIN(CASE WHEN i.quantity_in_stock > 0 AND i.expiry_date >= DATE('now') THEN i.expiry_date END) AS nearest_valid_expiry,
    CASE
        WHEN COALESCE(SUM(CASE WHEN i.expiry_date >= DATE('now') THEN i.quantity_in_stock ELSE 0 END), 0) = 0 THEN 'Out of Stock'
        WHEN COALESCE(SUM(CASE WHEN i.expiry_date >= DATE('now') THEN i.quantity_in_stock ELSE 0 END), 0) <= m.reorder_level THEN 'Low Stock'
        ELSE 'In Stock'
    END AS stock_status
FROM Medicines m
JOIN Suppliers s ON m.supplier_id = s.supplier_id
LEFT JOIN Inventory i ON m.medicine_id = i.medicine_id
GROUP BY m.medicine_id;

-- View 3: Detailed Sales Report View
CREATE VIEW v_sales_report AS
SELECT
    sa.sale_id,
    sa.sale_date,
    sa.payment_method,
    COALESCE(c.first_name || ' ' || c.last_name, 'Walk-in Customer') AS customer_name,
    e.first_name || ' ' || e.last_name AS employee_name,
    e.employee_type,
    p.prescription_code,
    m.medicine_name,
    m.category,
    inv.batch_number,
    si.quantity,
    si.unit_price,
    ROUND(si.quantity * si.unit_price, 2) AS line_total,
    sa.total_amount AS sale_total
FROM Sales sa
JOIN Sale_Items si ON sa.sale_id = si.sale_id
JOIN Inventory inv ON si.inventory_id = inv.inventory_id
JOIN Medicines m ON inv.medicine_id = m.medicine_id
JOIN Employees e ON sa.employee_id = e.employee_id
LEFT JOIN Customers c ON sa.customer_id = c.customer_id
LEFT JOIN Prescriptions p ON sa.prescription_id = p.prescription_id;

-- View 4: Prescriptions with Patient & Verifying Pharmacist Details
CREATE VIEW v_prescription_overview AS
SELECT
    p.prescription_id,
    p.prescription_code,
    c.first_name || ' ' || c.last_name AS customer_name,
    c.insurance_provider,
    e.first_name || ' ' || e.last_name AS pharmacist_name,
    ph.license_number,
    p.prescribing_doctor,
    p.issue_date,
    p.expiry_date,
    p.status,
    COUNT(pi.medicine_id) AS medicine_count,
    COALESCE(SUM(pi.prescribed_qty), 0) AS total_units
FROM Prescriptions p
JOIN Customers c ON p.customer_id = c.customer_id
JOIN Pharmacists ph ON p.pharmacist_id = ph.employee_id
JOIN Employees e ON ph.employee_id = e.employee_id
LEFT JOIN Prescription_Items pi ON p.prescription_id = pi.prescription_id
GROUP BY p.prescription_id;

-- ----------------------------------------------------------------------------
-- SECTION 3: TRIGGERS (4 TRIGGERS — Inventory Automation & Safety)
-- ----------------------------------------------------------------------------

-- Trigger 1: Validate sufficient stock and prevent selling expired batches
CREATE TRIGGER trg_validate_sale_stock_and_expiry
BEFORE INSERT ON Sale_Items
FOR EACH ROW
BEGIN
    SELECT CASE
        WHEN (SELECT quantity_in_stock FROM Inventory WHERE inventory_id = NEW.inventory_id) < NEW.quantity
        THEN RAISE(ABORT, 'TRIGGER ERROR: Insufficient inventory stock for selected batch.')
    END;
    SELECT CASE
        WHEN (SELECT expiry_date FROM Inventory WHERE inventory_id = NEW.inventory_id) < DATE('now')
        THEN RAISE(ABORT, 'TRIGGER ERROR: Cannot sell an expired medicine batch.')
    END;
END;

-- Trigger 2: Automatically deduct inventory quantity upon sale (Topic #11 Core)
CREATE TRIGGER trg_deduct_inventory_after_sale
AFTER INSERT ON Sale_Items
FOR EACH ROW
BEGIN
    UPDATE Inventory
    SET quantity_in_stock = quantity_in_stock - NEW.quantity,
        last_updated      = CURRENT_TIMESTAMP
    WHERE inventory_id    = NEW.inventory_id;
END;

-- Trigger 3: Automatically recalculate Sales.total_amount after adding Sale_Item
CREATE TRIGGER trg_update_sale_total_after_insert
AFTER INSERT ON Sale_Items
FOR EACH ROW
BEGIN
    UPDATE Sales
    SET total_amount = (
        SELECT ROUND(COALESCE(SUM(quantity * unit_price), 0), 2)
        FROM Sale_Items
        WHERE sale_id = NEW.sale_id
    )
    WHERE sale_id = NEW.sale_id;
END;

-- Trigger 4: Automatically restore stock & recalculate sale total on item return/delete
CREATE TRIGGER trg_restore_inventory_after_delete
AFTER DELETE ON Sale_Items
FOR EACH ROW
BEGIN
    UPDATE Inventory
    SET quantity_in_stock = quantity_in_stock + OLD.quantity,
        last_updated      = CURRENT_TIMESTAMP
    WHERE inventory_id    = OLD.inventory_id;

    UPDATE Sales
    SET total_amount = (
        SELECT ROUND(COALESCE(SUM(quantity * unit_price), 0), 2)
        FROM Sale_Items
        WHERE sale_id = OLD.sale_id
    )
    WHERE sale_id = OLD.sale_id;
END;

-- ----------------------------------------------------------------------------
-- SECTION 4: SAMPLE DATA (INSERT STATEMENTS — Well Over 10 Required)
-- ----------------------------------------------------------------------------

-- Suppliers (5 rows)
INSERT INTO Suppliers (supplier_name, contact_person, phone, email, city, address) VALUES
('Anatolia Pharma Wholesale', 'Kemal Aydin',    '+90-212-555-0101', 'orders@anatoliapharma.com',  'Istanbul', 'Organize Sanayi Bolgesi No:14, Basaksehir'),
('MediCore Distribution',     'Burcu Sahin',    '+90-312-555-0102', 'supply@medicoredist.com',    'Ankara',   'Ostim Teknokent Cad. No:28, Yenimahalle'),
('BioNova Pharmaceuticals',   'Volkan Ozdemir', '+90-232-555-0103', 'sales@bionovapharma.com',    'Izmir',    'Kemalpasa Lojistik Merkezi Blok B'),
('EuroHealth MedSupply',      'Elif Arslan',    '+90-216-555-0104', 'contact@eurohealthmed.com',  'Istanbul', 'Tuzla Serbest Bolge No:9'),
('VitaLine Laboratories',     'Hakan Polat',    '+90-224-555-0105', 'info@vitalinelabs.com',      'Bursa',    'Nilufer Saglik Bulvari No:42');

-- Medicines (12 rows)
INSERT INTO Medicines (barcode, medicine_name, generic_name, category, dosage_form, strength, unit_price, requires_prescription, reorder_level, supplier_id) VALUES
('8699501000011', 'Augmentin BID',    'Amoxicillin/Clavulanate', 'Antibiotic',        'Tablet',  '1000 mg', 145.50, 1, 25, 1),
('8699501000028', 'Parol',            'Paracetamol',             'Analgesic',         'Tablet',  '500 mg',   48.00, 0, 50, 1),
('8699501000035', 'Majezik',          'Flurbiprofen',            'Analgesic',         'Tablet',  '100 mg',   72.00, 0, 30, 2),
('8699501000042', 'Norvasc',          'Amlodipine',              'Antihypertensive',  'Tablet',  '5 mg',    110.00, 1, 25, 3),
('8699501000059', 'Glucophage',       'Metformin HCl',           'Antidiabetic',      'Tablet',  '850 mg',   86.50, 1, 30, 3),
('8699501000066', 'Nexium',           'Esomeprazole',            'Gastrointestinal',  'Capsule', '40 mg',   168.00, 1, 20, 4),
('8699501000073', 'Aerius',           'Desloratadine',           'Antihistamine',     'Tablet',  '5 mg',     95.00, 0, 25, 2),
('8699501000080', 'Ventolin Inhaler', 'Salbutamol',              'Respiratory',       'Inhaler', '100 mcg', 132.00, 1, 15, 4),
('8699501000097', 'Devit-3',          'Cholecalciferol',         'Vitamin',           'Drops',   '50000 IU', 64.00, 0, 35, 5),
('8699501000103', 'Redoxon C+Zinc',   'Ascorbic Acid / Zinc',    'Vitamin',           'Efferv.', '1000 mg', 155.00, 0, 30, 5),
('8699501000110', 'Cipro',            'Ciprofloxacin',           'Antibiotic',        'Tablet',  '500 mg',  124.00, 1, 20, 1),
('8699501000127', 'Coraspin',         'Acetylsalicylic Acid',    'Cardiovascular',    'Tablet',  '100 mg',   52.00, 0, 40, 2);

-- Inventory Batches (18 operational + 1 temporary empty expired batch for DELETE demo)
-- Dates use relative offsets from DATE('now') so expiration queries stay evergreen!
INSERT INTO Inventory (medicine_id, batch_number, quantity_in_stock, manufacture_date, expiry_date, shelf_location) VALUES
-- Valid / Healthy stock batches
(1,  'AUG-2026-A1',  60, DATE('now', '-120 days'), DATE('now', '+420 days'), 'A-01'),
(1,  'AUG-2025-B9',  14, DATE('now', '-340 days'), DATE('now', '+14 days'),  'A-01'), -- Expiring <30d
(2,  'PAR-2026-A2', 140, DATE('now', '-90 days'),  DATE('now', '+540 days'), 'B-02'),
(2,  'PAR-2025-C1',  22, DATE('now', '-320 days'), DATE('now', '+52 days'),  'B-02'), -- Expiring <90d
(3,  'MAJ-2026-A1',  55, DATE('now', '-100 days'), DATE('now', '+390 days'), 'B-04'),
(4,  'NOR-2026-A3',  20, DATE('now', '-110 days'), DATE('now', '+310 days'), 'C-01'), -- Low stock after sales
(5,  'GLU-2026-A1',  75, DATE('now', '-80 days'),  DATE('now', '+480 days'), 'C-03'),
(6,  'NEX-2025-D2',  18, DATE('now', '-330 days'), DATE('now', '+22 days'),  'D-01'), -- Expiring <30d + Low stock
(7,  'AER-2026-A1',  65, DATE('now', '-60 days'),  DATE('now', '+450 days'), 'D-04'),
(8,  'VEN-2026-A2',  15, DATE('now', '-140 days'), DATE('now', '+290 days'), 'E-01'), -- Low stock after sales
(9,  'DEV-2025-E1',  30, DATE('now', '-300 days'), DATE('now', '+74 days'),  'F-02'), -- Expiring <90d
(9,  'DEV-2026-F3',  80, DATE('now', '-50 days'),  DATE('now', '+510 days'), 'F-02'),
(10, 'RED-2026-A1',  48, DATE('now', '-70 days'),  DATE('now', '+365 days'), 'F-04'),
(11, 'CIP-2025-X1',  12, DATE('now', '-380 days'), DATE('now', '-18 days'),  'Q-01'), -- EXPIRED (Quarantine)
(11, 'CIP-2026-A2',  42, DATE('now', '-65 days'),  DATE('now', '+410 days'), 'A-03'),
(12, 'COR-2025-X2',   9, DATE('now', '-400 days'), DATE('now', '-42 days'),  'Q-02'), -- EXPIRED (Quarantine)
(12, 'COR-2026-A1',  95, DATE('now', '-45 days'),  DATE('now', '+560 days'), 'C-05'),
(7,  'AER-2025-B4',  16, DATE('now', '-345 days'), DATE('now', '+9 days'),   'D-04'), -- Expiring <30d
(3,  'MAJ-2024-Z0',   0, DATE('now', '-450 days'), DATE('now', '-90 days'),  'Q-99'); -- Empty expired batch (cleaned in DML DELETE)

-- Customers (10 active + 1 temporary demo customer cleaned in DML DELETE)
INSERT INTO Customers (first_name, last_name, national_id, phone, email, date_of_birth, insurance_provider, address) VALUES
('Zeynep',  'Aydin',    '10234567890', '+90-532-101-1101', 'zeynep.aydin@mail.com',    '1992-04-15', 'SGK',              'Kadikoy, Istanbul'),
('Emre',    'Ozturk',   '10234567891', '+90-533-101-1102', 'emre.ozturk@mail.com',     '1985-11-22', 'Allianz Saglik',   'Besiktas, Istanbul'),
('Fatma',   'Sahin',    '10234567892', '+90-535-101-1103', 'fatma.sahin@mail.com',     '1968-07-03', 'SGK',              'Uskudar, Istanbul'),
('Mehmet',  'Koc',      '10234567893', '+90-536-101-1104', 'mehmet.koc@mail.com',      '1974-01-29', 'Acibadem Sigorta', 'Sisli, Istanbul'),
('Ayse',    'Yildiz',   '10234567894', '+90-537-101-1105', 'ayse.yildiz@mail.com',     '1998-09-12', 'SGK',              'Atasehir, Istanbul'),
('Can',     'Polat',    '10234567895', '+90-538-101-1106', 'can.polat@mail.com',       '1990-02-18', 'None',             'Bakirkoy, Istanbul'),
('Deniz',   'Korkmaz',  '10234567896', '+90-539-101-1107', 'deniz.korkmaz@mail.com',   '1981-06-25', 'AXA Sigorta',      'Maltepe, Istanbul'),
('Hasan',   'Aksoy',    '10234567897', '+90-542-101-1108', 'hasan.aksoy@mail.com',     '1959-12-08', 'SGK',              'Fatih, Istanbul'),
('Buse',    'Cetin',    '10234567898', '+90-543-101-1109', 'buse.cetin@mail.com',      '2001-03-30', 'None',             'Sariyer, Istanbul'),
('Kerem',   'Gunes',    '10234567899', '+90-544-101-1110', 'kerem.gunes@mail.com',     '1977-08-14', 'SGK',              'Kartal, Istanbul'),
('Temp',    'Guest',    '99999999999', '+90-500-000-0000', 'temp.guest@mail.com',      '1995-01-01', 'None',             'Temporary Record');

-- Employees (4 staff: 2 Pharmacists + 2 Technicians -> Total & Disjoint EER!)
INSERT INTO Employees (first_name, last_name, email, phone, hire_date, salary, employee_type) VALUES
('Ahmet', 'Demir',  'ahmet.demir@pharmacore.com',  '+90-532-200-0001', '2021-03-01', 68000.00, 'Pharmacist'),
('Mehmet','Kaya',   'mehmet.kaya@pharmacore.com',  '+90-532-200-0002', '2022-07-15', 64000.00, 'Pharmacist'),
('Selin', 'Yilmaz', 'selin.yilmaz@pharmacore.com', '+90-532-200-0003', '2023-02-10', 34000.00, 'Technician'),
('Mert',  'Celik',  'mert.celik@pharmacore.com',   '+90-532-200-0004', '2023-09-05', 32500.00, 'Technician');

-- Pharmacists (Subclass rows for employee_id 1, 2)
INSERT INTO Pharmacists (employee_id, license_number, specialization, can_approve_controlled) VALUES
(1, 'PHARM-TR-4401', 'Clinical Pharmacy',  1),
(2, 'PHARM-TR-4402', 'Community Pharmacy', 1);

-- Pharmacy_Technicians (Subclass rows for employee_id 3, 4)
INSERT INTO Pharmacy_Technicians (employee_id, certification_code, shift_type, register_assigned) VALUES
(3, 'TECH-TR-8801', 'Morning', 'Counter-01'),
(4, 'TECH-TR-8802', 'Evening', 'Counter-02');

-- Prescriptions (8 operational + 1 cancelled demo prescription cleaned in DML DELETE)
INSERT INTO Prescriptions (prescription_code, customer_id, pharmacist_id, prescribing_doctor, issue_date, expiry_date, status, notes) VALUES
('RX-2026-1001', 1, 1, 'Dr. Hakan Bulut',    DATE('now', '-20 days'), DATE('now', '+10 days'), 'Dispensed', 'Complete full 7-day antibiotic course'),
('RX-2026-1002', 3, 1, 'Dr. Sibel Dogan',    DATE('now', '-16 days'), DATE('now', '+44 days'), 'Dispensed', 'Monitor blood pressure weekly'),
('RX-2026-1003', 4, 2, 'Dr. Kemal Ozkan',    DATE('now', '-12 days'), DATE('now', '+48 days'), 'Dispensed', 'Take metformin with evening meal'),
('RX-2026-1004', 8, 2, 'Dr. Nilufer Tekin',  DATE('now', '-8 days'),  DATE('now', '+52 days'), 'Dispensed', 'Gastric protection before breakfast'),
('RX-2026-1005', 2, 2, 'Dr. Cemal Yavuz',    DATE('now', '-4 days'),  DATE('now', '+26 days'), 'Pending',   'Asthma control rescue inhaler'),
('RX-2026-1006', 5, 1, 'Dr. Hakan Bulut',    DATE('now', '-2 days'),  DATE('now', '+28 days'), 'Pending',   'Acute sinusitis treatment'),
('RX-2026-1007', 10,1, 'Dr. Sibel Dogan',    DATE('now', '-45 days'), DATE('now', '-15 days'), 'Expired',   'Patient did not collect before expiry'),
('RX-2026-1008', 7, 2, 'Dr. Kemal Ozkan',    DATE('now', '-1 days'),  DATE('now', '+29 days'), 'Pending',   'Verify patient allergies before dispensing'),
('RX-2026-9999', 6, 1, 'Dr. Test Cancel',    DATE('now', '-3 days'),  DATE('now', '+10 days'), 'Cancelled', 'Duplicate prescription cancelled by clinic');

-- Prescription_Items (15 rows)
INSERT INTO Prescription_Items (prescription_id, medicine_id, prescribed_qty, dosage_instructions) VALUES
(1, 1, 2, '1 tablet every 12 hours after meals'),
(1, 2, 1, '1 tablet every 8 hours if fever > 38C'),
(2, 4, 3, '1 tablet once daily in the morning'),
(2, 12,2, '1 tablet daily after lunch'),
(3, 5, 3, '1 tablet twice daily with meals'),
(3, 6, 2, '1 capsule 30 min before breakfast'),
(4, 6, 2, '1 capsule daily for 30 days'),
(4, 4, 2, '1 tablet daily'),
(5, 8, 2, '2 puffs as needed for shortness of breath'),
(6, 1, 2, '1 tablet twice daily for 7 days'),
(6, 7, 1, '1 tablet at bedtime'),
(7, 11,1, '1 tablet every 12 hours for 5 days'),
(8, 5, 2, '1 tablet with dinner'),
(8, 9, 1, '10 drops weekly'),
(9, 2, 1, 'Cancelled duplicate line');

-- Sales (10 operational sales spanning This Year, This Month, and This Week — total_amount AUTO-COMPUTED by trigger!)
INSERT INTO Sales (customer_id, employee_id, prescription_id, sale_date, payment_method) VALUES
(1,    1, 1,    DATETIME('now', '-400 days'), 'Insurance'),
(3,    3, 2,    DATETIME('now', '-85 days'),  'Insurance'),
(4,    2, 3,    DATETIME('now', '-48 days'),  'Credit Card'),
(6,    4, NULL, DATETIME('now', '-22 days'),  'Cash'),
(8,    2, 4,    DATETIME('now', '-16 days'),  'Insurance'),
(2,    3, NULL, DATETIME('now', '-11 days'),  'Credit Card'),
(5,    4, NULL, DATETIME('now', '-5 days'),   'Debit Card'),
(NULL, 3, NULL, DATETIME('now', '-3 days'),   'Cash'),
(9,    1, NULL, DATETIME('now', '-2 days'),   'Credit Card'),
(10,   1, NULL, DATETIME('now', '-1 days'),   'Debit Card');

-- Sale_Items (18 operational items + 1 temporary item returned/deleted in DML DELETE)
-- Triggers automatically validate stock & expiry, deduct Inventory, and compute Sales.total_amount!
INSERT INTO Sale_Items (sale_id, inventory_id, quantity, unit_price) VALUES
(1,  1,  2, 145.50),
(1,  3,  1,  48.00),
(2,  6,  8, 110.00),
(2, 17,  2,  52.00),
(3,  7,  3,  86.50),
(3,  8,  4, 168.00),
(4,  3,  3,  48.00),
(4, 13,  2, 155.00),
(5,  8,  2, 168.00),
(5,  6,  2, 110.00),
(6,  5,  2,  72.00),
(6, 10,  4, 132.00),
(7,  9,  2,  95.00),
(7, 12,  3,  64.00),
(8,  3,  4,  48.00),
(9, 13,  3, 155.00),
(9, 12,  2,  64.00),
(10,15,  2, 124.00),
(10, 5,  1,  72.00); -- Temporary item removed in DELETE #4 to prove trg_restore_inventory_after_delete!

-- ----------------------------------------------------------------------------
-- SECTION 5: REQUIRED UPDATE (6) & DELETE (5) DML OPERATIONS
-- ----------------------------------------------------------------------------

-- UPDATE #1: Restock an inventory batch after receiving a supplier shipment
UPDATE Inventory
SET quantity_in_stock = quantity_in_stock + 25,
    last_updated      = CURRENT_TIMESTAMP
WHERE batch_number = 'PAR-2026-A2';

-- UPDATE #2: Adjust medicine unit price by +5% for inflation
UPDATE Medicines
SET unit_price = ROUND(unit_price * 1.05, 2)
WHERE barcode = '8699501000103';

-- UPDATE #3: Update customer insurance provider
UPDATE Customers
SET insurance_provider = 'Allianz Saglik'
WHERE national_id = '10234567895';

-- UPDATE #4: Annual salary raise for senior pharmacist
UPDATE Employees
SET salary = salary + 3500.00
WHERE email = 'ahmet.demir@pharmacore.com';

-- UPDATE #5: Relocate near-expiry batch to priority front-shelf
UPDATE Inventory
SET shelf_location = 'FRONT-EXP-01',
    last_updated   = CURRENT_TIMESTAMP
WHERE batch_number = 'AER-2025-B4';

-- UPDATE #6: Update prescription status note after pharmacist review
UPDATE Prescriptions
SET notes = 'Reviewed by pharmacist; ready for pickup'
WHERE prescription_code = 'RX-2026-1005';

-- DELETE #1: Remove cancelled prescription line item
DELETE FROM Prescription_Items
WHERE prescription_id = (SELECT prescription_id FROM Prescriptions WHERE prescription_code = 'RX-2026-9999');

-- DELETE #2: Remove cancelled duplicate prescription header
DELETE FROM Prescriptions
WHERE prescription_code = 'RX-2026-9999' AND status = 'Cancelled';

-- DELETE #3: Purge empty expired quarantine batch (quantity_in_stock = 0)
DELETE FROM Inventory
WHERE batch_number = 'MAJ-2024-Z0' AND quantity_in_stock = 0;

-- DELETE #4: Return a mistakenly scanned sale item (fires trg_restore_inventory_after_delete!)
DELETE FROM Sale_Items
WHERE sale_id = 10 AND inventory_id = 5;

-- DELETE #5: Remove temporary guest customer profile with no associated sales
DELETE FROM Customers
WHERE national_id = '99999999999';

-- ----------------------------------------------------------------------------
-- SECTION 6: 21 VERIFIED SQL SELECT QUERIES (Exceeds Minimum Requirements)
-- Includes: Basic (3), Expiration-Date (2), Inventory (2),
--           JOINs (6 >= 5), Aggregates (4 >= 3), Subqueries (4 >= 3)
-- ----------------------------------------------------------------------------

-- [Q1 - Basic SELECT] List all prescription-only medicines ordered by price descending
SELECT medicine_id, medicine_name, generic_name, category, strength, unit_price
FROM Medicines
WHERE requires_prescription = 1
ORDER BY unit_price DESC;

-- [Q2 - Basic SELECT] Search medicines by keyword or category (Analgesic / Vitamin)
SELECT barcode, medicine_name, category, dosage_form, unit_price
FROM Medicines
WHERE category IN ('Analgesic', 'Vitamin')
ORDER BY category, medicine_name;

-- [Q3 - Basic SELECT] List all insured customers sorted alphabetically
SELECT customer_id, first_name || ' ' || last_name AS full_name, phone, insurance_provider
FROM Customers
WHERE insurance_provider <> 'None'
ORDER BY last_name, first_name;

-- [Q4 - Expiration-Date Query #1 (Topic #11)] Already expired batches in quarantine/stock
SELECT i.batch_number, m.medicine_name, i.quantity_in_stock, i.expiry_date, i.shelf_location,
       CAST(JULIANDAY(DATE('now')) - JULIANDAY(i.expiry_date) AS INTEGER) AS days_past_expiry
FROM Inventory i
JOIN Medicines m ON i.medicine_id = m.medicine_id
WHERE i.expiry_date < DATE('now') AND i.quantity_in_stock > 0
ORDER BY i.expiry_date ASC;

-- [Q5 - Expiration-Date Query #2 (Topic #11)] Batches expiring within the next 90 days (via View)
SELECT medicine_name, batch_number, quantity_in_stock, expiry_date, days_until_expiry, expiry_status, supplier_name
FROM v_expiring_medicines;

-- [Q6 - Inventory Management #1 (Topic #11)] Low-stock & out-of-stock reorder alerts (via View)
SELECT medicine_name, category, usable_stock, reorder_level, stock_status, supplier_name
FROM v_inventory_status
WHERE stock_status IN ('Low Stock', 'Out of Stock')
ORDER BY usable_stock ASC;

-- [Q7 - Inventory Management #2 (Topic #11)] Complete inventory valuation by medicine
SELECT m.medicine_name, SUM(i.quantity_in_stock) AS valid_units, m.unit_price,
       ROUND(SUM(i.quantity_in_stock) * m.unit_price, 2) AS stock_value
FROM Inventory i
JOIN Medicines m ON i.medicine_id = m.medicine_id
WHERE i.expiry_date >= DATE('now')
GROUP BY m.medicine_id
ORDER BY stock_value DESC;

-- [Q8 - JOIN #1] Medicines with their Suppliers and total active batches
SELECT m.medicine_name, m.category, m.unit_price, s.supplier_name, s.city, COUNT(i.inventory_id) AS batches
FROM Medicines m
INNER JOIN Suppliers s ON m.supplier_id = s.supplier_id
LEFT JOIN Inventory i ON m.medicine_id = i.medicine_id
GROUP BY m.medicine_id
ORDER BY s.supplier_name, m.medicine_name;

-- [Q9 - JOIN #2] EER Subclass Join: Pharmacists and their clinical specializations
SELECT e.employee_id, e.first_name || ' ' || e.last_name AS pharmacist_name,
       e.email, e.salary, p.license_number, p.specialization, p.can_approve_controlled
FROM Employees e
INNER JOIN Pharmacists p ON e.employee_id = p.employee_id
ORDER BY e.salary DESC;

-- [Q10 - JOIN #3] EER Subclass Join: Pharmacy Technicians and shift assignments
SELECT e.employee_id, e.first_name || ' ' || e.last_name AS technician_name,
       t.certification_code, t.shift_type, t.register_assigned, e.hire_date
FROM Employees e
INNER JOIN Pharmacy_Technicians t ON e.employee_id = t.employee_id
ORDER BY t.shift_type;

-- [Q11 - JOIN #4] Detailed Prescription Line Items (4-table JOIN)
SELECT p.prescription_code, c.first_name || ' ' || c.last_name AS patient_name,
       p.prescribing_doctor, p.status, m.medicine_name, pi.prescribed_qty, pi.dosage_instructions
FROM Prescriptions p
JOIN Customers c ON p.customer_id = c.customer_id
JOIN Prescription_Items pi ON p.prescription_id = pi.prescription_id
JOIN Medicines m ON pi.medicine_id = m.medicine_id
ORDER BY p.prescription_code, m.medicine_name;

-- [Q12 - JOIN #5] Complete Sales Invoice Details (5-table JOIN via View)
SELECT sale_id, DATE(sale_date) AS sale_day, customer_name, employee_name,
       medicine_name, batch_number, quantity, unit_price, line_total
FROM v_sales_report
ORDER BY sale_id DESC, medicine_name;

-- [Q13 - JOIN #6] Unfulfilled (Pending) Prescriptions with Pharmacist Contact & Stock Check
SELECT p.prescription_code, c.first_name || ' ' || c.last_name AS patient_name,
       e.first_name || ' ' || e.last_name AS verifying_pharmacist,
       m.medicine_name, pi.prescribed_qty, vs.usable_stock
FROM Prescriptions p
JOIN Customers c ON p.customer_id = c.customer_id
JOIN Employees e ON p.pharmacist_id = e.employee_id
JOIN Prescription_Items pi ON p.prescription_id = pi.prescription_id
JOIN Medicines m ON pi.medicine_id = m.medicine_id
JOIN v_inventory_status vs ON m.medicine_id = vs.medicine_id
WHERE p.status = 'Pending'
ORDER BY p.issue_date ASC;

-- [Q14 - Aggregate #1 (Sales Report)] Revenue & Units Sold by Medicine Category (GROUP BY + HAVING)
SELECT m.category,
       COUNT(DISTINCT si.sale_id) AS sale_transactions,
       SUM(si.quantity) AS total_units_sold,
       ROUND(SUM(si.quantity * si.unit_price), 2) AS total_revenue,
       ROUND(AVG(si.unit_price), 2) AS avg_unit_price
FROM Sale_Items si
JOIN Inventory i ON si.inventory_id = i.inventory_id
JOIN Medicines m ON i.medicine_id = m.medicine_id
GROUP BY m.category
HAVING SUM(si.quantity * si.unit_price) >= 200
ORDER BY total_revenue DESC;

-- [Q15 - Aggregate #2 (Sales Report)] Sales Performance by Payment Method
SELECT payment_method,
       COUNT(sale_id) AS transaction_count,
       ROUND(SUM(total_amount), 2) AS total_revenue,
       ROUND(AVG(total_amount), 2) AS avg_basket_value,
       MAX(total_amount) AS largest_sale
FROM Sales
GROUP BY payment_method
ORDER BY total_revenue DESC;

-- [Q16 - Aggregate #3 (Sales Report)] Employee Sales Leaderboard
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.employee_type,
       COUNT(s.sale_id) AS sales_handled,
       ROUND(COALESCE(SUM(s.total_amount), 0), 2) AS revenue_generated
FROM Employees e
LEFT JOIN Sales s ON e.employee_id = s.employee_id
GROUP BY e.employee_id
ORDER BY revenue_generated DESC;

-- [Q17 - Aggregate #4 (Sales Report)] Top-Selling Medicines Ranked by Revenue
SELECT m.medicine_name, m.category,
       SUM(si.quantity) AS total_qty_sold,
       ROUND(SUM(si.quantity * si.unit_price), 2) AS total_revenue
FROM Sale_Items si
JOIN Inventory i ON si.inventory_id = i.inventory_id
JOIN Medicines m ON i.medicine_id = m.medicine_id
GROUP BY m.medicine_id
ORDER BY total_revenue DESC
LIMIT 5;

-- [Q18 - Subquery #1 (Correlated)] Medicines priced above their own category average
SELECT m.medicine_name, m.category, m.unit_price,
       (SELECT ROUND(AVG(m2.unit_price), 2)
        FROM Medicines m2
        WHERE m2.category = m.category) AS category_avg_price
FROM Medicines m
WHERE m.unit_price > (
    SELECT AVG(m2.unit_price)
    FROM Medicines m2
    WHERE m2.category = m.category
)
ORDER BY m.category, m.unit_price DESC;

-- [Q19 - Subquery #2 (Scalar)] Customers whose total spending exceeds the average customer spend
SELECT c.customer_id, c.first_name || ' ' || c.last_name AS customer_name,
       ROUND(SUM(s.total_amount), 2) AS total_spent
FROM Customers c
JOIN Sales s ON c.customer_id = s.customer_id
GROUP BY c.customer_id
HAVING SUM(s.total_amount) > (
    SELECT AVG(cust_total)
    FROM (
        SELECT SUM(total_amount) AS cust_total
        FROM Sales
        WHERE customer_id IS NOT NULL
        GROUP BY customer_id
    )
)
ORDER BY total_spent DESC;

-- [Q20 - Subquery #3 (NOT EXISTS)] Suppliers with ZERO expired inventory batches
SELECT s.supplier_id, s.supplier_name, s.city
FROM Suppliers s
WHERE NOT EXISTS (
    SELECT 1
    FROM Medicines m
    JOIN Inventory i ON m.medicine_id = i.medicine_id
    WHERE m.supplier_id = s.supplier_id
      AND i.expiry_date < DATE('now')
      AND i.quantity_in_stock > 0
)
ORDER BY s.supplier_name;

-- [Q21 - Subquery #4 (IN / Subquery)] Customers who have a Pending prescription not yet linked to a Sale
SELECT c.customer_id, c.first_name || ' ' || c.last_name AS customer_name, c.phone
FROM Customers c
WHERE c.customer_id IN (
    SELECT p.customer_id
    FROM Prescriptions p
    WHERE p.status = 'Pending'
      AND p.prescription_id NOT IN (
          SELECT prescription_id FROM Sales WHERE prescription_id IS NOT NULL
      )
)
ORDER BY customer_name;
