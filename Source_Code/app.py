"""
PharmaCore — Pharmacy Management System (Flask + SQLite)
"""
import os
import re
import sqlite3
import uuid
from datetime import date, timedelta
from flask import Flask, g, render_template, request, redirect, url_for, flash

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DB_PATH = os.path.join(BASE_DIR, "pharmacy.db")
SQL_PATH = os.path.join(BASE_DIR, "Database.sql")

app = Flask(__name__)
app.secret_key = "pharmacore-session-secret-key"


def get_db():
    if "db" not in g:
        if not os.path.exists(DB_PATH):
            from init_db import init_database
            init_database(DB_PATH, SQL_PATH)
        conn = sqlite3.connect(DB_PATH)
        conn.row_factory = sqlite3.Row
        conn.execute("PRAGMA foreign_keys = ON;")
        g.db = conn
    return g.db


@app.teardown_appcontext
def close_db(exception=None):
    db = g.pop("db", None)
    if db is not None:
        db.close()


@app.context_processor
def inject_nav_counts():
    """Provide live operational badge counts for the sidebar."""
    try:
        db = get_db()
        exp_cnt = db.execute("SELECT COUNT(*) FROM v_expiring_medicines").fetchone()[0]
        low_cnt = db.execute(
            "SELECT COUNT(*) FROM v_inventory_status WHERE stock_status IN ('Low Stock', 'Out of Stock')"
        ).fetchone()[0]
        rx_cnt = db.execute("SELECT COUNT(*) FROM Prescriptions WHERE status = 'Pending'").fetchone()[0]
    except Exception:
        exp_cnt = low_cnt = rx_cnt = 0
    return {
        "nav_expiring_count": exp_cnt,
        "nav_low_stock_count": low_cnt,
        "nav_inventory_alerts": exp_cnt + low_cnt,
        "nav_pending_rx_count": rx_cnt,
    }


def clean_db_error(err):
    return str(err).replace("TRIGGER ERROR: ", "")


def load_preset_queries():
    """Parse all 21 documented SELECT queries from Database.sql Section 6."""
    queries = []
    if not os.path.exists(SQL_PATH):
        return queries
    with open(SQL_PATH, "r", encoding="utf-8") as f:
        text = f.read()
    if "-- SECTION 6:" not in text:
        return queries
    sec6 = text.split("-- SECTION 6:")[1]
    blocks = re.split(r"(?=-- \[Q\d+)", sec6)
    for b in blocks:
        b = b.strip()
        if not b.startswith("-- [Q"):
            continue
        lines = b.splitlines()
        title = lines[0].replace("-- ", "").strip()
        sql = "\n".join(l for l in lines[1:] if not l.strip().startswith("--")).strip()
        qid = re.search(r"Q\d+", title).group(0)
        queries.append({"id": qid, "title": title, "sql": sql})
    return queries


# ----------------------------------------------------------------------------
# 1. DASHBOARD
# ----------------------------------------------------------------------------
@app.route("/")
def dashboard():
    db = get_db()
    kpis = {
        "total_medicines": db.execute("SELECT COUNT(*) FROM Medicines").fetchone()[0],
        "usable_units": db.execute(
            "SELECT COALESCE(SUM(quantity_in_stock), 0) FROM Inventory WHERE expiry_date >= DATE('now')"
        ).fetchone()[0],
        "low_stock_count": db.execute(
            "SELECT COUNT(*) FROM v_inventory_status WHERE stock_status IN ('Low Stock', 'Out of Stock')"
        ).fetchone()[0],
        "expiring_alerts": db.execute("SELECT COUNT(*) FROM v_expiring_medicines").fetchone()[0],
        "expired_batches": db.execute(
            "SELECT COUNT(*) FROM v_expiring_medicines WHERE expiry_status = 'Expired'"
        ).fetchone()[0],
        "total_revenue": db.execute("SELECT ROUND(COALESCE(SUM(total_amount), 0), 2) FROM Sales").fetchone()[0],
        "total_sales": db.execute("SELECT COUNT(*) FROM Sales").fetchone()[0],
        "pending_rx": db.execute("SELECT COUNT(*) FROM Prescriptions WHERE status = 'Pending'").fetchone()[0],
    }

    low_stock = db.execute(
        "SELECT * FROM v_inventory_status WHERE stock_status IN ('Low Stock', 'Out of Stock') ORDER BY usable_stock ASC"
    ).fetchall()

    expiring_soon = db.execute("SELECT * FROM v_expiring_medicines LIMIT 6").fetchall()

    recent_sales = db.execute("""
        SELECT sa.sale_id, sa.sale_date, sa.payment_method, sa.total_amount,
               COALESCE(c.first_name || ' ' || c.last_name, 'Walk-in Customer') AS customer_name,
               e.first_name || ' ' || e.last_name AS employee_name,
               COUNT(si.sale_item_id) AS item_count
        FROM Sales sa
        LEFT JOIN Customers c ON sa.customer_id = c.customer_id
        JOIN Employees e ON sa.employee_id = e.employee_id
        LEFT JOIN Sale_Items si ON sa.sale_id = si.sale_id
        GROUP BY sa.sale_id
        ORDER BY sa.sale_date DESC, sa.sale_id DESC
        LIMIT 6
    """).fetchall()

    cat_revenue = db.execute("""
        SELECT m.category, ROUND(SUM(si.quantity * si.unit_price), 2) AS revenue, SUM(si.quantity) AS units
        FROM Sale_Items si
        JOIN Inventory i ON si.inventory_id = i.inventory_id
        JOIN Medicines m ON i.medicine_id = m.medicine_id
        GROUP BY m.category
        ORDER BY revenue DESC
    """).fetchall()
    max_cat_rev = max([r["revenue"] for r in cat_revenue], default=1)

    return render_template(
        "dashboard.html",
        active="dashboard",
        kpis=kpis,
        low_stock=low_stock,
        expiring_soon=expiring_soon,
        recent_sales=recent_sales,
        cat_revenue=cat_revenue,
        max_cat_rev=max_cat_rev,
    )


# ----------------------------------------------------------------------------
# 2. UNIFIED INVENTORY & EXPIRATION CONTROL (SEARCH + FILTER + SORT)
# ----------------------------------------------------------------------------
@app.route("/expiring")
def expiring_redirect():
    """Backward-compatible redirect to the unified Inventory page filtered to expiry alerts."""
    f = request.args.get("filter", "alerts")
    mapping = {"all": "alerts", "expired": "expired", "30": "30", "90": "90"}
    return redirect(url_for("inventory", expiry=mapping.get(f, "alerts"), sort="expiry_asc"))


