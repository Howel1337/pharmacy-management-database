-- ============================================================================
-- PHARMACY MANAGEMENT DATABASE SYSTEM — MYSQL 8.0+ COMPATIBLE SCRIPT
-- Course Reference: Fundamentals of Database Systems (Elmasri & Navathe, 7th Ed.)
-- Topic #11: Pharmacy Management Database
-- ============================================================================

CREATE DATABASE IF NOT EXISTS pharmacy_management
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;
USE pharmacy_management;

SET FOREIGN_KEY_CHECKS = 0;
DROP VIEW IF EXISTS v_prescription_overview;
DROP VIEW IF EXISTS v_sales_report;
DROP VIEW IF EXISTS v_inventory_status;
DROP VIEW IF EXISTS v_expiring_medicines;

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
SET FOREIGN_KEY_CHECKS = 1;

-- ----------------------------------------------------------------------------
-- SECTION 1: DDL — 11 NORMALIZED TABLES (3NF / BCNF)
-- ----------------------------------------------------------------------------

CREATE TABLE Suppliers (
    supplier_id     INT AUTO_INCREMENT PRIMARY KEY,
    supplier_name   VARCHAR(120) NOT NULL,
    contact_person  VARCHAR(100) NOT NULL,
    phone           VARCHAR(25)  NOT NULL,
    email           VARCHAR(120) NOT NULL UNIQUE,
    city            VARCHAR(60)  NOT NULL,
    address         TEXT         NOT NULL
) ENGINE=InnoDB;

