'use strict';

/* Maple Budget (web version)
 * A private budgeting app for newcomers to Canada.
 * Everything is saved in this browser's localStorage. Nothing is sent anywhere.
 */

const STORE_KEY = 'mapleBudget.v1';
const STAGES = ['First week', 'First month', 'First few months'];
const COLORS = ['#d12630', '#1f6fe0', '#f2a33a', '#1f9d55', '#8e5cd9', '#e05d9c', '#14a3b8', '#7a7f87', '#c0782f', '#5560c9'];
const EMOJIS = ['🏠', '🛒', '🚌', '🚗', '📶', '📱', '🍽️', '☕', '❄️', '👕', '🩺', '💊', '✈️', '🎁', '✨', '🎮',
  '📚', '🎓', '👨‍👩‍👧', '🐾', '⚡', '🏋️', '📦', '💼', '🔨', '🏛️', '➕', '💵', '💳', '🛡️', '📈', '🌱', '❤️', '⭐', '🎯', '🍁'];
const GOAL_TEMPLATES = [
  ['Emergency Fund', '🛡️', '3–6 months of essential expenses'],
  ['TFSA Contribution', '📈', 'Tax-Free Savings Account'],
  ['RRSP Contribution', '🏛️', 'Retirement savings'],
  ['Car', '🚗', 'Down payment or purchase'],
  ['Trip Home', '✈️', 'Visit family'],
  ['Course or Credential', '🎓', 'Get your credentials recognised'],
];
const ICON = {
  plus: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg>',
  gear: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 1 1-4 0v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06A1.65 1.65 0 0 0 4.68 15a1.65 1.65 0 0 0-1.51-1H3a2 2 0 1 1 0-4h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06A1.65 1.65 0 0 0 9 4.68a1.65 1.65 0 0 0 1-1.51V3a2 2 0 1 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06A1.65 1.65 0 0 0 19.4 9a1.65 1.65 0 0 0 1.51 1H21a2 2 0 1 1 0 4h-.09a1.65 1.65 0 0 0-1.51 1z"/></svg>',
};

/* ---------- Small helpers ---------- */

const $ = (sel, root = document) => root.querySelector(sel);
const uid = () => Math.random().toString(36).slice(2, 10) + Date.now().toString(36);
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const sum = (list) => list.reduce((total, e) => total + (Number(e.amount) || 0), 0);
const pad = (n) => String(n).padStart(2, '0');
const toISO = (d) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
const todayISO = () => toISO(new Date());
const monthKey = (iso) => iso.slice(0, 7);

function isoAddMonths(n) {
  const d = new Date();
  d.setMonth(d.getMonth() + n);
  return toISO(d);
}

function shiftMonth(key, n) {
  let [y, m] = key.split('-').map(Number);
  m += n;
  while (m < 1) { m += 12; y--; }
  while (m > 12) { m -= 12; y++; }
  return `${y}-${pad(m)}`;
}

function monthLabel(key) {
  const [y, m] = key.split('-').map(Number);
  return new Date(y, m - 1, 1).toLocaleDateString(undefined, { month: 'long', year: 'numeric' });
}

function dateLabel(iso, opts = { month: 'short', day: 'numeric', year: 'numeric' }) {
  const [y, m, d] = iso.split('-').map(Number);
  return new Date(y, m - 1, d).toLocaleDateString(undefined, opts);
}

/** Whole months from today until an ISO date. */
function monthsUntil(iso) {
  const [y, m, d] = iso.split('-').map(Number);
  const t = new Date();
  let months = (y - t.getFullYear()) * 12 + (m - 1 - t.getMonth());
  if (d < t.getDate()) months--;
  return months;
}

/** Turns "1,250.50" or "$85" into a number, or null. */
function parseAmount(text) {
  const cleaned = String(text).replace(/[\s,$]/g, '');
  if (!/^\d*\.?\d+$|^\d+\.$/.test(cleaned)) return null;
  const n = parseFloat(cleaned);
  return Number.isFinite(n) ? n : null;
}

const formatters = {};
function money(value, code = 'CAD') {
  try {
    formatters[code] ??= new Intl.NumberFormat('en-CA', { style: 'currency', currency: code });
    return formatters[code].format(value);
  } catch {
    return `${code} ${value.toFixed(2)}`;
  }
}

/** Amount in CAD, plus the home currency underneath if turned on in Settings. */
function amt(value, cls = '') {
  const s = state.settings;
  const home = s.showHome && s.homeCode !== 'CAD' && s.rate > 0
    ? `<small>${esc(money(value * s.rate, s.homeCode))}</small>` : '';
  return `<span class="amt ${cls}"><span>${esc(money(value))}</span>${home}</span>`;
}

function bar(value, total, color) {
  const pct = total > 0 ? Math.min(100, (value / total) * 100) : 0;
  return `<div class="bar"><span style="width:${pct}%;${color ? `background:${color}` : ''}"></span></div>`;
}

function emptyState(icon, title, text) {
  return `<div class="empty"><div class="e-icon">${icon}</div><h2>${esc(title)}</h2><p>${esc(text)}</p></div>`;
}

function emojiGrid(selected) {
  const list = EMOJIS.includes(selected) ? EMOJIS : [selected, ...EMOJIS];
  return `<div class="emoji-grid">${list.map((e) =>
    `<label><input type="radio" name="icon" value="${esc(e)}" ${e === selected ? 'checked' : ''}><span>${esc(e)}</span></label>`).join('')}</div>`;
}

/* ---------- Data ---------- */