@app.route("/inventory")
def inventory():
    db = get_db()
    q = request.args.get("q", "").strip()
    cat = request.args.get("category", "").strip()
    status_filter = request.args.get("status", "").strip()
    expiry_filter = request.args.get("expiry", "all").strip()
    sort_by = request.args.get("sort", "expiry_asc").strip()

    # Summary KPIs for the unified Stock & Expiry Control header
    inv_kpis = {
        "total_medicines": db.execute("SELECT COUNT(*) FROM Medicines").fetchone()[0],
        "usable_units": db.execute(
            "SELECT COALESCE(SUM(quantity_in_stock), 0) FROM Inventory WHERE expiry_date >= DATE('now')"
        ).fetchone()[0],
        "expired_batches": db.execute(
            "SELECT COUNT(*) FROM Inventory WHERE expiry_date < DATE('now') AND quantity_in_stock > 0"
        ).fetchone()[0],
        "expired_units": db.execute(
            "SELECT COALESCE(SUM(quantity_in_stock), 0) FROM Inventory WHERE expiry_date < DATE('now') AND quantity_in_stock > 0"
        ).fetchone()[0],
        "critical_30": db.execute(
            "SELECT COUNT(*) FROM Inventory WHERE expiry_date >= DATE('now') AND expiry_date <= DATE('now', '+30 days') AND quantity_in_stock > 0"
        ).fetchone()[0],
        "warning_90": db.execute(
            "SELECT COUNT(*) FROM Inventory WHERE expiry_date > DATE('now', '+30 days') AND expiry_date <= DATE('now', '+90 days') AND quantity_in_stock > 0"
        ).fetchone()[0],
        "low_stock": db.execute(
            "SELECT COUNT(*) FROM v_inventory_status WHERE stock_status IN ('Low Stock', 'Out of Stock')"
        ).fetchone()[0],
    }

    # Unified Batch Stock & Expiration Query with Filtering + Sorting
    batch_sql = """
        SELECT i.inventory_id, i.medicine_id, i.batch_number, i.quantity_in_stock,
               i.manufacture_date, i.expiry_date, i.shelf_location,
               m.medicine_name, m.generic_name, m.barcode, m.category, m.strength,
               m.unit_price, m.reorder_level, m.requires_prescription,
               s.supplier_name, s.phone AS supplier_phone,
               CAST(JULIANDAY(i.expiry_date) - JULIANDAY(DATE('now')) AS INTEGER) AS days_until_expiry,
               CASE
                   WHEN i.expiry_date < DATE('now') THEN 'Expired'
                   WHEN i.expiry_date <= DATE('now', '+30 days') THEN 'Critical (<30d)'
                   WHEN i.expiry_date <= DATE('now', '+90 days') THEN 'Warning (<90d)'
                   ELSE 'Valid'
               END AS expiry_status
        FROM Inventory i
        JOIN Medicines m ON i.medicine_id = m.medicine_id
        JOIN Suppliers s ON m.supplier_id = s.supplier_id
        WHERE 1=1
    """
    b_params = []
    if q:
        batch_sql += " AND (m.medicine_name LIKE ? OR m.generic_name LIKE ? OR m.barcode LIKE ? OR i.batch_number LIKE ?)"
        b_params.extend([f"%{q}%", f"%{q}%", f"%{q}%", f"%{q}%"])
    if cat:
        batch_sql += " AND m.category = ?"
        b_params.append(cat)
    if expiry_filter == "alerts":
        batch_sql += " AND i.expiry_date <= DATE('now', '+90 days') AND i.quantity_in_stock > 0"
    elif expiry_filter == "expired":
        batch_sql += " AND i.expiry_date < DATE('now') AND i.quantity_in_stock > 0"
    elif expiry_filter == "30":
        batch_sql += " AND i.expiry_date >= DATE('now') AND i.expiry_date <= DATE('now', '+30 days') AND i.quantity_in_stock > 0"
    elif expiry_filter == "90":
        batch_sql += " AND i.expiry_date > DATE('now', '+30 days') AND i.expiry_date <= DATE('now', '+90 days') AND i.quantity_in_stock > 0"
    elif expiry_filter == "valid":
        batch_sql += " AND i.expiry_date > DATE('now', '+90 days') AND i.quantity_in_stock > 0"
    if status_filter == "Low Stock":
        batch_sql += " AND m.medicine_id IN (SELECT medicine_id FROM v_inventory_status WHERE stock_status = 'Low Stock')"
    elif status_filter == "Out of Stock":
        batch_sql += " AND m.medicine_id IN (SELECT medicine_id FROM v_inventory_status WHERE stock_status = 'Out of Stock')"
    elif status_filter == "In Stock":
        batch_sql += " AND m.medicine_id IN (SELECT medicine_id FROM v_inventory_status WHERE stock_status = 'In Stock')"

    batch_sort_map = {
        "expiry_asc":  "i.expiry_date ASC, m.medicine_name ASC",
        "expiry_desc": "i.expiry_date DESC, m.medicine_name ASC",
        "qty_asc":     "i.quantity_in_stock ASC, i.expiry_date ASC",
        "qty_desc":    "i.quantity_in_stock DESC, i.expiry_date ASC",
        "name_asc":    "m.medicine_name ASC, i.expiry_date ASC",
        "price_desc":  "m.unit_price DESC, m.medicine_name ASC",
        "price_asc":   "m.unit_price ASC, m.medicine_name ASC",
    }
    batch_sql += " ORDER BY " + batch_sort_map.get(sort_by, batch_sort_map["expiry_asc"])
    batches = db.execute(batch_sql, b_params).fetchall()

    # Medicine-Level Catalog Summary (respects Search, Category, Stock Status & Sort)
    med_sql = "SELECT * FROM v_inventory_status WHERE 1=1"
    m_params = []
    if q:
        med_sql += " AND (medicine_name LIKE ? OR generic_name LIKE ? OR barcode LIKE ?)"
        m_params.extend([f"%{q}%", f"%{q}%", f"%{q}%"])
    if cat:
        med_sql += " AND category = ?"
        m_params.append(cat)
    if status_filter:
        med_sql += " AND stock_status = ?"
        m_params.append(status_filter)
    med_sort_map = {
        "expiry_asc":  "COALESCE(nearest_valid_expiry, '9999-12-31') ASC, medicine_name ASC",
        "expiry_desc": "COALESCE(nearest_valid_expiry, '0000-01-01') DESC, medicine_name ASC",
        "qty_asc":     "usable_stock ASC, medicine_name ASC",
        "qty_desc":    "usable_stock DESC, medicine_name ASC",
        "name_asc":    "medicine_name ASC",
        "price_desc":  "unit_price DESC",
        "price_asc":   "unit_price ASC",
    }
    med_sql += " ORDER BY " + med_sort_map.get(sort_by, "medicine_name ASC")
    medicines = db.execute(med_sql, m_params).fetchall()

    categories = [r[0] for r in db.execute("SELECT DISTINCT category FROM Medicines ORDER BY category")]
    suppliers = db.execute("SELECT supplier_id, supplier_name FROM Suppliers ORDER BY supplier_name").fetchall()
    all_meds = db.execute("SELECT medicine_id, medicine_name, strength FROM Medicines ORDER BY medicine_name").fetchall()

    return render_template(
        "inventory.html",
        active="inventory",
        inv_kpis=inv_kpis,
        medicines=medicines,
        batches=batches,
        categories=categories,
        suppliers=suppliers,
        all_meds=all_meds,
        q=q,
        cat=cat,
        status_filter=status_filter,
        expiry_filter=expiry_filter,
        sort_by=sort_by,
    )


