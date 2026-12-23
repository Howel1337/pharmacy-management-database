/* ==========================================================================
   PharmaCore — Client-Side Interactions (Source_Code/static/js/app.js)
   Handles POS multi-item cart, Prescription multi-drug rows, and live search
   ========================================================================== */

// --- Point of Sale (POS) Checkout Functions ---
function toggleRxFields() {
  const sel = document.getElementById('saleModeSelect');
  if (!sel) return;
  const mode = sel.value;
  const newBox = document.getElementById('newRxBox');
  const pendingBox = document.getElementById('pendingRxBox');
  if (newBox) newBox.style.display = (mode === 'new_rx') ? 'block' : 'none';
  if (pendingBox) pendingBox.style.display = (mode === 'pending_rx') ? 'block' : 'none';
}

function recalcCart() {
  const rows = document.querySelectorAll('#cartRows .cart-row');
  if (!rows.length) return;
  let grand = 0;
  rows.forEach(row => {
    const sel = row.querySelector('.batch-select');
    const qty = parseInt(row.querySelector('.qty-input').value || '0', 10);
    const opt = sel.options[sel.selectedIndex];
    const price = parseFloat(opt ? opt.dataset.price : '0');
    const sub = Math.max(0, qty) * price;
    row.querySelector('.line-subtotal').textContent = '$' + sub.toFixed(2);
    row.querySelector('.remove-btn').style.visibility = rows.length > 1 ? 'visible' : 'hidden';
    grand += sub;
  });
  const totalEl = document.getElementById('grandTotal');
  if (totalEl) totalEl.textContent = '$' + grand.toFixed(2);
}

function addCartRow() {
  const container = document.getElementById('cartRows');
  if (!container) return;
  const first = container.querySelector('.cart-row');
  const clone = first.cloneNode(true);
  clone.querySelector('.qty-input').value = 1;
  const sel = clone.querySelector('.batch-select');
  if (sel.options.length > 1) {
    sel.selectedIndex = Math.min(container.children.length, sel.options.length - 1);
  }
  container.appendChild(clone);
  recalcCart();
}

function removeCartRow(btn) {
  const container = document.getElementById('cartRows');
  if (container && container.children.length > 1) {
    btn.closest('.cart-row').remove();
    recalcCart();
  }
}

function syncRxCustomer() {
  const sel = document.getElementById('rxSelect');
  if (!sel) return;
  const cust = sel.options[sel.selectedIndex].dataset.customer;
  const input = document.getElementById('customerNameInput');
  if (cust && input) input.value = cust;
}

// --- Multi-Drug Prescriptions Functions ---
function recalcRx() {
  const rows = document.querySelectorAll('#rxRows .rx-row');
  if (!rows.length) return;
  let grand = 0;
  rows.forEach(row => {
    const sel = row.querySelector('.rx-med-select');
    const qty = parseInt(row.querySelector('.rx-qty-input').value || '0', 10);
    const opt = sel.options[sel.selectedIndex];
    const price = parseFloat(opt ? opt.dataset.price : '0');
    const sub = Math.max(0, qty) * price;
    row.querySelector('.rx-line-sub').textContent = '$' + sub.toFixed(2);
    row.querySelector('.rx-remove-btn').style.visibility = rows.length > 1 ? 'visible' : 'hidden';
    grand += sub;
  });
  const totalEl = document.getElementById('rxGrandTotal');
  if (totalEl) totalEl.textContent = '$' + grand.toFixed(2);
}

function addRxRow() {
  const container = document.getElementById('rxRows');
  if (!container) return;
  const first = container.querySelector('.rx-row');
  const clone = first.cloneNode(true);
  clone.querySelector('.rx-qty-input').value = 1;
  clone.querySelector('input[name="dosage_instructions"]').value = '';
  const sel = clone.querySelector('.rx-med-select');
  if (sel.options.length > 1) {
    sel.selectedIndex = Math.min(container.children.length, sel.options.length - 1);
  }
  container.appendChild(clone);
  recalcRx();
}

function removeRxRow(btn) {
  const container = document.getElementById('rxRows');
  if (container && container.children.length > 1) {
    btn.closest('.rx-row').remove();
    recalcRx();
  }
}

function toggleAutoSell() {
  const check = document.getElementById('autoSellCheck');
  if (!check) return;
  const wrap = document.getElementById('rxPaymentWrap');
  const btn = document.getElementById('rxSubmitBtn');
  if (wrap) wrap.style.display = check.checked ? 'flex' : 'none';
  if (btn) btn.textContent = check.checked ? 'Save & Complete Sale' : 'Save as Pending Prescription';
}

// --- Live Client-Side Table Filter (Prescriptions & Patients) ---
function filterTable(inputId, tbodyId) {
  const input = document.getElementById(inputId);
  if (!input) return;
  const q = input.value.trim().toLowerCase();
  document.querySelectorAll('#' + tbodyId + ' tr').forEach(tr => {
    tr.style.display = tr.textContent.toLowerCase().includes(q) ? '' : 'none';
  });
}

// --- Auto-Initialize Active Page Widgets on Load ---
document.addEventListener('DOMContentLoaded', () => {
  recalcCart();
  toggleRxFields();
  recalcRx();
  toggleAutoSell();
});