function seedState() {
  const expense = [
    ['Rent & Utilities', '🏠', 1600], ['Groceries', '🛒', 400], ['Transit', '🚌', 150],
    ['Phone & Internet', '📶', 100], ['Dining Out', '🍽️', 100], ['Clothing & Winter Gear', '❄️', 75],
    ['Health', '🩺', 50], ['Money Sent Home', '✈️', 0], ['Fun & Personal', '✨', 75], ['Other', '📦', 100],
  ].map(([name, icon, limit]) => ({ id: uid(), name, icon, limit, isIncome: false }));

  const income = [['Salary', '💼'], ['Side Work', '🔨'], ['Benefits & Refunds', '🏛️'], ['Other Income', '➕']]
    .map(([name, icon]) => ({ id: uid(), name, icon, limit: 0, isIncome: true }));

  const setup = [
    ['First week', 'Apply for your SIN', 'Social Insurance Number from Service Canada. You need it to work and to file taxes. Free.', 0],
    ['First week', 'Get a Canadian phone plan / SIM', 'Prepaid plans are an easy start while you build credit.', 50],
    ['First week', 'Open a bank account', 'Ask about newcomer packages — many waive fees for a while.', 0],
    ['First week', 'Transit pass or card', 'Monthly passes are usually cheaper than paying per ride.', 150],
    ['First week', 'First groceries & kitchen basics', 'Pots, dishes, staples.', 300],
    ['First month', 'Apply for provincial health card', 'Some provinces have a waiting period before coverage starts.', 0],
    ['First month', 'Private health insurance (if there is a waiting period)', 'Covers you until provincial coverage begins.', 100],
    ['First month', 'Rent deposit (first + last month)', 'Common in many provinces. Get a receipt and a written lease.', 3200],
    ['First month', 'Basic furniture & bedding', 'Check second-hand marketplaces to save money.', 600],
    ['First month', 'Tenant insurance', 'Often required by landlords; usually low-cost per month.', 25],
    ['First few months', 'Winter coat, boots, gloves, hat', 'Buy before the first cold snap — end-of-season sales help.', 400],
    ['First few months', 'Secured credit card to build credit', 'Pay it in full every month to build a credit history.', 0],
    ['First few months', "Driver's licence exchange or test", 'Rules depend on your province and home country.', 100],
    ['First few months', 'Emergency fund started', 'Aim for at least one month of expenses to begin with.', 0],
  ].map(([stage, title, detail, cost]) => ({ id: uid(), stage, title, detail, cost, done: false }));

  return {
    version: 1,
    entries: [],
    categories: [...expense, ...income],
    setup,
    goals: [{ id: uid(), name: 'Emergency Fund', icon: '🛡️', target: 5000, saved: 0, deadline: isoAddMonths(12) }],
    settings: { showHome: false, homeCode: 'USD', rate: 1 },
  };
}

function isValidState(s) {
  return s && typeof s === 'object'
    && ['entries', 'categories', 'setup', 'goals'].every((k) => Array.isArray(s[k]))
    && s.settings && typeof s.settings === 'object';
}

function loadState() {
  try {
    const saved = JSON.parse(localStorage.getItem(STORE_KEY));
    if (isValidState(saved)) return saved;
  } catch { /* fall through to a fresh start */ }
  return seedState();
}

let state = loadState();

function saveState() {
  try {
    localStorage.setItem(STORE_KEY, JSON.stringify(state));
  } catch {
    toast('Could not save — storage is full or blocked');
  }
}

const categoryById = (id) => state.categories.find((c) => c.id === id);

/* ---------- App state & rendering ---------- */

let tab = 'overview';
let month = monthKey(todayISO());
let search = '';

const VIEWS = { overview: viewOverview, activity: viewActivity, budget: viewBudget, settle: viewSettle, goals: viewGoals };

function render() {
  const v = VIEWS[tab]();
  $('#title').textContent = v.title;
  document.title = `${v.title} · Maple Budget`;
  $('#actions').innerHTML = (v.actions || []).map((a) =>
    `<button class="icon-btn" data-action="${a.action}" aria-label="${esc(a.label)}">${a.icon}</button>`).join('');
  $('#view').innerHTML = v.html;
  document.querySelectorAll('.tabbar button').forEach((b) => {
    const active = b.dataset.tab === tab;
    b.classList.toggle('active', active);
    if (active) b.setAttribute('aria-current', 'page'); else b.removeAttribute('aria-current');
  });
  v.after?.();
}

const ADD_ENTRY = { action: 'add-entry', label: 'Add transaction', icon: ICON.plus };

function monthSwitcher() {
  const current = monthKey(todayISO());
  return `<div class="card month">
    <button class="chev" data-action="prev-month" aria-label="Previous month">‹</button>
    <strong>${esc(monthLabel(month))}</strong>
    <button class="chev" data-action="next-month" aria-label="Next month" ${month >= current ? 'disabled' : ''}>›</button>
  </div>`;
}

/* ----- Overview ----- */