@app.route("/inventory/add_medicine", methods=["POST"])
def add_medicine():
    db = get_db()
    try:
        db.execute("""
            INSERT INTO Medicines (barcode, medicine_name, generic_name, category, dosage_form,
                                   strength, unit_price, requires_prescription, reorder_level, supplier_id)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """, (
            request.form["barcode"].strip(),
            request.form["medicine_name"].strip(),
            request.form["generic_name"].strip(),
            request.form["category"].strip(),
            request.form["dosage_form"].strip(),
            request.form["strength"].strip(),
            float(request.form["unit_price"]),
            1 if request.form.get("requires_prescription") == "1" else 0,
            int(request.form["reorder_level"]),
            int(request.form["supplier_id"]),
        ))
        db.commit()
        flash("Medicine added to catalog.", "success")
    except sqlite3.Error as e:
        flash(f"Could not add medicine: {clean_db_error(e)}", "error")
    return redirect(url_for("inventory"))


@app.route("/inventory/add_batch", methods=["POST"])
def add_batch():
    db = get_db()
    try:
        db.execute("""
            INSERT INTO Inventory (medicine_id, batch_number, quantity_in_stock, manufacture_date, expiry_date, shelf_location)
            VALUES (?, ?, ?, ?, ?, ?)
        """, (
            int(request.form["medicine_id"]),
            request.form["batch_number"].strip(),
            int(request.form["quantity_in_stock"]),
            request.form["manufacture_date"],
            request.form["expiry_date"],
            request.form["shelf_location"].strip(),
        ))
        db.commit()
        flash("New stock batch received into inventory.", "success")
    except sqlite3.Error as e:
        flash(f"Could not receive batch: {clean_db_error(e)}", "error")
    return redirect(url_for("inventory"))


@app.route("/inventory/restock/<int:inventory_id>", methods=["POST"])
def restock_batch(inventory_id):
    db = get_db()
    try:
        qty = int(request.form.get("add_qty", 10))
        if qty <= 0:
            raise ValueError("Restock quantity must be positive.")
        batch = db.execute("SELECT batch_number FROM Inventory WHERE inventory_id = ?", (inventory_id,)).fetchone()
        db.execute(
            "UPDATE Inventory SET quantity_in_stock = quantity_in_stock + ?, last_updated = CURRENT_TIMESTAMP WHERE inventory_id = ?",
            (qty, inventory_id),
        )
        db.commit()
        bnum = batch["batch_number"] if batch else f"#{inventory_id}"
        flash(f"Restocked batch {bnum} with +{qty} units.", "success")
    except (sqlite3.Error, ValueError) as e:
        flash(f"Restock failed: {clean_db_error(e)}", "error")
    return redirect(url_for("inventory"))


@app.route("/inventory/dispose/<int:inventory_id>", methods=["POST"])
@app.route("/expiring/dispose/<int:inventory_id>", methods=["POST"])
def dispose_batch(inventory_id):
    db = get_db()
    try:
        batch = db.execute("SELECT batch_number FROM Inventory WHERE inventory_id = ?", (inventory_id,)).fetchone()
        db.execute(
            "UPDATE Inventory SET quantity_in_stock = 0, shelf_location = 'DISPOSED', last_updated = CURRENT_TIMESTAMP WHERE inventory_id = ?",
            (inventory_id,),
        )
        db.commit()
        bnum = batch["batch_number"] if batch else f"#{inventory_id}"
        flash(f"Expired batch {bnum} disposed and removed from active stock.", "success")
    except sqlite3.Error as e:
        flash(f"Disposal failed: {clean_db_error(e)}", "error")
    return redirect(url_for("inventory", expiry=request.args.get("expiry", "all")))


# ----------------------------------------------------------------------------
# 3. PRESCRIPTIONS & PATIENTS (MULTI-DRUG + SEARCHABLE PATIENT + AUTO-SALE)
# ----------------------------------------------------------------------------
def dispense_prescription_as_sale(db, rx_id, customer_id, pharmacist_id, payment_method):
    """Create a linked Sale from a Prescription using FEFO (First-Expired, First-Out) stock allocation."""
    rx_items = db.execute("""
        SELECT pi.medicine_id, pi.prescribed_qty, m.medicine_name, m.unit_price
        FROM Prescription_Items pi
        JOIN Medicines m ON pi.medicine_id = m.medicine_id
        WHERE pi.prescription_id = ?
    """, (rx_id,)).fetchall()
    if not rx_items:
        raise sqlite3.IntegrityError("Prescription contains no medicines to dispense.")

    cur = db.execute("""
        INSERT INTO Sales (customer_id, employee_id, prescription_id, sale_date, payment_method)
        VALUES (?, ?, ?, CURRENT_TIMESTAMP, ?)
    """, (customer_id, pharmacist_id, rx_id, payment_method))
    sale_id = cur.lastrowid

    stock_log = []
    for item in rx_items:
        remaining = item["prescribed_qty"]
        valid_batches = db.execute("""
            SELECT inventory_id, batch_number, quantity_in_stock
            FROM Inventory
            WHERE medicine_id = ?
              AND expiry_date >= DATE('now')
              AND quantity_in_stock > 0
            ORDER BY expiry_date ASC, inventory_id ASC
        """, (item["medicine_id"],)).fetchall()

        total_avail = sum(b["quantity_in_stock"] for b in valid_batches)
        if total_avail < remaining:
            raise sqlite3.IntegrityError(
                f"Insufficient valid non-expired stock for {item['medicine_name']} "
                f"(needed {remaining}, available {total_avail})."
            )

        for b in valid_batches:
            if remaining <= 0:
                break
            take = min(remaining, b["quantity_in_stock"])
            before = b["quantity_in_stock"]
            db.execute("""
                INSERT INTO Sale_Items (sale_id, inventory_id, quantity, unit_price)
                VALUES (?, ?, ?, ?)
            """, (sale_id, b["inventory_id"], take, item["unit_price"]))
            after = db.execute("SELECT quantity_in_stock FROM Inventory WHERE inventory_id = ?", (b["inventory_id"],)).fetchone()[0]
            stock_log.append(f"{item['medicine_name']} [{b['batch_number']}: {before} -> {after}]")
            remaining -= take

    db.execute("UPDATE Prescriptions SET status = 'Dispensed' WHERE prescription_id = ?", (rx_id,))
    sale_total = db.execute("SELECT total_amount FROM Sales WHERE sale_id = ?", (sale_id,)).fetchone()[0]
    return sale_id, sale_total, stock_log


