# PharmaCore — Pharmacy Management Database System

**Course Reference:** *Fundamentals of Database Systems* (Elmasri & Navathe, 7th Edition) — **Topic #11**  
**Prepared By:** Ömer Eren Özoğlu (`251504001`) & Dilara Arıkan (`231504005`)

## Overview
A streamlined, 3NF/BCNF normalized **Pharmacy Management Database System** built with **Python 3**, **Flask**, and **SQLite 3** (direct parameterized SQL, zero ORM).

- **11 Normalized Tables (3NF/BCNF):** 7 core entities + 2 M:N junctions + 2 EER subclasses (`Pharmacists`, `Pharmacy_Technicians`).
- **4 SQL Views & 4 SQL Triggers:** Automatic expired-batch/overselling blocking, stock deduction, receipt total computation, and return restoration.
- **21 Verified SQL Queries:** Basic, Expiration-Date, Inventory, 6 JOINs, 4 Aggregates (`GROUP BY`/`HAVING`), and 4 Subqueries.
- **6-Page End-User Web App:** Dashboard, Unified Inventory & Expiry (filter/sort/dispose), Multi-Drug Prescriptions (with FEFO auto-sale), Point of Sale, Period Sales Reports (Week/Month/Year), and Smart Reports Center.
- **17 / 17 Automated Tests Passing.**

## Project Structure
```text
Pharmacy_Management_Project/
├── Database.sql                  # Full SQLite DDL, 4 Views, 4 Triggers, Sample Data, DML & 21 Queries
├── pharmacy.db                   # Pre-built SQLite database
├── Project_Report.pdf            # Technical report (ER/EER, 3NF proof, SQL, screenshots, 17/17 tests)
├── Presentation.pptx             # 9-slide presentation
├── README.md                     # Setup & project overview
├── Diagrams/                     # ER_Diagram.png, EER_Diagram.png, Relational_Schema.png
├── Screenshots/                  # 6 screenshots matching the 6 web app modules
├── Test_Cases/                   # Test_Cases_and_Results.md (17/17 PASS)
└── Source_Code/
    ├── app.py                    # Flask web server & direct SQLite queries
    ├── init_db.py                # Rebuilds pharmacy.db cleanly from Database.sql
    ├── run_tests.py              # Runs all 17 automated tests
    ├── requirements.txt          # flask
    └── templates/                # base.html + 6 page templates
```

## Quick Start
```bash
pip install -r Source_Code/requirements.txt
python Source_Code/app.py
```
Open **http://127.0.0.1:5050** in your browser.

### Optional Utility Commands
```bash
# Reset database to clean initial state
python Source_Code/init_db.py

# Run all 17 automated verification tests
python Source_Code/run_tests.py
```