function viewOverview() {
  const monthEntries = state.entries.filter((e) => monthKey(e.date) === month);
  const income = sum(monthEntries.filter((e) => e.isIncome));
  const spent = sum(monthEntries.filter((e) => !e.isIncome));
  const left = income - spent;
  const budget = state.categories.filter((c) => !c.isIncome).reduce((t, c) => t + (Number(c.limit) || 0), 0);

  const byCategory = {};
  monthEntries.filter((e) => !e.isIncome).forEach((e) => {
    const name = categoryById(e.categoryId)?.name ?? 'Uncategorized';
    byCategory[name] = (byCategory[name] || 0) + e.amount;
  });
  const slices = Object.entries(byCategory).sort((a, b) => b[1] - a[1]);

  let chart = '<p class="muted">No expenses this month yet. Tap + to add one.</p>';
  if (slices.length) {
    let acc = 0;
    const stops = slices.map(([, value], i) => {
      const start = (acc / spent) * 360;
      acc += value;
      return `${COLORS[i % COLORS.length]} ${start}deg ${(acc / spent) * 360}deg`;
    }).join(',');
    chart = `<div class="donut" style="background:conic-gradient(${stops})" role="img" aria-label="Spending by category">
        <div class="hole"><small>Spent</small><b>${esc(money(spent))}</b></div></div>
      <div class="legend">${slices.map(([name, value], i) =>
        `<div class="spread"><span><span class="dot" style="background:${COLORS[i % COLORS.length]}"></span>${esc(name)}</span>${amt(value)}</div>`).join('')}</div>`;
  }

  const done = state.setup.filter((s) => s.done).length;
  const stillToPay = state.setup.filter((s) => !s.done).reduce((t, s) => t + (Number(s.cost) || 0), 0);
  const over = budget > 0 && spent > budget;

  return {
    title: 'Overview',
    actions: [{ action: 'settings', label: 'Settings', icon: ICON.gear }, ADD_ENTRY],
    html: `
      ${monthSwitcher()}
      <div class="grid2">
        <div class="card"><div class="label">Income</div><div class="big green left">${amt(income, 'left')}</div></div>
        <div class="card"><div class="label">Spent</div><div class="big red left">${amt(spent, 'left')}</div></div>
      </div>
      <div class="card"><div class="label">Left this month</div><div class="big ${left >= 0 ? 'blue' : 'orange'}">${amt(left, 'left')}</div></div>

      <div class="card">
        <h2>Monthly budget</h2>
        ${budget > 0 ? `${bar(spent, budget, over ? 'var(--red)' : '')}
          <div class="spread small"><span>${esc(money(spent))} of ${esc(money(budget))}</span>
          <span class="${over ? 'red' : 'muted'}">${over ? 'Over budget' : `${Math.round((spent / budget) * 100)}% used`}</span></div>`
        : '<p class="muted">Set monthly limits in the Budget tab.</p>'}
      </div>

      <div class="card"><h2>Where your money went</h2>${chart}</div>

      <div class="card">
        <h2>✅ Settling in</h2>
        ${bar(done, state.setup.length || 1, 'var(--green)')}
        <div class="spread small"><span>${done} of ${state.setup.length} steps done</span>
          <span style="text-align:right"><span class="muted">Still to budget</span><br><b>${amt(stillToPay)}</b></span></div>
      </div>

      <div class="card">
        <h2>🎯 Savings goals</h2>
        ${state.goals.length ? state.goals.slice(0, 3).map((g) => {
          const p = g.target > 0 ? Math.min(g.saved / g.target, 1) : 0;
          return `<div style="margin-bottom:8px"><div class="spread small"><span>${esc(g.name)}</span><span class="muted">${Math.round(p * 100)}%</span></div>${bar(p, 1, 'var(--green)')}</div>`;
        }).join('') : '<p class="muted">Add a goal in the Goals tab.</p>'}
      </div>`,
  };
}

/* ----- Activity ----- */

function viewActivity() {
  if (!state.entries.length) {
    return { title: 'Activity', actions: [ADD_ENTRY], html: emptyState('🧾', 'No transactions yet', 'Tap + to add your first income or expense.') };
  }
  return {
    title: 'Activity',
    actions: [ADD_ENTRY],
    html: `<input id="search" class="search" type="search" placeholder="Search notes or categories" aria-label="Search" value="${esc(search)}">
      <div id="entryList">${entryListHTML()}</div>`,
    after() {
      $('#search').addEventListener('input', (e) => {
        search = e.target.value;
        $('#entryList').innerHTML = entryListHTML();
      });
    },
  };
}

function entryListHTML() {
  const q = search.trim().toLowerCase();
  const list = state.entries
    .filter((e) => !q || e.note.toLowerCase().includes(q) || (categoryById(e.categoryId)?.name ?? '').toLowerCase().includes(q))
    .sort((a, b) => b.date.localeCompare(a.date) || (b.created || 0) - (a.created || 0));
  if (!list.length) return '<p class="muted" style="text-align:center;padding:24px">No matches.</p>';

  const groups = {};
  list.forEach((e) => { (groups[monthKey(e.date)] ||= []).push(e); });
  return Object.keys(groups).sort().reverse().map((key) => `
    <h3 class="section">${esc(monthLabel(key))}</h3>
    <div class="list">${groups[key].map(entryRow).join('')}</div>`).join('');
}

function entryRow(e) {
  const cat = categoryById(e.categoryId);
  const date = dateLabel(e.date);
  return `<button class="row" data-action="edit-entry" data-id="${e.id}">
    <span class="badge ${e.isIncome ? 'inc' : ''}">${esc(cat?.icon ?? (e.isIncome ? '💵' : '❔'))}</span>
    <span class="grow"><span>${esc(cat?.name ?? 'Uncategorized')}</span><small>${esc(e.note ? `${e.note} · ${date}` : date)}</small></span>
    <b class="${e.isIncome ? 'green' : ''}">${amt(e.isIncome ? e.amount : -e.amount)}</b>
  </button>`;
}

/* ----- Budget ----- */