@app.route("/prescriptions")
def prescriptions():
    db = get_db()
    rx_list = db.execute("SELECT * FROM v_prescription_overview ORDER BY prescription_id DESC").fetchall()
    rx_items = db.execute("""
        SELECT pi.prescription_id, m.medicine_name, m.strength, pi.prescribed_qty, pi.dosage_instructions
        FROM Prescription_Items pi
        JOIN Medicines m ON pi.medicine_id = m.medicine_id
    """).fetchall()
    items_by_rx = {}
    for row in rx_items:
        items_by_rx.setdefault(row["prescription_id"], []).append(row)

    customers = db.execute("SELECT * FROM Customers ORDER BY customer_id DESC").fetchall()
    pharmacists = db.execute("""
        SELECT e.employee_id, e.first_name || ' ' || e.last_name AS full_name, ph.license_number, ph.specialization
        FROM Employees e JOIN Pharmacists ph ON e.employee_id = ph.employee_id
        ORDER BY full_name
    """).fetchall()
    medicines = db.execute("""
        SELECT m.medicine_id, m.medicine_name, m.strength, m.unit_price,
               COALESCE(vs.usable_stock, 0) AS usable_stock
        FROM Medicines m
        LEFT JOIN v_inventory_status vs ON m.medicine_id = vs.medicine_id
        ORDER BY m.medicine_name
    """).fetchall()
    suggested_rx = f"RX-{date.today().year}-{2000 + db.execute('SELECT COUNT(*) FROM Prescriptions').fetchone()[0] + 1}"
    today_str = date.today().isoformat()
    expiry_default = (date.today() + timedelta(days=30)).isoformat()

    return render_template(
        "prescriptions.html",
        active="prescriptions",
        rx_list=rx_list,
        items_by_rx=items_by_rx,
        customers=customers,
        pharmacists=pharmacists,
        medicines=medicines,
        suggested_rx=suggested_rx,
        today_str=today_str,
        expiry_default=expiry_default,
    )


@app.route("/prescriptions/add", methods=["POST"])
def add_prescription():
    db = get_db()
    try:
        # Resolve patient via typed search box (or fallback customer_id)
        typed_patient = request.form.get("customer_name", "").strip()
        legacy_cust_id = request.form.get("customer_id", "").strip()
        patient_phone = request.form.get("customer_phone", "").strip()
        patient_insurance = request.form.get("customer_insurance", "SGK").strip()

        if typed_patient:
            cust_id, cust_label = resolve_or_create_customer(db, typed_patient, patient_phone, patient_insurance)
            if not cust_id:
                raise sqlite3.IntegrityError("Please enter a valid patient name.")
        elif legacy_cust_id:
            cust_id = int(legacy_cust_id)
            row = db.execute("SELECT first_name || ' ' || last_name FROM Customers WHERE customer_id = ?", (cust_id,)).fetchone()
            cust_label = row[0] if row else "Patient"
        else:
            raise sqlite3.IntegrityError("Patient name is required.")

        pharmacist_id = int(request.form["pharmacist_id"])
        rx_code = request.form["prescription_code"].strip()
        doctor = request.form["prescribing_doctor"].strip()
        issue_date = request.form["issue_date"]
        expiry_date = request.form["expiry_date"]
        notes = request.form.get("notes", "").strip()
        auto_sell = request.form.get("auto_sell") == "1"
        payment_method = request.form.get("payment_method", "Insurance")

        # Parse multiple medicines with individual quantities & dosage instructions
        med_ids = request.form.getlist("medicine_id")
        qtys = request.form.getlist("prescribed_qty")
        dosages = request.form.getlist("dosage_instructions")

        merged_items = {}
        for mid_raw, qty_raw, dos_raw in zip(med_ids, qtys, dosages):
            if not mid_raw or not qty_raw:
                continue
            mid = int(mid_raw)
            qty = int(qty_raw)
            dos = dos_raw.strip() or "As directed by physician"
            if mid in merged_items:
                prev_q, prev_d = merged_items[mid]
                merged_items[mid] = (prev_q + qty, prev_d if dos == prev_d else f"{prev_d}; {dos}")
            else:
                merged_items[mid] = (qty, dos)

        if not merged_items:
            raise sqlite3.IntegrityError("Please add at least one medicine to the prescription.")

        cur = db.execute("""
            INSERT INTO Prescriptions (prescription_code, customer_id, pharmacist_id, prescribing_doctor,
                                       issue_date, expiry_date, status, notes)
            VALUES (?, ?, ?, ?, ?, ?, 'Pending', ?)
        """, (rx_code, cust_id, pharmacist_id, doctor, issue_date, expiry_date, notes))
        rx_id = cur.lastrowid

        for mid, (qty, dos) in merged_items.items():
            db.execute("""
                INSERT INTO Prescription_Items (prescription_id, medicine_id, prescribed_qty, dosage_instructions)
                VALUES (?, ?, ?, ?)
            """, (rx_id, mid, qty, dos))

        if auto_sell:
            sale_id, sale_total, stock_log = dispense_prescription_as_sale(
                db, rx_id, cust_id, pharmacist_id, payment_method
            )
            db.commit()
            flash(
                f"Prescription {rx_code} saved & Sale #{sale_id} completed automatically for {cust_label} "
                f"(${sale_total:.2f} • {payment_method}). Stock deducted: {', '.join(stock_log)}.",
                "success",
            )
        else:
            db.commit()
            flash(
                f"Prescription {rx_code} saved as Pending ({len(merged_items)} medicine(s)) for {cust_label}.",
                "success",
            )
    except sqlite3.Error as e:
        db.rollback()
        flash(f"Could not save prescription: {clean_db_error(e)}", "error")
    return redirect(url_for("prescriptions"))


