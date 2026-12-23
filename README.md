# Pharmacy Management Database System (PharmaCore DB)

**Course Reference:** *Fundamentals of Database Systems* (Elmasri & Navathe, 7th Edition) — **Project Topic #11**

## 1. Project Overview
A complete, 3NF/BCNF normalized **Pharmacy Management Database System** featuring conceptual ER/EER modeling, batch-level inventory & expiration-date tracking, automated SQL inventory triggers, analytical sales reports, 21 verified SQL queries, automated test coverage (17/17 PASS), and a live zero-setup Flask web application.

## 2. Folder Structure
```
Pharmacy_Management_Project/
├── Database.sql                  # Full SQLite DDL, 4 Views, 4 Triggers, Sample Data, 6 UPDATE, 5 DELETE, 21 SELECT
├── Database_MySQL.sql            # Full MySQL 8.0+ compatible SQL script
├── pharmacy.db                   # Pre-built, populated SQLite database
├── Project_Report.pdf            # Complete technical report with diagrams, 3NF proof, SQL, tests & screenshots
├── Presentation.pptx             # 9-slide fast widescreen presentation (with Ömer & Dilara TR speaker notes)
├── README.md / README.pdf        # Setup and execution guide
├── PROJE_REHBERI_VE_SUNUM_ANLATIMI_TR.md # Complete Turkish architecture, directory map & live web demo guide
├── Diagrams/                     # ER_Diagram, EER_Diagram, Relational_Schema (SVG & PNG)
├── Screenshots/                  # 7 live high-DPI screenshots of all web app modules
├── Test_Cases/                   # Test_Cases_and_Results.md & test_results.json (17/17 PASS)
└── Source_Code/
    ├── app.py                    # Flask web application (7 modules + live SQL Console)
    ├── init_db.py                # Rebuilds pharmacy.db cleanly from Database.sql
    ├── run_tests.py              # Runs all 15 automated database & application tests
    ├── requirements.txt          # Python dependencies (flask)
    └── templates/                # Offline-capable HTML/CSS UI templates
```

## 3. Quick Start (Run in 30 Seconds)

### Prerequisites
- Python 3.9+ (tested on Python 3.13)
- `flask` (`pip install -r Source_Code/requirements.txt`)

### Step 1 — Rebuild or Reset the Database (Optional; `pharmacy.db` is pre-built)
```bash
python Source_Code/init_db.py
```

### Step 2 — Run the Automated Test Suite (17/17 Verification)
```bash
python Source_Code/run_tests.py
```

### Step 3 — Launch the Live Web Application
```bash
python Source_Code/app.py
```
Open **http://127.0.0.1:5050** in your browser.

## 4. Using the MySQL Version (Optional)
If evaluating on MySQL 8.0+:
```bash
mysql -u root -p < Database_MySQL.sql
```

## 5. Student Submission Checklist Verification
- [x] Problem Description & System Requirements (`Project_Report.pdf`)
- [x] ER Diagram & EER Diagram (`Diagrams/ER_Diagram.png`, `Diagrams/EER_Diagram.png`)
- [x] Relational Schema with PK/FK/UNIQUE/CHECK/NOT NULL (`Diagrams/Relational_Schema.png`)
- [x] Normalization up to 3NF & BCNF (`Project_Report.pdf` Section 5)
- [x] SQL Database & Sample Data (`Database.sql`, `Database_MySQL.sql`, `pharmacy.db`)
- [x] Minimum SQL Requirements: 100+ INSERT, 6 UPDATE, 5 DELETE, 21 SELECT (6 JOIN, 4 Aggregate, 4 Subquery), 4 Views, 4 Triggers
- [x] Live Application Interface (`Source_Code/app.py`)
- [x] Test Cases & Results (`Test_Cases/Test_Cases_and_Results.md` — 17/17 PASS)
- [x] Screenshots (`Screenshots/01..07*.png`)
- [x] Final Technical Report (`Project_Report.pdf`) & Presentation (`Presentation.pptx`)