function viewBudget() {
  const spentIn = (c) => sum(state.entries.filter((e) => e.categoryId === c.id && monthKey(e.date) === month));
  const expense = state.categories.filter((c) => !c.isIncome);
  const income = state.categories.filter((c) => c.isIncome);
  const totalBudget = expense.reduce((t, c) => t + (Number(c.limit) || 0), 0);
  const totalSpent = expense.reduce((t, c) => t + spentIn(c), 0);
  const remaining = totalBudget - totalSpent;

  const expenseRows = expense.map((c) => {
    const spent = spentIn(c);
    const isOver = c.limit > 0 && spent > c.limit;
    const sub = c.limit > 0
      ? `<small class="${isOver ? 'red' : ''}">${esc(money(Math.abs(c.limit - spent)))} ${isOver ? 'over' : 'left'}</small>`
      : '<small>No limit set</small>';
    return `<div class="row-block"><button class="row" data-action="edit-category" data-id="${c.id}">
        <span class="badge">${esc(c.icon)}</span>
        <span class="grow"><span>${esc(c.name)}</span>${sub}</span>
        <span style="text-align:right"><b>${amt(spent)}</b>${c.limit > 0 ? `<br><small class="muted">of ${esc(money(c.limit))}</small>` : ''}</span>
      </button>${c.limit > 0 ? bar(spent, c.limit, isOver ? 'var(--red)' : '') : ''}</div>`;
  }).join('');

  const incomeRows = income.map((c) => `<button class="row" data-action="edit-category" data-id="${c.id}">
      <span class="badge inc">${esc(c.icon)}</span><span class="grow"><span>${esc(c.name)}</span></span>
      <b class="green">${amt(spentIn(c))}</b></button>`).join('');

  return {
    title: 'Budget',
    actions: [{ action: 'add-category', label: 'Add category', icon: ICON.plus }],
    html: `${monthSwitcher()}
      <div class="list">
        <div class="row"><span class="grow">Budgeted</span>${amt(totalBudget)}</div>
        <div class="row"><span class="grow">Spent</span>${amt(totalSpent)}</div>
        <div class="row"><span class="grow"><b>Remaining</b></span><b class="${remaining >= 0 ? 'green' : 'red'}">${amt(remaining)}</b></div>
      </div>
      <h3 class="section">Spending categories</h3>
      <div class="list">${expenseRows || '<p class="muted" style="padding:16px">No categories yet.</p>'}</div>
      <p class="hint" style="margin:6px 4px 0">Tip: cover needs first (rent, groceries, transit, phone), then pay yourself into savings, then wants.</p>
      <h3 class="section">Income categories</h3>
      <div class="list">${incomeRows || '<p class="muted" style="padding:16px">No income categories.</p>'}</div>`,
  };
}

/* ----- Settle In ----- */

function viewSettle() {
  const items = state.setup;
  const done = items.filter((s) => s.done).length;
  const total = items.reduce((t, s) => t + (Number(s.cost) || 0), 0);
  const remaining = items.filter((s) => !s.done).reduce((t, s) => t + (Number(s.cost) || 0), 0);

  const sections = STAGES.map((stage) => {
    const list = items.filter((s) => s.stage === stage);
    if (!list.length) return '';
    return `<h3 class="section">${esc(stage)}</h3><div class="list">${list.map((s) => `
      <div class="row setup ${s.done ? 'done' : ''}">
        <button class="check-btn" data-action="toggle-setup" data-id="${s.id}" aria-label="${s.done ? 'Mark not done' : 'Mark done'}: ${esc(s.title)}" aria-pressed="${s.done}">${s.done ? '✓' : ''}</button>
        <button class="grow text-btn" data-action="edit-setup" data-id="${s.id}"><span>${esc(s.title)}</span>${s.detail ? `<small>${esc(s.detail)}</small>` : ''}</button>
        ${s.cost > 0 ? amt(s.cost) : '<small class="muted">Free</small>'}
      </div>`).join('')}</div>`;
  }).join('');

  return {
    title: 'Settle In',
    actions: [{ action: 'add-setup', label: 'Add checklist item', icon: ICON.plus }],
    html: `<div class="card">
        <h2>${done} of ${items.length} done</h2>
        ${bar(done, items.length || 1, 'var(--green)')}
        <div class="spread small" style="margin-top:8px"><span class="muted">Total setup estimate</span>${amt(total)}</div>
        <div class="spread" style="margin-top:6px"><b>Still to pay for</b><b>${amt(remaining)}</b></div>
      </div>
      <p class="hint" style="margin:0 4px">Costs are rough starting estimates in CAD. Tap any item to change it for your city.</p>
      ${sections || emptyState('✅', 'Checklist is empty', 'Tap + to add a step.')}`,
  };
}

/* ----- Goals ----- */

function goalMath(g) {
  const progress = g.target > 0 ? Math.min(g.saved / g.target, 1) : 0;
  const remaining = Math.max(g.target - g.saved, 0);
  const monthly = g.deadline && remaining > 0 ? remaining / Math.max(monthsUntil(g.deadline), 1) : null;
  return { progress, remaining, monthly };
}