@app.route("/prescriptions/status/<int:prescription_id>", methods=["POST"])
def update_prescription_status(prescription_id):
    db = get_db()
    action = request.form.get("action", "status_only")
    new_status = request.form.get("status", "Dispensed")
    payment_method = request.form.get("payment_method", "Insurance")
    try:
        if action == "dispense_and_sell":
            rx = db.execute(
                "SELECT prescription_id, prescription_code, customer_id, pharmacist_id, status FROM Prescriptions WHERE prescription_id = ?",
                (prescription_id,),
            ).fetchone()
            if not rx:
                raise sqlite3.IntegrityError("Prescription not found.")
            sale_id, sale_total, stock_log = dispense_prescription_as_sale(
                db, rx["prescription_id"], rx["customer_id"], rx["pharmacist_id"], payment_method
            )
            db.commit()
            flash(
                f"Prescription {rx['prescription_code']} dispensed & Sale #{sale_id} created "
                f"(${sale_total:.2f} • {payment_method}). Stock updated: {', '.join(stock_log)}.",
                "success",
            )
        else:
            db.execute("UPDATE Prescriptions SET status = ? WHERE prescription_id = ?", (new_status, prescription_id))
            db.commit()
            flash(f"Prescription marked as {new_status}.", "success")
    except sqlite3.Error as e:
        db.rollback()
        flash(f"Dispense failed: {clean_db_error(e)}", "error")
    return redirect(url_for("prescriptions"))


@app.route("/customers/add", methods=["POST"])
def add_customer():
    db = get_db()
    try:
        db.execute("""
            INSERT INTO Customers (first_name, last_name, national_id, phone, email, date_of_birth, insurance_provider, address)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        """, (
            request.form["first_name"].strip(),
            request.form["last_name"].strip(),
            request.form["national_id"].strip(),
            request.form["phone"].strip(),
            request.form.get("email", "").strip() or None,
            request.form["date_of_birth"],
            request.form.get("insurance_provider", "None").strip() or "None",
            request.form.get("address", "").strip(),
        ))
        db.commit()
        flash("Patient profile registered.", "success")
    except sqlite3.Error as e:
        flash(f"Registration failed: {clean_db_error(e)}", "error")
    return redirect(url_for("prescriptions"))


# ----------------------------------------------------------------------------
# 4. POINT OF SALE (OTC, NEW PRESCRIPTION AT COUNTER, OR PENDING RX + CART)
# ----------------------------------------------------------------------------
@app.route("/sales")
def sales():
    db = get_db()
    customers = db.execute("""
        SELECT customer_id, first_name || ' ' || last_name AS full_name, phone, insurance_provider
        FROM Customers ORDER BY full_name
    """).fetchall()
    employees = db.execute("""
        SELECT employee_id, first_name || ' ' || last_name AS full_name, employee_type
        FROM Employees ORDER BY CASE WHEN employee_type='Pharmacist' THEN 0 ELSE 1 END, full_name
    """).fetchall()
    pharmacists = db.execute("""
        SELECT e.employee_id, e.first_name || ' ' || e.last_name AS full_name, ph.license_number
        FROM Employees e JOIN Pharmacists ph ON e.employee_id = ph.employee_id
        ORDER BY full_name
    """).fetchall()
    pending_rx = db.execute("""
        SELECT p.prescription_id, p.prescription_code, c.customer_id,
               c.first_name || ' ' || c.last_name AS customer_name
        FROM Prescriptions p JOIN Customers c ON p.customer_id = c.customer_id
        WHERE p.status = 'Pending'
          AND p.prescription_id NOT IN (SELECT prescription_id FROM Sales WHERE prescription_id IS NOT NULL)
    """).fetchall()
    batches = db.execute("""
        SELECT i.inventory_id, m.medicine_name, m.strength, m.dosage_form, m.requires_prescription,
               i.batch_number, i.quantity_in_stock, i.expiry_date, m.unit_price,
               CASE WHEN i.expiry_date < DATE('now') THEN 1 ELSE 0 END AS is_expired
        FROM Inventory i JOIN Medicines m ON i.medicine_id = m.medicine_id
        WHERE i.quantity_in_stock > 0
        ORDER BY is_expired ASC, m.medicine_name ASC, i.expiry_date ASC
    """).fetchall()
    sales_rows = db.execute("""
        SELECT sa.sale_id, sa.sale_date, sa.payment_method, sa.total_amount,
               COALESCE(c.first_name || ' ' || c.last_name, 'Walk-in Customer') AS customer_name,
               e.first_name || ' ' || e.last_name AS employee_name,
               e.employee_type,
               p.prescription_code
        FROM Sales sa
        LEFT JOIN Customers c ON sa.customer_id = c.customer_id
        JOIN Employees e ON sa.employee_id = e.employee_id
        LEFT JOIN Prescriptions p ON sa.prescription_id = p.prescription_id
        ORDER BY sa.sale_id DESC
    """).fetchall()
    sale_items = db.execute("""
        SELECT si.sale_item_id, si.sale_id, m.medicine_name, i.batch_number, si.quantity, si.unit_price,
               ROUND(si.quantity * si.unit_price, 2) AS line_total
        FROM Sale_Items si
        JOIN Inventory i ON si.inventory_id = i.inventory_id
        JOIN Medicines m ON i.medicine_id = m.medicine_id
        ORDER BY si.sale_item_id DESC
    """).fetchall()
    items_by_sale = {}
    for it in sale_items:
        items_by_sale.setdefault(it["sale_id"], []).append(it)

    suggested_rx = f"RX-{date.today().year}-{2000 + db.execute('SELECT COUNT(*) FROM Prescriptions').fetchone()[0] + 1}"

    return render_template(
        "sales.html",
        active="sales",
        customers=customers,
        employees=employees,
        pharmacists=pharmacists,
        pending_rx=pending_rx,
        batches=batches,
        sales_rows=sales_rows,
        items_by_sale=items_by_sale,
        suggested_rx=suggested_rx,
    )