CREATE TABLE Medicines (
    medicine_id           INT AUTO_INCREMENT PRIMARY KEY,
    barcode               VARCHAR(40)   NOT NULL UNIQUE,
    medicine_name         VARCHAR(120)  NOT NULL,
    generic_name          VARCHAR(120)  NOT NULL,
    category              VARCHAR(60)   NOT NULL,
    dosage_form           VARCHAR(40)   NOT NULL,
    strength              VARCHAR(40)   NOT NULL,
    unit_price            DECIMAL(10,2) NOT NULL CHECK (unit_price > 0),
    requires_prescription TINYINT(1)    NOT NULL DEFAULT 0 CHECK (requires_prescription IN (0, 1)),
    reorder_level         INT           NOT NULL DEFAULT 20 CHECK (reorder_level >= 0),
    supplier_id           INT           NOT NULL,
    CONSTRAINT fk_med_supplier FOREIGN KEY (supplier_id)
        REFERENCES Suppliers(supplier_id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE Inventory (
    inventory_id      INT AUTO_INCREMENT PRIMARY KEY,
    medicine_id       INT         NOT NULL,
    batch_number      VARCHAR(50) NOT NULL,
    quantity_in_stock INT         NOT NULL CHECK (quantity_in_stock >= 0),
    manufacture_date  DATE        NOT NULL,
    expiry_date       DATE        NOT NULL,
    shelf_location    VARCHAR(30) NOT NULL,
    last_updated      TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uq_med_batch (medicine_id, batch_number),
    CHECK (expiry_date > manufacture_date),
    CONSTRAINT fk_inv_medicine FOREIGN KEY (medicine_id)
        REFERENCES Medicines(medicine_id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE Customers (
    customer_id        INT AUTO_INCREMENT PRIMARY KEY,
    first_name         VARCHAR(60)  NOT NULL,
    last_name          VARCHAR(60)  NOT NULL,
    national_id        VARCHAR(20)  NOT NULL UNIQUE,
    phone              VARCHAR(25)  NOT NULL,
    email              VARCHAR(120) UNIQUE,
    date_of_birth      DATE         NOT NULL,
    insurance_provider VARCHAR(80)  DEFAULT 'None',
    address            TEXT
) ENGINE=InnoDB;

CREATE TABLE Employees (
    employee_id   INT AUTO_INCREMENT PRIMARY KEY,
    first_name    VARCHAR(60)   NOT NULL,
    last_name     VARCHAR(60)   NOT NULL,
    email         VARCHAR(120)  NOT NULL UNIQUE,
    phone         VARCHAR(25)   NOT NULL,
    hire_date     DATE          NOT NULL,
    salary        DECIMAL(10,2) NOT NULL CHECK (salary > 0),
    employee_type VARCHAR(20)   NOT NULL CHECK (employee_type IN ('Pharmacist', 'Technician'))
) ENGINE=InnoDB;

CREATE TABLE Pharmacists (
    employee_id            INT PRIMARY KEY,
    license_number         VARCHAR(40) NOT NULL UNIQUE,
    specialization         VARCHAR(80) NOT NULL,
    can_approve_controlled TINYINT(1)  NOT NULL DEFAULT 1 CHECK (can_approve_controlled IN (0, 1)),
    CONSTRAINT fk_pharm_emp FOREIGN KEY (employee_id)
        REFERENCES Employees(employee_id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE Pharmacy_Technicians (
    employee_id        INT PRIMARY KEY,
    certification_code VARCHAR(40) NOT NULL UNIQUE,
    shift_type         VARCHAR(20) NOT NULL CHECK (shift_type IN ('Morning', 'Evening', 'Night', 'Rotating')),
    register_assigned  VARCHAR(20) NOT NULL,
    CONSTRAINT fk_tech_emp FOREIGN KEY (employee_id)
        REFERENCES Employees(employee_id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE Prescriptions (
    prescription_id    INT AUTO_INCREMENT PRIMARY KEY,
    prescription_code  VARCHAR(30)  NOT NULL UNIQUE,
    customer_id        INT          NOT NULL,
    pharmacist_id      INT          NOT NULL,
    prescribing_doctor VARCHAR(100) NOT NULL,
    issue_date         DATE         NOT NULL,
    expiry_date        DATE         NOT NULL,
    status             VARCHAR(20)  NOT NULL DEFAULT 'Pending'
                       CHECK (status IN ('Pending', 'Dispensed', 'Expired', 'Cancelled')),
    notes              TEXT,
    CHECK (expiry_date >= issue_date),
    CONSTRAINT fk_rx_cust FOREIGN KEY (customer_id)
        REFERENCES Customers(customer_id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_rx_pharm FOREIGN KEY (pharmacist_id)
        REFERENCES Pharmacists(employee_id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE Prescription_Items (
    prescription_id     INT          NOT NULL,
    medicine_id         INT          NOT NULL,
    prescribed_qty      INT          NOT NULL CHECK (prescribed_qty > 0),
    dosage_instructions VARCHAR(180) NOT NULL,
    PRIMARY KEY (prescription_id, medicine_id),
    CONSTRAINT fk_rxi_rx FOREIGN KEY (prescription_id)
        REFERENCES Prescriptions(prescription_id) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_rxi_med FOREIGN KEY (medicine_id)
        REFERENCES Medicines(medicine_id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE Sales (
    sale_id         INT AUTO_INCREMENT PRIMARY KEY,
    customer_id     INT           NULL,
    employee_id     INT           NOT NULL,
    prescription_id INT           NULL UNIQUE,
    sale_date       DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    payment_method  VARCHAR(30)   NOT NULL CHECK (payment_method IN ('Cash', 'Credit Card', 'Debit Card', 'Insurance')),
    total_amount    DECIMAL(10,2) NOT NULL DEFAULT 0.00 CHECK (total_amount >= 0),
    CONSTRAINT fk_sale_cust FOREIGN KEY (customer_id)
        REFERENCES Customers(customer_id) ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_sale_emp FOREIGN KEY (employee_id)
        REFERENCES Employees(employee_id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_sale_rx FOREIGN KEY (prescription_id)
        REFERENCES Prescriptions(prescription_id) ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE Sale_Items (
    sale_item_id INT AUTO_INCREMENT PRIMARY KEY,
    sale_id      INT           NOT NULL,
    inventory_id INT           NOT NULL,
    quantity     INT           NOT NULL CHECK (quantity > 0),
    unit_price   DECIMAL(10,2) NOT NULL CHECK (unit_price > 0),
    CONSTRAINT fk_si_sale FOREIGN KEY (sale_id)
        REFERENCES Sales(sale_id) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_si_inv FOREIGN KEY (inventory_id)
        REFERENCES Inventory(inventory_id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE INDEX idx_inventory_expiry   ON Inventory(expiry_date);
CREATE INDEX idx_inventory_medicine ON Inventory(medicine_id);
CREATE INDEX idx_sales_date         ON Sales(sale_date);
CREATE INDEX idx_medicines_category ON Medicines(category);

-- ----------------------------------------------------------------------------
-- SECTION 2: VIEWS
-- ----------------------------------------------------------------------------

CREATE VIEW v_expiring_medicines AS
SELECT
    i.inventory_id,
    m.medicine_id,
    m.medicine_name,
    m.category,
    i.batch_number,
    i.quantity_in_stock,
    i.expiry_date,
    DATEDIFF(i.expiry_date, CURDATE()) AS days_until_expiry,
    CASE
        WHEN i.expiry_date < CURDATE() THEN 'Expired'
        WHEN i.expiry_date <= DATE_ADD(CURDATE(), INTERVAL 30 DAY) THEN 'Critical (<30d)'
        WHEN i.expiry_date <= DATE_ADD(CURDATE(), INTERVAL 90 DAY) THEN 'Warning (<90d)'
        ELSE 'Valid'
    END AS expiry_status,
    i.shelf_location,
    s.supplier_name,
    s.phone AS supplier_phone
FROM Inventory i
JOIN Medicines m ON i.medicine_id = m.medicine_id
JOIN Suppliers s ON m.supplier_id = s.supplier_id
WHERE i.expiry_date <= DATE_ADD(CURDATE(), INTERVAL 90 DAY)
  AND i.quantity_in_stock > 0
ORDER BY i.expiry_date ASC;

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
    COALESCE(SUM(CASE WHEN i.expiry_date >= CURDATE() THEN i.quantity_in_stock ELSE 0 END), 0) AS usable_stock,
    COALESCE(SUM(CASE WHEN i.expiry_date < CURDATE() THEN i.quantity_in_stock ELSE 0 END), 0)  AS expired_stock,
    COUNT(i.inventory_id) AS batch_count,
    MIN(CASE WHEN i.quantity_in_stock > 0 AND i.expiry_date >= CURDATE() THEN i.expiry_date END) AS nearest_valid_expiry,
    CASE
        WHEN COALESCE(SUM(CASE WHEN i.expiry_date >= CURDATE() THEN i.quantity_in_stock ELSE 0 END), 0) = 0 THEN 'Out of Stock'
        WHEN COALESCE(SUM(CASE WHEN i.expiry_date >= CURDATE() THEN i.quantity_in_stock ELSE 0 END), 0) <= m.reorder_level THEN 'Low Stock'
        ELSE 'In Stock'
    END AS stock_status
FROM Medicines m
JOIN Suppliers s ON m.supplier_id = s.supplier_id
LEFT JOIN Inventory i ON m.medicine_id = i.medicine_id
GROUP BY m.medicine_id, m.barcode, m.medicine_name, m.generic_name, m.category,
         m.unit_price, m.requires_prescription, m.reorder_level, s.supplier_name;

CREATE VIEW v_sales_report AS
SELECT
    sa.sale_id,
    sa.sale_date,
    sa.payment_method,
    COALESCE(CONCAT(c.first_name, ' ', c.last_name), 'Walk-in Customer') AS customer_name,
    CONCAT(e.first_name, ' ', e.last_name) AS employee_name,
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

CREATE VIEW v_prescription_overview AS
SELECT
    p.prescription_id,
    p.prescription_code,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    c.insurance_provider,
    CONCAT(e.first_name, ' ', e.last_name) AS pharmacist_name,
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
GROUP BY p.prescription_id, p.prescription_code, c.first_name, c.last_name,
         c.insurance_provider, e.first_name, e.last_name, ph.license_number,
         p.prescribing_doctor, p.issue_date, p.expiry_date, p.status;

-- ----------------------------------------------------------------------------
-- SECTION 3: TRIGGERS (MYSQL DELIMITER SYNTAX)
-- ----------------------------------------------------------------------------

DELIMITER //

CREATE TRIGGER trg_validate_sale_stock_and_expiry
BEFORE INSERT ON Sale_Items
FOR EACH ROW
BEGIN
    DECLARE v_stock INT;
    DECLARE v_expiry DATE;
    SELECT quantity_in_stock, expiry_date INTO v_stock, v_expiry
    FROM Inventory WHERE inventory_id = NEW.inventory_id;

    IF v_stock < NEW.quantity THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'TRIGGER ERROR: Insufficient inventory stock for selected batch.';
    END IF;
    IF v_expiry < CURDATE() THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'TRIGGER ERROR: Cannot sell an expired medicine batch.';
    END IF;
END //

CREATE TRIGGER trg_deduct_inventory_after_sale
AFTER INSERT ON Sale_Items
FOR EACH ROW
BEGIN
    UPDATE Inventory
    SET quantity_in_stock = quantity_in_stock - NEW.quantity,
        last_updated = CURRENT_TIMESTAMP
    WHERE inventory_id = NEW.inventory_id;
END //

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
END //

CREATE TRIGGER trg_restore_inventory_after_delete
AFTER DELETE ON Sale_Items
FOR EACH ROW
BEGIN
    UPDATE Inventory
    SET quantity_in_stock = quantity_in_stock + OLD.quantity,
        last_updated = CURRENT_TIMESTAMP
    WHERE inventory_id = OLD.inventory_id;

    UPDATE Sales
    SET total_amount = (
        SELECT ROUND(COALESCE(SUM(quantity * unit_price), 0), 2)
        FROM Sale_Items
        WHERE sale_id = OLD.sale_id
    )
    WHERE sale_id = OLD.sale_id;
END //

DELIMITER ;

-- ----------------------------------------------------------------------------
-- SECTION 4: SAMPLE DATA (INSERT STATEMENTS)
-- ----------------------------------------------------------------------------

INSERT INTO Suppliers (supplier_name, contact_person, phone, email, city, address) VALUES
('Anatolia Pharma Wholesale', 'Kemal Aydin',    '+90-212-555-0101', 'orders@anatoliapharma.com',  'Istanbul', 'Organize Sanayi Bolgesi No:14, Basaksehir'),
('MediCore Distribution',     'Burcu Sahin',    '+90-312-555-0102', 'supply@medicoredist.com',    'Ankara',   'Ostim Teknokent Cad. No:28, Yenimahalle'),
('BioNova Pharmaceuticals',   'Volkan Ozdemir', '+90-232-555-0103', 'sales@bionovapharma.com',    'Izmir',    'Kemalpasa Lojistik Merkezi Blok B'),
('EuroHealth MedSupply',      'Elif Arslan',    '+90-216-555-0104', 'contact@eurohealthmed.com',  'Istanbul', 'Tuzla Serbest Bolge No:9'),
('VitaLine Laboratories',     'Hakan Polat',    '+90-224-555-0105', 'info@vitalinelabs.com',      'Bursa',    'Nilufer Saglik Bulvari No:42');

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

INSERT INTO Inventory (medicine_id, batch_number, quantity_in_stock, manufacture_date, expiry_date, shelf_location) VALUES
(1,  'AUG-2026-A1',  60, DATE_SUB(CURDATE(), INTERVAL 120 DAY), DATE_ADD(CURDATE(), INTERVAL 420 DAY), 'A-01'),
(1,  'AUG-2025-B9',  14, DATE_SUB(CURDATE(), INTERVAL 340 DAY), DATE_ADD(CURDATE(), INTERVAL 14 DAY),  'A-01'),
(2,  'PAR-2026-A2', 140, DATE_SUB(CURDATE(), INTERVAL 90 DAY),  DATE_ADD(CURDATE(), INTERVAL 540 DAY), 'B-02'),
(2,  'PAR-2025-C1',  22, DATE_SUB(CURDATE(), INTERVAL 320 DAY), DATE_ADD(CURDATE(), INTERVAL 52 DAY),  'B-02'),
(3,  'MAJ-2026-A1',  55, DATE_SUB(CURDATE(), INTERVAL 100 DAY), DATE_ADD(CURDATE(), INTERVAL 390 DAY), 'B-04'),
(4,  'NOR-2026-A3',  20, DATE_SUB(CURDATE(), INTERVAL 110 DAY), DATE_ADD(CURDATE(), INTERVAL 310 DAY), 'C-01'),
(5,  'GLU-2026-A1',  75, DATE_SUB(CURDATE(), INTERVAL 80 DAY),  DATE_ADD(CURDATE(), INTERVAL 480 DAY), 'C-03'),
(6,  'NEX-2025-D2',  18, DATE_SUB(CURDATE(), INTERVAL 330 DAY), DATE_ADD(CURDATE(), INTERVAL 22 DAY),  'D-01'),
(7,  'AER-2026-A1',  65, DATE_SUB(CURDATE(), INTERVAL 60 DAY),  DATE_ADD(CURDATE(), INTERVAL 450 DAY), 'D-04'),
(8,  'VEN-2026-A2',  15, DATE_SUB(CURDATE(), INTERVAL 140 DAY), DATE_ADD(CURDATE(), INTERVAL 290 DAY), 'E-01'),
(9,  'DEV-2025-E1',  30, DATE_SUB(CURDATE(), INTERVAL 300 DAY), DATE_ADD(CURDATE(), INTERVAL 74 DAY),  'F-02'),
(9,  'DEV-2026-F3',  80, DATE_SUB(CURDATE(), INTERVAL 50 DAY),  DATE_ADD(CURDATE(), INTERVAL 510 DAY), 'F-02'),
(10, 'RED-2026-A1',  48, DATE_SUB(CURDATE(), INTERVAL 70 DAY),  DATE_ADD(CURDATE(), INTERVAL 365 DAY), 'F-04'),
(11, 'CIP-2025-X1',  12, DATE_SUB(CURDATE(), INTERVAL 380 DAY), DATE_SUB(CURDATE(), INTERVAL 18 DAY),  'Q-01'),
(11, 'CIP-2026-A2',  42, DATE_SUB(CURDATE(), INTERVAL 65 DAY),  DATE_ADD(CURDATE(), INTERVAL 410 DAY), 'A-03'),
(12, 'COR-2025-X2',   9, DATE_SUB(CURDATE(), INTERVAL 400 DAY), DATE_SUB(CURDATE(), INTERVAL 42 DAY),  'Q-02'),
(12, 'COR-2026-A1',  95, DATE_SUB(CURDATE(), INTERVAL 45 DAY),  DATE_ADD(CURDATE(), INTERVAL 560 DAY), 'C-05'),
(7,  'AER-2025-B4',  16, DATE_SUB(CURDATE(), INTERVAL 345 DAY), DATE_ADD(CURDATE(), INTERVAL 9 DAY),   'D-04'),
(3,  'MAJ-2024-Z0',   0, DATE_SUB(CURDATE(), INTERVAL 450 DAY), DATE_SUB(CURDATE(), INTERVAL 90 DAY),  'Q-99');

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

INSERT INTO Employees (first_name, last_name, email, phone, hire_date, salary, employee_type) VALUES
('Ahmet', 'Demir',  'ahmet.demir@pharmacore.com',  '+90-532-200-0001', '2021-03-01', 68000.00, 'Pharmacist'),
('Mehmet','Kaya',   'mehmet.kaya@pharmacore.com',  '+90-532-200-0002', '2022-07-15', 64000.00, 'Pharmacist'),
('Selin', 'Yilmaz', 'selin.yilmaz@pharmacore.com', '+90-532-200-0003', '2023-02-10', 34000.00, 'Technician'),
('Mert',  'Celik',  'mert.celik@pharmacore.com',   '+90-532-200-0004', '2023-09-05', 32500.00, 'Technician');

INSERT INTO Pharmacists (employee_id, license_number, specialization, can_approve_controlled) VALUES
(1, 'PHARM-TR-4401', 'Clinical Pharmacy',  1),
(2, 'PHARM-TR-4402', 'Community Pharmacy', 1);

INSERT INTO Pharmacy_Technicians (employee_id, certification_code, shift_type, register_assigned) VALUES
(3, 'TECH-TR-8801', 'Morning', 'Counter-01'),
(4, 'TECH-TR-8802', 'Evening', 'Counter-02');

INSERT INTO Prescriptions (prescription_code, customer_id, pharmacist_id, prescribing_doctor, issue_date, expiry_date, status, notes) VALUES
('RX-2026-1001', 1, 1, 'Dr. Hakan Bulut',    DATE_SUB(CURDATE(), INTERVAL 20 DAY), DATE_ADD(CURDATE(), INTERVAL 10 DAY), 'Dispensed', 'Complete full 7-day antibiotic course'),
('RX-2026-1002', 3, 1, 'Dr. Sibel Dogan',    DATE_SUB(CURDATE(), INTERVAL 16 DAY), DATE_ADD(CURDATE(), INTERVAL 44 DAY), 'Dispensed', 'Monitor blood pressure weekly'),
('RX-2026-1003', 4, 2, 'Dr. Kemal Ozkan',    DATE_SUB(CURDATE(), INTERVAL 12 DAY), DATE_ADD(CURDATE(), INTERVAL 48 DAY), 'Dispensed', 'Take metformin with evening meal'),
('RX-2026-1004', 8, 2, 'Dr. Nilufer Tekin',  DATE_SUB(CURDATE(), INTERVAL 8 DAY),  DATE_ADD(CURDATE(), INTERVAL 52 DAY), 'Dispensed', 'Gastric protection before breakfast'),
('RX-2026-1005', 2, 2, 'Dr. Cemal Yavuz',    DATE_SUB(CURDATE(), INTERVAL 4 DAY),  DATE_ADD(CURDATE(), INTERVAL 26 DAY), 'Pending',   'Asthma control rescue inhaler'),
('RX-2026-1006', 5, 1, 'Dr. Hakan Bulut',    DATE_SUB(CURDATE(), INTERVAL 2 DAY),  DATE_ADD(CURDATE(), INTERVAL 28 DAY), 'Pending',   'Acute sinusitis treatment'),
('RX-2026-1007', 10,1, 'Dr. Sibel Dogan',    DATE_SUB(CURDATE(), INTERVAL 45 DAY), DATE_SUB(CURDATE(), INTERVAL 15 DAY), 'Expired',   'Patient did not collect before expiry'),
('RX-2026-1008', 7, 2, 'Dr. Kemal Ozkan',    DATE_SUB(CURDATE(), INTERVAL 1 DAY),  DATE_ADD(CURDATE(), INTERVAL 29 DAY), 'Pending',   'Verify patient allergies before dispensing'),
('RX-2026-9999', 6, 1, 'Dr. Test Cancel',    DATE_SUB(CURDATE(), INTERVAL 3 DAY),  DATE_ADD(CURDATE(), INTERVAL 10 DAY), 'Cancelled', 'Duplicate prescription cancelled by clinic');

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

INSERT INTO Sales (customer_id, employee_id, prescription_id, sale_date, payment_method) VALUES
(1,    1, 1,    DATE_SUB(NOW(), INTERVAL 400 DAY), 'Insurance'),
(3,    3, 2,    DATE_SUB(NOW(), INTERVAL 85 DAY),  'Insurance'),
(4,    2, 3,    DATE_SUB(NOW(), INTERVAL 48 DAY),  'Credit Card'),
(6,    4, NULL, DATE_SUB(NOW(), INTERVAL 22 DAY),  'Cash'),
(8,    2, 4,    DATE_SUB(NOW(), INTERVAL 16 DAY),  'Insurance'),
(2,    3, NULL, DATE_SUB(NOW(), INTERVAL 11 DAY),  'Credit Card'),
(5,    4, NULL, DATE_SUB(NOW(), INTERVAL 5 DAY),   'Debit Card'),
(NULL, 3, NULL, DATE_SUB(NOW(), INTERVAL 3 DAY),   'Cash'),
(9,    1, NULL, DATE_SUB(NOW(), INTERVAL 2 DAY),   'Credit Card'),
(10,   1, NULL, DATE_SUB(NOW(), INTERVAL 1 DAY),   'Debit Card');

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
(10, 5,  1,  72.00);

-- ----------------------------------------------------------------------------
-- SECTION 5: UPDATE (6) & DELETE (5) DML OPERATIONS
-- ----------------------------------------------------------------------------
UPDATE Inventory SET quantity_in_stock = quantity_in_stock + 25 WHERE batch_number = 'PAR-2026-A2';
UPDATE Medicines SET unit_price = ROUND(unit_price * 1.05, 2) WHERE barcode = '8699501000103';
UPDATE Customers SET insurance_provider = 'Allianz Saglik' WHERE national_id = '10234567895';
UPDATE Employees SET salary = salary + 3500.00 WHERE email = 'ahmet.demir@pharmacore.com';
UPDATE Inventory SET shelf_location = 'FRONT-EXP-01' WHERE batch_number = 'AER-2025-B4';
UPDATE Prescriptions SET notes = 'Reviewed by pharmacist; ready for pickup' WHERE prescription_code = 'RX-2026-1005';

DELETE FROM Prescription_Items WHERE prescription_id = (SELECT prescription_id FROM Prescriptions WHERE prescription_code = 'RX-2026-9999');
DELETE FROM Prescriptions WHERE prescription_code = 'RX-2026-9999' AND status = 'Cancelled';
DELETE FROM Inventory WHERE batch_number = 'MAJ-2024-Z0' AND quantity_in_stock = 0;
DELETE FROM Sale_Items WHERE sale_id = 10 AND inventory_id = 5;
DELETE FROM Customers WHERE national_id = '99999999999';

-- ----------------------------------------------------------------------------
-- SECTION 6: SAMPLE ANALYTICAL QUERIES (MYSQL SYNTAX)
-- ----------------------------------------------------------------------------
SELECT * FROM v_expiring_medicines;
SELECT * FROM v_inventory_status WHERE stock_status IN ('Low Stock', 'Out of Stock');
SELECT m.category, COUNT(DISTINCT si.sale_id) AS sales, SUM(si.quantity) AS units,
       ROUND(SUM(si.quantity * si.unit_price), 2) AS revenue
FROM Sale_Items si
JOIN Inventory i ON si.inventory_id = i.inventory_id
JOIN Medicines m ON i.medicine_id = m.medicine_id
GROUP BY m.category
HAVING SUM(si.quantity * si.unit_price) >= 200
ORDER BY revenue DESC;