function viewGoals() {
  if (!state.goals.length) {
    return {
      title: 'Goals',
      actions: [{ action: 'add-goal', label: 'Add goal', icon: ICON.plus }],
      html: emptyState('🎯', 'No savings goals', 'Tap + to start saving for an emergency fund, a TFSA, a car, or a trip home.'),
    };
  }
  return {
    title: 'Goals',
    actions: [{ action: 'add-goal', label: 'Add goal', icon: ICON.plus }],
    html: state.goals.map((g) => {
      const { progress, remaining, monthly } = goalMath(g);
      const note = monthly != null
        ? `Save ${esc(money(monthly))}/month to reach it by ${esc(dateLabel(g.deadline, { month: 'short', year: 'numeric' }))}`
        : remaining === 0 ? '<b class="green">Goal reached! 🎉</b>' : '';
      return `<button class="card goal-card" data-action="open-goal" data-id="${g.id}">
        <div class="row" style="padding:0;border:0">
          <span class="badge inc">${esc(g.icon)}</span>
          <span class="grow"><b>${esc(g.name)}</b><small>${esc(money(g.saved))} of ${esc(money(g.target))}</small></span>
          <b class="green">${Math.round(progress * 100)}%</b>
        </div>
        ${bar(progress, 1, 'var(--green)')}
        <small class="muted">${note}</small>
      </button>`;
    }).join(''),
  };
}

/* ---------- Bottom sheets (forms) ---------- */

let lastFocus = null;

function openSheet(html) {
  lastFocus = document.activeElement;
  $('#sheetContent').innerHTML = html;
  $('#sheet').hidden = false;
  document.body.style.overflow = 'hidden';
}

function closeSheet() {
  $('#sheet').hidden = true;
  $('#sheetContent').innerHTML = '';
  document.body.style.overflow = '';
  lastFocus?.focus?.();
}

function sheetHead(title, saveLabel = 'Save') {
  return `<div class="sheet-head">
    <button type="button" class="link" data-action="close-sheet">Cancel</button>
    <b>${esc(title)}</b>
    ${saveLabel ? `<button type="submit" class="link strong">${esc(saveLabel)}</button>` : '<span style="width:56px"></span>'}
  </div>`;
}

function commit(message) {
  saveState();
  closeSheet();
  render();
  if (message) toast(message);
}

function markInvalid(input) {
  input.classList.add('invalid');
  input.focus();
  input.addEventListener('input', () => input.classList.remove('invalid'), { once: true });
}

/* ----- Transaction form ----- */

function entrySheet(id) {
  const e = id ? state.entries.find((x) => x.id === id) : null;
  const s = state.settings;
  const canHome = s.showHome && s.homeCode !== 'CAD' && s.rate > 0;
  const isIncome = e ? e.isIncome : false;

  openSheet(`<form data-form="entry" data-id="${e ? e.id : ''}" novalidate>
    ${sheetHead(e ? 'Edit transaction' : 'New transaction')}
    <div class="segmented" role="radiogroup" aria-label="Type">
      <label><input type="radio" name="kind" value="expense" ${!isIncome ? 'checked' : ''}><span>Expense</span></label>
      <label><input type="radio" name="kind" value="income" ${isIncome ? 'checked' : ''}><span>Income</span></label>
    </div>
    <div class="group">
      <label class="field"><em id="curLabel">CAD</em>
        <input name="amount" class="big-input" inputmode="decimal" placeholder="0.00" autocomplete="off" value="${e ? e.amount.toFixed(2) : ''}"></label>
      ${canHome ? `<label class="field"><span>I paid in ${esc(s.homeCode)}</span><input type="checkbox" name="inHome" style="flex:none"></label>` : ''}
    </div>
    ${canHome ? '<p class="hint" id="convHint"></p>' : ''}
    <div class="group">
      <label class="field"><span>Category</span><select name="category"></select></label>
      <label class="field"><span>Date</span><input type="date" name="date" value="${e ? e.date : todayISO()}"></label>
      <label class="field"><span>Note</span><input name="note" maxlength="120" placeholder="Optional" value="${esc(e ? e.note : '')}"></label>
    </div>
    ${e ? `<button type="button" class="btn danger" data-action="delete-entry" data-id="${e.id}">Delete transaction</button>` : ''}
  </form>`);

  const form = $('#sheetContent form');
  const el = form.elements;
  const fillCategories = () => {
    const wantIncome = el.kind.value === 'income';
    const current = el.category.value || (e ? e.categoryId : '');
    el.category.innerHTML = '<option value="">None</option>' + state.categories
      .filter((c) => c.isIncome === wantIncome)
      .map((c) => `<option value="${c.id}">${esc(c.icon)} ${esc(c.name)}</option>`).join('');
    el.category.value = state.categories.some((c) => c.id === current && c.isIncome === wantIncome) ? current : '';
  };
  fillCategories();
  form.querySelectorAll('input[name="kind"]').forEach((r) => r.addEventListener('change', fillCategories));

  if (canHome) {
    const update = () => {
      const inHome = el.inHome.checked;
      $('#curLabel').textContent = inHome ? s.homeCode : 'CAD';
      const v = parseAmount(el.amount.value);
      $('#convHint').textContent = inHome && v ? `Saved as ${money(v / s.rate)}` : '';
    };
    el.inHome.addEventListener('change', update);
    el.amount.addEventListener('input', update);
  }
  if (!e) el.amount.focus();
}

function saveEntry(form) {
  const el = form.elements;
  let value = parseAmount(el.amount.value);
  if (!(value > 0)) return markInvalid(el.amount);
  if (el.inHome?.checked) value /= state.settings.rate;
  const data = {
    amount: Math.round(value * 100) / 100,
    isIncome: el.kind.value === 'income',
    categoryId: el.category.value || null,
    date: el.date.value || todayISO(),
    note: el.note.value.trim(),
  };
  const existing = state.entries.find((x) => x.id === form.dataset.id);
  if (existing) Object.assign(existing, data);
  else state.entries.push({ id: uid(), created: Date.now(), ...data });
  commit(existing ? 'Transaction updated' : 'Transaction added');
}