def resolve_or_create_customer(db, typed_name, phone="", insurance="None"):
    """Match an existing customer by typed name, or register a new customer automatically."""
    name = (typed_name or "").strip()
    if not name or name.lower() in ("walk-in", "walk-in customer"):
        return None, "Walk-in Customer"

    existing = db.execute(
        "SELECT customer_id, first_name || ' ' || last_name AS full_name FROM Customers WHERE LOWER(first_name || ' ' || last_name) = LOWER(?)",
        (name,),
    ).fetchone()
    if existing:
        return existing["customer_id"], existing["full_name"]

    parts = name.split(None, 1)
    first_name = parts[0]
    last_name = parts[1] if len(parts) > 1 else "-"
    gen_nid = "POS-" + uuid.uuid4().hex[:10].upper()
    cust_phone = (phone or "").strip() or "Not Provided"
    cust_ins = (insurance or "").strip() or "None"
    cur = db.execute("""
        INSERT INTO Customers (first_name, last_name, national_id, phone, date_of_birth, insurance_provider, address)
        VALUES (?, ?, ?, ?, '1990-01-01', ?, 'Registered at POS')
    """, (first_name, last_name, gen_nid, cust_phone, cust_ins))
    return cur.lastrowid, name


@app.route("/sales/create", methods=["POST"])
def create_sale():
    db = get_db()
    emp_id = int(request.form["employee_id"])
    sale_mode = request.form.get("sale_mode", "otc")
    rx_id = request.form.get("prescription_id") or None
    payment_method = request.form["payment_method"]

    typed_customer = request.form.get("customer_name", "").strip()
    legacy_cust_id = request.form.get("customer_id", "").strip()
    customer_phone = request.form.get("customer_phone", "").strip()
    customer_insurance = request.form.get("customer_insurance", "None").strip()

    inv_ids = request.form.getlist("inventory_id")
    qtys = request.form.getlist("quantity")
    items = [(int(i), int(q)) for i, q in zip(inv_ids, qtys) if i and q]

    if not items:
        flash("Please add at least one medicine to the receipt.", "error")
        return redirect(url_for("sales"))

    try:
        # Resolve customer
        if typed_customer:
            cust_id, cust_label = resolve_or_create_customer(db, typed_customer, customer_phone, customer_insurance)
        elif legacy_cust_id:
            cust_id = int(legacy_cust_id)
            row = db.execute("SELECT first_name || ' ' || last_name FROM Customers WHERE customer_id = ?", (cust_id,)).fetchone()
            cust_label = row[0] if row else "Customer"
        elif sale_mode == "pending_rx" and rx_id:
            row = db.execute("""
                SELECT c.customer_id, c.first_name || ' ' || c.last_name
                FROM Prescriptions p JOIN Customers c ON p.customer_id = c.customer_id
                WHERE p.prescription_id = ?
            """, (int(rx_id),)).fetchone()
            cust_id, cust_label = (row[0], row[1]) if row else (None, "Walk-in Customer")
        else:
            cust_id, cust_label = None, "Walk-in Customer"

        linked_rx_id = None
        rx_note = ""

        # Mode: New Prescription presented directly at the counter
        if sale_mode == "new_rx":
            if not cust_id:
                raise sqlite3.IntegrityError("Patient name is required when recording a prescription sale.")
            rx_code = request.form.get("new_rx_code", "").strip() or ("RX-" + uuid.uuid4().hex[:6].upper())
            rx_doctor = request.form.get("new_rx_doctor", "").strip() or "Attending Physician"
            rx_pharm_id = int(request.form.get("new_rx_pharmacist_id") or 1)
            rx_dosage = request.form.get("new_rx_dosage", "").strip() or "As directed by physician"
            today_str = date.today().isoformat()
            exp_str = (date.today() + timedelta(days=30)).isoformat()

            cur_rx = db.execute("""
                INSERT INTO Prescriptions (prescription_code, customer_id, pharmacist_id, prescribing_doctor,
                                           issue_date, expiry_date, status, notes)
                VALUES (?, ?, ?, ?, ?, ?, 'Dispensed', 'Verified and dispensed at counter')
            """, (rx_code, cust_id, rx_pharm_id, rx_doctor, today_str, exp_str))
            linked_rx_id = cur_rx.lastrowid

            # Aggregate quantities per distinct medicine_id for Prescription_Items
            med_qty_map = {}
            for inv_id, qty in items:
                mrow = db.execute("SELECT medicine_id FROM Inventory WHERE inventory_id = ?", (inv_id,)).fetchone()
                if mrow:
                    med_qty_map[mrow["medicine_id"]] = med_qty_map.get(mrow["medicine_id"], 0) + qty
            for mid, mqty in med_qty_map.items():
                db.execute("""
                    INSERT INTO Prescription_Items (prescription_id, medicine_id, prescribed_qty, dosage_instructions)
                    VALUES (?, ?, ?, ?)
                """, (linked_rx_id, mid, mqty, rx_dosage))
            rx_note = f" Prescription {rx_code} verified & saved."
        elif sale_mode == "pending_rx" and rx_id:
            linked_rx_id = int(rx_id)

        cur = db.execute("""
            INSERT INTO Sales (customer_id, employee_id, prescription_id, sale_date, payment_method)
            VALUES (?, ?, ?, CURRENT_TIMESTAMP, ?)
        """, (cust_id, emp_id, linked_rx_id, payment_method))
        sale_id = cur.lastrowid

        stock_summary = []
        for inv_id, qty in items:
            batch = db.execute("""
                SELECT i.inventory_id, i.batch_number, i.quantity_in_stock, m.medicine_name, m.unit_price
                FROM Inventory i JOIN Medicines m ON i.medicine_id = m.medicine_id
                WHERE i.inventory_id = ?
            """, (inv_id,)).fetchone()
            if not batch:
                raise sqlite3.IntegrityError("Selected batch was not found.")
            before = batch["quantity_in_stock"]
            db.execute("""
                INSERT INTO Sale_Items (sale_id, inventory_id, quantity, unit_price)
                VALUES (?, ?, ?, ?)
            """, (sale_id, inv_id, qty, batch["unit_price"]))
            after = db.execute("SELECT quantity_in_stock FROM Inventory WHERE inventory_id = ?", (inv_id,)).fetchone()[0]
            stock_summary.append(f"{batch['medicine_name']} ({before} -> {after})")

        if sale_mode == "pending_rx" and linked_rx_id:
            db.execute("UPDATE Prescriptions SET status = 'Dispensed' WHERE prescription_id = ?", (linked_rx_id,))

        db.commit()
        sale_total = db.execute("SELECT total_amount FROM Sales WHERE sale_id = ?", (sale_id,)).fetchone()[0]
        flash(
            f"Receipt #{sale_id} completed for {cust_label} — Total: ${sale_total:.2f} ({payment_method})."
            f"{rx_note} Stock updated: {', '.join(stock_summary)}.",
            "success",
        )
    except sqlite3.Error as e:
        db.rollback()
        flash(f"Sale declined: {clean_db_error(e)}", "error")
    return redirect(url_for("sales"))


