# Pharmacy Management Database System — Test Cases & Verification Results

**Total Executed:** 17 | **Passed:** 17 | **Failed:** 0

| ID | Category | Test Case Description | Expected Result | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :---: |
| **TC-01** | DDL & Schema | Verify all 11 normalized tables, 4 views, and 4 triggers exist | 11 tables, 4 views, 4 triggers | 11 tables, 4 views, 4 triggers | **PASS** |
| **TC-02** | CHECK Constraint | Reject medicine with negative unit_price | IntegrityError (CHECK failed) | Blocked: CHECK constraint failed: unit_price > 0 | **PASS** |
| **TC-03** | CHECK Constraint | Reject batch with expiry_date <= manufacture_date | IntegrityError (CHECK failed) | Blocked: CHECK constraint failed: expiry_date > manufacture_date | **PASS** |
| **TC-04** | UNIQUE Constraint | Reject duplicate medicine barcode | IntegrityError (UNIQUE failed) | Blocked: UNIQUE constraint failed: Medicines.barcode | **PASS** |
| **TC-05** | EER / FK Integrity | Block Pharmacy Technician (Selin Yilmaz, id=3) from verifying a Prescription | IntegrityError (FK to Pharmacists failed) | Blocked: FOREIGN KEY constraint failed | **PASS** |
| **TC-06** | EER Disjoint & Total | Verify every Employee belongs to exactly one subclass (Total=100%, Overlap=0) | Total=4, Union=4, Intersection=0 | Total=4, Union=4, Intersection=0 | **PASS** |
| **TC-07** | Trigger Safety | Block sale of expired batch (COR-2025-X2) | ABORT with expired-batch error | Blocked: TRIGGER ERROR: Cannot sell an expired medicine batch. | **PASS** |
| **TC-08** | Trigger Safety | Block overselling batch AER-2025-B4 (stock=16) | ABORT with insufficient-stock error | Blocked: TRIGGER ERROR: Insufficient inventory stock for selected batch. | **PASS** |
| **TC-09** | Trigger Automation | Auto-deduct stock & compute total on Sale_Items INSERT (qty=3, price=$100) | Stock: 16 -> 13, Sale total = $300.00 | Stock: 16 -> 13, Sale total = $300.00 | **PASS** |
| **TC-10** | Trigger Restoration | Auto-restore stock & recalculate Sale total on Sale_Items DELETE (return) | Stock restored to 16, Sale total = $0.00 | Stock restored to 16, Sale total = $0.00 | **PASS** |
| **TC-11** | Expiration View | Verify v_expiring_medicines classifies Expired, Critical (<30d), and Warning (<90d) | Non-empty expired, critical, and warning batches | 7 total alerts (Expired=2, Critical=3, Warning=2) | **PASS** |
| **TC-12** | Inventory View | Verify v_inventory_status flags medicines with usable_stock <= reorder_level | At least 1 low-stock alert | 3 low-stock medicines flagged: Norvasc, Nexium, Ventolin Inhaler | **PASS** |
| **TC-13** | SQL Queries (21) | Execute all 21 SELECT queries (Basic, Expiration, Inventory, 6 JOIN, 4 Aggregate, 4 Subquery) | 21/21 queries succeed with non-empty result sets | 21/21 passed (Q1:6, Q2:4, Q3:9, Q4:2, Q5:7, Q6:3, Q7:12, Q8:12...) | **PASS** |
| **TC-14** | Web Application UI | Verify all 6 Flask pages, Inventory sort/expiry filters & Report periods (week/month/year) return HTTP 200 | HTTP 200 on all 14 tested routes | 14/14 HTTP 200 OK | **PASS** |
| **TC-15** | App Security Guard | Verify Smart Reports read-only guard rejects destructive statements (DROP TABLE) | Query rejected with read-only guard message | Rejected cleanly with read-only guard | **PASS** |
| **TC-16** | POS End-User Flow | Create multi-item POS receipt with new typed customer ('Ali Veli') & counter prescription | Auto-register customer, record Rx, deduct 2 batches, compute total | New customer & Rx RX-2026-TEST1 saved, multi-item receipt completed ($339.00) | **PASS** |
| **TC-17** | Rx Auto-Sale (FEFO) | Save 2-medicine prescription with separate dosage instructions & auto-create FEFO sale | Auto-register patient, store 2 dosage rows, deduct FEFO stock, create Sale | Rx RX-2026-AUTO1 saved with 2 dosages & Sale created automatically ($339.00) | **PASS** |