/* ----- Category form ----- */

function categorySheet(id) {
  const c = id ? categoryById(id) : null;
  openSheet(`<form data-form="category" data-id="${c ? c.id : ''}" novalidate>
    ${sheetHead(c ? 'Edit category' : 'New category')}
    <div class="group">
      <label class="field"><span>Name</span><input name="catName" maxlength="40" placeholder="e.g. Childcare" value="${esc(c ? c.name : '')}"></label>
      ${c ? '' : '<label class="field"><span>Income category</span><input type="checkbox" name="isIncome" style="flex:none"></label>'}
      <label class="field" id="limitField" ${c?.isIncome ? 'hidden' : ''}><span>Monthly limit (CAD)</span>
        <input name="limit" inputmode="decimal" placeholder="No limit" value="${c && c.limit > 0 ? c.limit : ''}"></label>
    </div>
    <div class="group-title">Icon</div>
    <div class="group">${emojiGrid(c ? c.icon : '🛒')}</div>
    ${c ? `<button type="button" class="btn danger" data-action="delete-category" data-id="${c.id}">Delete category</button>` : ''}
  </form>`);
  const el = $('#sheetContent form').elements;
  el.isIncome?.addEventListener('change', () => { $('#limitField').hidden = el.isIncome.checked; });
  if (!c) el.catName.focus();
}

function saveCategory(form) {
  const el = form.elements;
  const name = el.catName.value.trim();
  if (!name) return markInvalid(el.catName);
  const existing = categoryById(form.dataset.id);
  const isIncome = existing ? existing.isIncome : el.isIncome.checked;
  let limit = 0;
  if (!isIncome && el.limit.value.trim()) {
    limit = parseAmount(el.limit.value);
    if (limit == null || limit < 0) return markInvalid(el.limit);
  }
  const data = { name, icon: el.icon.value || '📦', limit };
  if (existing) Object.assign(existing, data);
  else state.categories.push({ id: uid(), isIncome, ...data });
  commit('Category saved');
}

/* ----- Settle-in form ----- */

function setupSheet(id) {
  const s = id ? state.setup.find((x) => x.id === id) : null;
  openSheet(`<form data-form="setup" data-id="${s ? s.id : ''}" novalidate>
    ${sheetHead(s ? 'Edit item' : 'New item')}
    <div class="group">
      <label class="field stack"><input name="itemTitle" maxlength="80" placeholder="What needs doing?" value="${esc(s ? s.title : '')}"></label>
      <label class="field stack"><textarea name="detail" maxlength="300" placeholder="Notes">${esc(s ? s.detail : '')}</textarea></label>
    </div>
    <div class="group">
      <label class="field"><span>When</span><select name="stage">${STAGES.map((st) =>
        `<option ${s?.stage === st ? 'selected' : ''}>${esc(st)}</option>`).join('')}</select></label>
      <label class="field"><span>Estimated cost (CAD)</span><input name="cost" inputmode="decimal" placeholder="0.00" value="${s && s.cost > 0 ? s.cost : ''}"></label>
      <label class="field"><span>Done</span><input type="checkbox" name="done" style="flex:none" ${s?.done ? 'checked' : ''}></label>
    </div>
    ${s ? `<button type="button" class="btn danger" data-action="delete-setup" data-id="${s.id}">Delete item</button>` : ''}
  </form>`);
  if (!s) $('#sheetContent form').elements.itemTitle.focus();
}

function saveSetup(form) {
  const el = form.elements;
  const title = el.itemTitle.value.trim();
  if (!title) return markInvalid(el.itemTitle);
  let cost = 0;
  if (el.cost.value.trim()) {
    cost = parseAmount(el.cost.value);
    if (cost == null) return markInvalid(el.cost);
  }
  const data = { title, detail: el.detail.value.trim(), stage: el.stage.value, cost, done: el.done.checked };
  const existing = state.setup.find((x) => x.id === form.dataset.id);
  if (existing) Object.assign(existing, data);
  else state.setup.push({ id: uid(), ...data });
  commit('Checklist updated');
}

/* ----- Goal form ----- */