@app.route("/sales/return_item/<int:sale_item_id>", methods=["POST"])
def return_sale_item(sale_item_id):
    db = get_db()
    try:
        info = db.execute("""
            SELECT si.quantity, i.batch_number, m.medicine_name
            FROM Sale_Items si
            JOIN Inventory i ON si.inventory_id = i.inventory_id
            JOIN Medicines m ON i.medicine_id = m.medicine_id
            WHERE si.sale_item_id = ?
        """, (sale_item_id,)).fetchone()
        db.execute("DELETE FROM Sale_Items WHERE sale_item_id = ?", (sale_item_id,))
        db.commit()
        if info:
            flash(
                f"Refund processed: +{info['quantity']} units of {info['medicine_name']} "
                f"(Batch {info['batch_number']}) returned to inventory and receipt total updated.",
                "success",
            )
    except sqlite3.Error as e:
        db.rollback()
        flash(f"Return failed: {clean_db_error(e)}", "error")
    return redirect(url_for("sales"))


# ----------------------------------------------------------------------------
# 5. SALES & INVENTORY REPORTS (WEEK / MONTH / YEAR / ALL TIME)
# ----------------------------------------------------------------------------
@app.route("/reports")
def reports():
    db = get_db()
    period = request.args.get("period", "all").strip().lower()
    period_filters = {
        "week":  ("This Week (Last 7 Days)",   "DATETIME('now', '-7 days')"),
        "month": ("This Month (Last 30 Days)", "DATETIME('now', '-30 days')"),
        "year":  ("This Year (Last 365 Days)", "DATETIME('now', '-365 days')"),
        "all":   ("All Time",                  None),
    }
    if period not in period_filters:
        period = "all"
    period_label, since_expr = period_filters[period]

    def period_summary(expr):
        if expr:
            row = db.execute(
                f"SELECT COUNT(*) AS cnt, ROUND(COALESCE(SUM(total_amount), 0), 2) AS rev FROM Sales WHERE sale_date >= {expr}"
            ).fetchone()
        else:
            row = db.execute(
                "SELECT COUNT(*) AS cnt, ROUND(COALESCE(SUM(total_amount), 0), 2) AS rev FROM Sales"
            ).fetchone()
        return {"count": row["cnt"], "revenue": row["rev"]}

    period_cards = {
        "week":  period_summary("DATETIME('now', '-7 days')"),
        "month": period_summary("DATETIME('now', '-30 days')"),
        "year":  period_summary("DATETIME('now', '-365 days')"),
        "all":   period_summary(None),
    }

    where_sa = f"WHERE sa.sale_date >= {since_expr}" if since_expr else ""
    join_sa_on = f"AND s.sale_date >= {since_expr}" if since_expr else ""

    by_category = db.execute(f"""
        SELECT m.category,
               COUNT(DISTINCT si.sale_id) AS transactions,
               SUM(si.quantity) AS units_sold,
               ROUND(SUM(si.quantity * si.unit_price), 2) AS revenue,
               ROUND(AVG(si.unit_price), 2) AS avg_price
        FROM Sale_Items si
        JOIN Sales sa ON si.sale_id = sa.sale_id
        JOIN Inventory i ON si.inventory_id = i.inventory_id
        JOIN Medicines m ON i.medicine_id = m.medicine_id
        {where_sa}
        GROUP BY m.category
        ORDER BY revenue DESC
    """).fetchall()
    max_cat = max([r["revenue"] for r in by_category], default=1)

    by_payment = db.execute(f"""
        SELECT sa.payment_method,
               COUNT(sa.sale_id) AS transactions,
               ROUND(SUM(sa.total_amount), 2) AS revenue,
               ROUND(AVG(sa.total_amount), 2) AS avg_basket,
               MAX(sa.total_amount) AS max_sale
        FROM Sales sa
        {where_sa}
        GROUP BY sa.payment_method
        ORDER BY revenue DESC
    """).fetchall()

    top_medicines = db.execute(f"""
        SELECT m.medicine_name, m.category,
               SUM(si.quantity) AS units_sold,
               ROUND(SUM(si.quantity * si.unit_price), 2) AS revenue
        FROM Sale_Items si
        JOIN Sales sa ON si.sale_id = sa.sale_id
        JOIN Inventory i ON si.inventory_id = i.inventory_id
        JOIN Medicines m ON i.medicine_id = m.medicine_id
        {where_sa}
        GROUP BY m.medicine_id
        ORDER BY revenue DESC
        LIMIT 8
    """).fetchall()

    by_employee = db.execute(f"""
        SELECT e.first_name || ' ' || e.last_name AS employee_name,
               e.employee_type,
               COALESCE(ph.license_number, pt.certification_code) AS credential,
               COUNT(s.sale_id) AS sales_count,
               ROUND(COALESCE(SUM(s.total_amount), 0), 2) AS total_revenue
        FROM Employees e
        LEFT JOIN Pharmacists ph ON e.employee_id = ph.employee_id
        LEFT JOIN Pharmacy_Technicians pt ON e.employee_id = pt.employee_id
        LEFT JOIN Sales s ON e.employee_id = s.employee_id {join_sa_on}
        GROUP BY e.employee_id
        ORDER BY total_revenue DESC
    """).fetchall()

    monthly_trend = db.execute(f"""
        SELECT STRFTIME('%Y-%m', sa.sale_date) AS sales_month,
               COUNT(sa.sale_id) AS receipt_count,
               ROUND(SUM(sa.total_amount), 2) AS month_revenue,
               ROUND(AVG(sa.total_amount), 2) AS avg_receipt
        FROM Sales sa
        {where_sa}
        GROUP BY STRFTIME('%Y-%m', sa.sale_date)
        ORDER BY sales_month DESC
    """).fetchall()
    max_month = max([r["month_revenue"] for r in monthly_trend], default=1)

    valuation = db.execute("""
        SELECT m.medicine_name, m.category, SUM(i.quantity_in_stock) AS valid_units,
               m.unit_price, ROUND(SUM(i.quantity_in_stock) * m.unit_price, 2) AS stock_value
        FROM Inventory i JOIN Medicines m ON i.medicine_id = m.medicine_id
        WHERE i.expiry_date >= DATE('now')
        GROUP BY m.medicine_id
        ORDER BY stock_value DESC
    """).fetchall()
    total_valuation = round(sum(r["stock_value"] for r in valuation), 2)

    return render_template(
        "reports.html",
        active="reports",
        period=period,
        period_label=period_label,
        period_cards=period_cards,
        by_category=by_category,
        max_cat=max_cat,
        by_payment=by_payment,
        top_medicines=top_medicines,
        by_employee=by_employee,
        monthly_trend=monthly_trend,
        max_month=max_month,
        valuation=valuation,
        total_valuation=total_valuation,
    )


