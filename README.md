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
├── README.md
├── Database/                           # Database schema, builder & SQLite file
│   ├── Database.sql                    # Full SQLite DDL, 4 Views, 4 Triggers, Sample Data, DML & 21 Queries
│   ├── init_db.py                      # Rebuilds pharmacy.db cleanly from Database.sql
│   └── pharmacy.db                     # Pre-built SQLite database
├── Source_Code/                        # Flask Web Application (Backend + Separated Frontend)
│   ├── app.py                          # Python + Flask backend & direct SQLite queries
│   ├── static/
│   │   ├── css/style.css               # All stylesheets (separated from HTML)
│   │   └── js/app.js                   # Client-side JavaScript (cart, Rx rows, live search)
│   └── templates/                      # Pure HTML5/Jinja2 templates (base + 6 pages)
└── Academic/                           # Diagrams, Technical Report, Presentation & Tests
    ├── ER_Diagram.png
    ├── EER_Diagram.png
    ├── Relational_Schema.png
    ├── Project_Report.pdf
    ├── Presentation.pptx
    └── Test_Cases/
        ├── run_tests.py                # 17 automated database & UI tests
        └── Test_Cases_and_Results.md   # Verified test report (17/17 PASS)
```

## Quick Start
```bash
pip install flask
python Source_Code/app.py
```
Open **http://127.0.0.1:5050** in your browser.

### Utility Commands
```bash
# Reset database to clean initial state
python Database/init_db.py

# Run all 17 automated verification tests
python Academic/Test_Cases/run_tests.py
```