function goalSheet(id) {
  const g = id ? state.goals.find((x) => x.id === id) : null;
  let top = '';
  if (g) {
    const { progress, remaining, monthly } = goalMath(g);
    top = `<div class="card" style="text-align:center">
      <div class="ring" style="background:conic-gradient(var(--green) ${progress * 360}deg, var(--green-soft) 0)">
        <div class="hole"><b>${Math.round(progress * 100)}%</b>${amt(g.saved)}</div></div>
      <div class="spread small"><span class="muted">Remaining</span>${amt(remaining)}</div>
      ${monthly != null ? `<div class="spread small" style="margin-top:4px"><span class="muted">Save per month</span><b>${amt(monthly)}</b></div>` : ''}
    </div>
    <div class="group"><label class="field"><span>Amount (CAD)</span><input id="contrib" inputmode="decimal" placeholder="0.00" autocomplete="off"></label></div>
    <div class="btn-row" style="margin-bottom:8px">
      <button type="button" class="btn primary" data-action="goal-add" data-id="${g.id}">＋ Add money</button>
      <button type="button" class="btn" data-action="goal-remove" data-id="${g.id}">－ Take out</button>
    </div>`;
  } else {
    top = `<div class="group-title">Start from an idea</div><div class="chips" style="margin-top:8px">${GOAL_TEMPLATES.map(([name, icon, note], i) =>
      `<button type="button" class="chip" data-action="goal-template" data-id="${i}"><span>${icon}</span><b>${esc(name)}</b><small>${esc(note)}</small></button>`).join('')}</div>`;
  }

  openSheet(`<form data-form="goal" data-id="${g ? g.id : ''}" novalidate>
    ${sheetHead(g ? g.name : 'New goal')}
    ${top}
    <div class="group-title">Goal</div>
    <div class="group">
      <label class="field"><span>Name</span><input name="goalName" maxlength="40" placeholder="e.g. Emergency Fund" value="${esc(g ? g.name : '')}"></label>
      <label class="field"><span>Target (CAD)</span><input name="goalTarget" inputmode="decimal" placeholder="0.00" value="${g ? g.target : ''}"></label>
      <label class="field"><span>Reach by (optional)</span><input type="date" name="deadline" min="${todayISO()}" value="${g ? g.deadline || '' : isoAddMonths(12)}"></label>
    </div>
    <div class="group-title">Icon</div>
    <div class="group">${emojiGrid(g ? g.icon : '🎯')}</div>
    ${g ? `<button type="button" class="btn danger" data-action="delete-goal" data-id="${g.id}">Delete goal</button>` : ''}
  </form>`);
}

function saveGoal(form) {
  const el = form.elements;
  const name = el.goalName.value.trim();
  if (!name) return markInvalid(el.goalName);
  const target = parseAmount(el.goalTarget.value);
  if (!(target > 0)) return markInvalid(el.goalTarget);
  const data = { name, target, icon: el.icon.value || '🎯', deadline: el.deadline.value || null };
  const existing = state.goals.find((x) => x.id === form.dataset.id);
  if (existing) Object.assign(existing, data);
  else state.goals.push({ id: uid(), saved: 0, ...data });
  commit('Goal saved');
}

function changeGoal(id, direction) {
  const g = state.goals.find((x) => x.id === id);
  const input = $('#contrib');
  const v = parseAmount(input.value);
  if (!g || !(v > 0)) return markInvalid(input);
  g.saved = Math.max(0, Math.round((g.saved + direction * v) * 100) / 100);
  saveState();
  render();
  goalSheet(id);
  toast(direction > 0 ? `Added ${money(v)}` : `Took out ${money(v)}`);
}

/* ----- Settings ----- */

function currencyCodes() {
  try {
    return Intl.supportedValuesOf('currency').filter((c) => c !== 'CAD');
  } catch {
    return ['USD', 'EUR', 'GBP', 'INR', 'PHP', 'CNY', 'PKR', 'NGN', 'MXN', 'BRL', 'AED', 'BDT', 'VND', 'KRW', 'JPY', 'IRR', 'COP', 'EGP', 'UAH', 'ZAR'];
  }
}

function currencyName(code) {
  try { return new Intl.DisplayNames(undefined, { type: 'currency' }).of(code); } catch { return code; }
}

function settingsSheet() {
  const s = state.settings;
  openSheet(`<form data-form="settings" novalidate>
    ${sheetHead('Settings', 'Done')}
    <div class="group-title">Home currency</div>
    <div class="group">
      <label class="field"><span>Show my home currency</span><input type="checkbox" name="showHome" style="flex:none" ${s.showHome ? 'checked' : ''}></label>
      <label class="field"><span>Currency</span><select name="homeCode">${currencyCodes().map((c) =>
        `<option value="${c}" ${c === s.homeCode ? 'selected' : ''}>${c} – ${esc(currencyName(c))}</option>`).join('')}</select></label>
      <label class="field"><span>1 CAD =</span><input name="rate" inputmode="decimal" value="${s.rate}"><em id="rateCode">${esc(s.homeCode)}</em></label>
    </div>
    <p class="hint" style="margin-top:0">Amounts are always saved in CAD. Enter today's rate from your bank — the app never goes online to fetch rates.</p>

    <div class="group-title">Privacy</div>
    <div class="group"><div class="tip"><span>🔒</span><span><b>Your data stays on this device</b>
      <small>It's saved in this browser only. No account, no bank login, nothing is uploaded. Clearing your browser data erases it, so export a backup now and then.</small></span></div></div>

    <div class="group-title">Backup</div>
    <button type="button" class="btn" data-action="export">⬇︎ Export backup file</button>
    <button type="button" class="btn" data-action="import">⬆︎ Restore from backup</button>
    <input type="file" id="importFile" accept="application/json,.json" hidden>
    <button type="button" class="btn danger" data-action="reset">Erase all data and start over</button>

    <div class="group-title">Newcomer money tips</div>
    <div class="group">
      <div class="tip"><span>💳</span><span><b>Build credit early</b><small>A secured credit card that you pay in full every month helps you build a Canadian credit history.</small></span></div>
      <div class="tip"><span>🧾</span><span><b>File taxes every year</b><small>Even with little or no income, filing a return can make you eligible for benefits and credits.</small></span></div>
      <div class="tip"><span>📈</span><span><b>TFSA &amp; RRSP</b><small>Check your contribution room with the CRA before you contribute; going over the limit has penalties.</small></span></div>
      <div class="tip"><span>🏦</span><span><b>Compare bank offers</b><small>Many banks have newcomer packages. Watch for monthly fees once any promotion ends.</small></span></div>
    </div>
    <p class="hint" style="text-align:center">General information only, not financial advice.<br>
      <a href="https://github.com/VantageCreates/MapleBudget" target="_blank" rel="noopener">Maple Budget on GitHub</a></p>
  </form>`);
  const el = $('#sheetContent form').elements;
  el.homeCode.addEventListener('change', () => { $('#rateCode').textContent = el.homeCode.value; });
  $('#importFile').addEventListener('change', importBackup);
}