# ----------------------------------------------------------------------------
# 6. SMART REPORTS CENTER (END-USER BUSINESS REPORTS + OPTIONAL ADMIN SQL)
# ----------------------------------------------------------------------------
REPORT_METADATA = {
    "Q1":  ("Inventory & Catalog",    "Prescription-Only Medicines",      "All controlled/Rx medicines sorted from highest to lowest price."),
    "Q2":  ("Inventory & Catalog",    "Analgesics & Vitamins",            "OTC pain relief and vitamin catalog overview."),
    "Q3":  ("Patients & Prescriptions","Insured Patient Directory",       "Patients with active private or public health insurance coverage."),
    "Q4":  ("Expiration & Safety",    "Expired Quarantine Stock",         "Batches past their expiry date currently held in quarantine."),
    "Q5":  ("Expiration & Safety",    "Expiring Within 90 Days",          "All batches already expired or expiring within 30 to 90 days."),
    "Q6":  ("Inventory & Catalog",    "Low-Stock Reorder Alerts",         "Medicines whose usable shelf stock is at or below reorder level."),
    "Q7":  ("Inventory & Catalog",    "Active Inventory Valuation",       "Total financial value of valid shelf stock per medicine."),
    "Q8":  ("Inventory & Catalog",    "Suppliers & Medicine Batches",     "Catalog medicines paired with their pharmaceutical distributor and batch count."),
    "Q9":  ("Staff & Operations",     "Licensed Pharmacists",             "Registered pharmacy pharmacists, license numbers, and specializations."),
    "Q10": ("Staff & Operations",     "Pharmacy Technicians & Shifts",    "Counter technicians, certifications, and assigned shift schedules."),
    "Q11": ("Patients & Prescriptions","Detailed Prescription Items",     "Full medication breakdown and dosage instructions per prescription."),
    "Q12": ("Sales & Revenue",        "Itemized Sales Ledger",            "Complete receipt-by-receipt breakdown of sold medicines and batches."),
    "Q13": ("Patients & Prescriptions","Pending Rx Stock Check",          "Unfulfilled prescriptions cross-checked against current usable stock."),
    "Q14": ("Sales & Revenue",        "Revenue by Medicine Category",     "Therapeutic categories generating $200+ in sales revenue."),
    "Q15": ("Sales & Revenue",        "Sales by Payment Method",          "Revenue, receipt count, and average basket size per payment channel."),
    "Q16": ("Staff & Operations",     "Staff Sales Leaderboard",          "Completed sales count and generated revenue by pharmacy staff member."),
    "Q17": ("Sales & Revenue",        "Top-5 Best-Selling Medicines",     "Highest revenue medicines ranked across all completed counter sales."),
    "Q18": ("Inventory & Catalog",    "Premium-Priced Medicines",         "Medicines priced above the average price of their own therapeutic category."),
    "Q19": ("Sales & Revenue",        "High-Value Customers",             "Customers whose cumulative spending exceeds the pharmacy average."),
    "Q20": ("Expiration & Safety",    "Zero-Expiry Reliable Suppliers",   "Suppliers whose delivered medicines currently have zero expired stock."),
    "Q21": ("Patients & Prescriptions","Patients Awaiting Rx Pickup",     "Patients with verified pending prescriptions not yet dispensed at POS."),
}


def format_col_name(col):
    return col.replace("_", " ").title().replace("Id", "ID").replace("Avg", "Avg.")


@app.route("/sql", methods=["GET", "POST"])
def sql_console():
    db = get_db()
    presets = load_preset_queries()
    grouped_presets = {
        "Expiration & Safety": [],
        "Inventory & Catalog": [],
        "Sales & Revenue": [],
        "Patients & Prescriptions": [],
        "Staff & Operations": [],
    }
    for p in presets:
        grp, ftitle, fdesc = REPORT_METADATA.get(p["id"], ("General Reports", p["title"], ""))
        p["group"] = grp
        p["friendly_title"] = ftitle
        p["friendly_desc"] = fdesc
        grouped_presets.setdefault(grp, []).append(p)

    selected_id = request.values.get("preset", "Q14")
    custom_submitted = request.method == "POST"
    custom_sql = request.form.get("sql_query", "").strip() if custom_submitted else ""

    match = next((p for p in presets if p["id"] == selected_id), presets[0] if presets else None)
    if not custom_sql:
        custom_sql = match["sql"] if match else "SELECT * FROM v_expiring_medicines;"
        active_report_title = match["friendly_title"] if match else "Pharmacy Report"
        active_report_desc = match["friendly_desc"] if match else ""
    else:
        active_report_title = "Custom Query Result"
        active_report_desc = "Live read-only result generated from custom SQL statement."

    columns, display_columns, rows, error = [], [], [], None
    normalized = custom_sql.lstrip().upper()
    if not (normalized.startswith("SELECT") or normalized.startswith("WITH") or normalized.startswith("PRAGMA")):
        error = "For safety, the report explorer only executes read-only SELECT statements."
    else:
        try:
            cur = db.execute(custom_sql)
            columns = [d[0] for d in cur.description] if cur.description else []
            display_columns = [format_col_name(c) for c in columns]
            rows = cur.fetchall()
        except sqlite3.Error as e:
            error = str(e)

    return render_template(
        "sql_console.html",
        active="sql",
        presets=presets,
        grouped_presets=grouped_presets,
        selected_id=selected_id,
        active_report_title=active_report_title,
        active_report_desc=active_report_desc,
        custom_sql=custom_sql,
        custom_submitted=custom_submitted,
        columns=columns,
        display_columns=display_columns,
        rows=rows,
        error=error,
    )


if __name__ == "__main__":
    if not os.path.exists(DB_PATH):
        from init_db import init_database
        init_database(DB_PATH, SQL_PATH)
    print("Starting PharmaCore Pharmacy Management Suite at http://127.0.0.1:5050")
    app.run(host="127.0.0.1", port=5050, debug=False)