function saveSettings(form) {
  const el = form.elements;
  const rate = parseAmount(el.rate.value);
  if (el.showHome.checked && !(rate > 0)) return markInvalid(el.rate);
  state.settings = { showHome: el.showHome.checked, homeCode: el.homeCode.value, rate: rate > 0 ? rate : state.settings.rate };
  commit('Settings saved');
}

function exportBackup() {
  const blob = new Blob([JSON.stringify(state, null, 2)], { type: 'application/json' });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = `maple-budget-backup-${todayISO()}.json`;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
  toast('Backup downloaded');
}

function importBackup(ev) {
  const file = ev.target.files?.[0];
  if (!file) return;
  const reader = new FileReader();
  reader.onload = () => {
    try {
      const data = JSON.parse(reader.result);
      if (!isValidState(data)) throw new Error('bad file');
      if (!confirm('Replace everything in the app with this backup?')) return;
      state = data;
      commit('Backup restored');
    } catch {
      toast("That file isn't a Maple Budget backup");
    }
  };
  reader.readAsText(file);
}

/* ---------- Event handling ---------- */

const ACTIONS = {
  'add-entry': () => entrySheet(null),
  'edit-entry': (id) => entrySheet(id),
  'delete-entry': (id) => {
    if (!confirm('Delete this transaction?')) return;
    state.entries = state.entries.filter((e) => e.id !== id);
    commit('Transaction deleted');
  },
  'prev-month': () => { month = shiftMonth(month, -1); render(); },
  'next-month': () => { month = shiftMonth(month, 1); render(); },
  'add-category': () => categorySheet(null),
  'edit-category': (id) => categorySheet(id),
  'delete-category': (id) => {
    if (!confirm('Delete this category? Its transactions will become "Uncategorized".')) return;
    state.categories = state.categories.filter((c) => c.id !== id);
    state.entries.forEach((e) => { if (e.categoryId === id) e.categoryId = null; });
    commit('Category deleted');
  },
  'toggle-setup': (id) => {
    const s = state.setup.find((x) => x.id === id);
    if (!s) return;
    s.done = !s.done;
    saveState();
    render();
  },
  'add-setup': () => setupSheet(null),
  'edit-setup': (id) => setupSheet(id),
  'delete-setup': (id) => {
    if (!confirm('Delete this checklist item?')) return;
    state.setup = state.setup.filter((s) => s.id !== id);
    commit('Item deleted');
  },
  'add-goal': () => goalSheet(null),
  'open-goal': (id) => goalSheet(id),
  'goal-template': (i) => {
    const [name, icon] = GOAL_TEMPLATES[Number(i)];
    const el = $('#sheetContent form').elements;
    el.goalName.value = name;
    const radio = [...el.icon].find((r) => r.value === icon);
    if (radio) radio.checked = true;
    el.goalTarget.focus();
  },
  'goal-add': (id) => changeGoal(id, 1),
  'goal-remove': (id) => changeGoal(id, -1),
  'delete-goal': (id) => {
    if (!confirm('Delete this goal?')) return;
    state.goals = state.goals.filter((g) => g.id !== id);
    commit('Goal deleted');
  },
  settings: () => settingsSheet(),
  'close-sheet': () => closeSheet(),
  export: () => exportBackup(),
  import: () => $('#importFile').click(),
  reset: () => {
    if (!confirm('Erase ALL your Maple Budget data on this device? This cannot be undone. (Export a backup first if you might need it.)')) return;
    state = seedState();
    commit('Started fresh');
  },
};

const FORMS = { entry: saveEntry, category: saveCategory, setup: saveSetup, goal: saveGoal, settings: saveSettings };

document.addEventListener('click', (ev) => {
  if (ev.target === $('#sheet')) return closeSheet();
  const tabBtn = ev.target.closest('[data-tab]');
  if (tabBtn) {
    tab = tabBtn.dataset.tab;
    search = '';
    render();
    window.scrollTo(0, 0);
    return;
  }
  const btn = ev.target.closest('[data-action]');
  if (btn && ACTIONS[btn.dataset.action]) {
    ev.preventDefault();
    ACTIONS[btn.dataset.action](btn.dataset.id, btn);
  }
});

document.addEventListener('submit', (ev) => {
  const form = ev.target.closest('form[data-form]');
  if (!form) return;
  ev.preventDefault();
  FORMS[form.dataset.form]?.(form);
});

document.addEventListener('keydown', (ev) => {
  if (ev.key === 'Escape' && !$('#sheet').hidden) closeSheet();
});

// Another open tab changed the data: pick it up.
window.addEventListener('storage', (ev) => {
  if (ev.key === STORE_KEY) { state = loadState(); render(); }
});

let toastTimer;
function toast(message) {
  const el = $('#toast');
  el.textContent = message;
  el.classList.add('show');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => el.classList.remove('show'), 1800);
}

/* ---------- Start ---------- */

saveState();
render();

// Offline support: lets the app open without internet once it has been visited.
if ('serviceWorker' in navigator && (location.protocol === 'https:' || location.hostname === 'localhost')) {
  window.addEventListener('load', () => navigator.serviceWorker.register('sw.js').catch(() => {}));
}
