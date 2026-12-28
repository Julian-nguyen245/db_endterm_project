'use strict';
/* FlowSpace (bản đồ án CSDL): giao diện HTML thuần, mọi dữ liệu đọc/ghi qua API -> PostgreSQL. */

// ---------- helpers ----------
const COLORS = { Sky: '#5b8def', Emerald: '#3f9e7c', Amber: '#c98a2e', Rose: '#d1566b', Purple: '#8a6fd1', Cyan: '#3e9ea8', Teal: '#2f9a8f', Lime: '#7fa933', Orange: '#d9743a', Pink: '#d1639f', Blue: '#3b6fd4', Slate: '#718096' };
const CATEGORIES = ['Coding', 'Study', 'Reading', 'Health', 'Work', 'General'];
const DAYS = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const ICON = {
  cal: '<path d="M8 2v4M16 2v4M3 10h18M5 4h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2z"/>',
  tasks: '<path d="m9 11 3 3L22 4M21 12v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11"/>',
  goals: '<circle cx="12" cy="12" r="10"/><circle cx="12" cy="12" r="6"/><circle cx="12" cy="12" r="2"/>',
  notes: '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8zM14 2v6h6M8 13h8M8 17h8"/>',
  users: '<path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM22 21v-2a4 4 0 0 0-3-3.9M16 3.1a4 4 0 0 1 0 7.8"/>',
};
const svg = (k) => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${ICON[k]}</svg>`;
const VIEWS = [['timetable', 'Timetable', 'cal'], ['tasks', 'Tasks', 'tasks'], ['goals', 'Goals', 'goals'], ['notes', 'Notes', 'notes'], ['users', 'Users', 'users']];

const $ = (s, r = document) => r.querySelector(s);
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const pad = (n) => String(n).padStart(2, '0');
const ymd = (d) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
const parseYmd = (s) => { const [y, m, d] = s.split('-').map(Number); return new Date(y, m - 1, d); };
const addDays = (s, n) => { const d = parseYmd(s); d.setDate(d.getDate() + n); return ymd(d); };
const mondayOf = (s) => { const d = parseYmd(s); d.setDate(d.getDate() - ((d.getDay() + 6) % 7)); return ymd(d); };
const today = () => ymd(new Date());
const hm = (t) => String(t || '').slice(0, 5);
const toMin = (t) => { const [h, m] = hm(t).split(':').map(Number); return h * 60 + m; };
const shortDate = (s) => parseYmd(s).toLocaleDateString('en-GB', { weekday: 'short', day: 'numeric', month: 'short' });
const accent = (c) => COLORS[c] || COLORS.Sky;
function fmtMin(m) {
  m = Math.round(m || 0);
  if (m < 60) return `${m}m`;
  return m % 60 ? `${Math.floor(m / 60)}h ${m % 60}m` : `${m / 60}h`;
}
function deadlineStatus(deadline) {
  const diff = Math.round((parseYmd(deadline) - parseYmd(today())) / 864e5);
  if (diff < 0) return { label: `${-diff}d overdue`, late: true };
  if (diff === 0) return { label: 'Due today', late: false };
  if (diff === 1) return { label: 'Due tomorrow', late: false };
  return { label: `${diff}d left`, late: false };
}

// ---------- state & api ----------
const state = { token: localStorage.getItem('fs_token'), data: null, view: localStorage.getItem('fs_view') || 'timetable', weekOf: mondayOf(today()), showDone: false, search: '', users: [] };
const app = $('#app');

async function api(method, path, body) {
  const res = await fetch('/api/' + path, {
    method,
    headers: { 'Content-Type': 'application/json', ...(state.token ? { Authorization: 'Bearer ' + state.token } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  const json = await res.json().catch(() => ({}));
  if (res.status === 401 && state.token) { signedOut(); throw new Error(json.error); }
  if (!res.ok) throw new Error(json.error || 'Request failed');
  return json;
}
function toast(msg, bad) {
  const t = $('#toast'); t.textContent = msg; t.className = 'show' + (bad ? ' bad' : '');
  clearTimeout(toast.t); toast.t = setTimeout(() => (t.className = ''), 2600);
}
const guard = (fn) => async (...a) => { try { await fn(...a); } catch (e) { toast(e.message, true); } };
function applyTheme(t) { document.documentElement.dataset.theme = t; localStorage.setItem('fs_theme', t); }
applyTheme(localStorage.getItem('fs_theme') || 'light');

async function load() {
  state.data = await api('GET', 'bootstrap');
  applyTheme(state.data.me.theme);
  render();
}
function signedOut() { state.token = null; state.data = null; localStorage.removeItem('fs_token'); renderAuth(); }

// ---------- auth ----------
function renderAuth(mode = 'login') {
  app.innerHTML = `
    <div class="auth"><div class="auth-card">
      <h1>FlowSpace</h1><p class="secondary">Plan your week, track goals, keep notes.</p>
      <div class="seg"><button data-mode="login" class="${mode === 'login' ? 'on' : ''}">Sign in</button><button data-mode="register" class="${mode === 'register' ? 'on' : ''}">Create account</button></div>
      <form id="auth-form" class="stack">
        ${mode === 'register' ? '<label class="field">Display name<input class="input" name="display_name" autocomplete="name"></label>' : ''}
        <label class="field">Username<input class="input" name="username" required autocomplete="username" autocapitalize="none"></label>
        <label class="field">Password<input class="input" type="password" name="password" required autocomplete="${mode === 'login' ? 'current-password' : 'new-password'}"></label>
        <label class="row small secondary"><input type="checkbox" id="showpw"> Show password</label>
        <div class="err" id="auth-err"></div>
        <button class="btn primary">${mode === 'login' ? 'Sign in' : 'Create account'}</button>
      </form>
      <div class="hint">Demo accounts: <code>an</code> and <code>binh</code>, password <code>123456</code>. Each account sees only its own data.</div>
    </div></div>`;
  app.querySelectorAll('[data-mode]').forEach((b) => (b.onclick = () => renderAuth(b.dataset.mode)));
  $('#showpw').onchange = (e) => { $('#auth-form').password.type = e.target.checked ? 'text' : 'password'; };
  $('#auth-form').onsubmit = async (e) => {
    e.preventDefault();
    const body = Object.fromEntries(new FormData(e.target));
    try {
      const { token } = await api('POST', mode, body);
      state.token = token; localStorage.setItem('fs_token', token);
      await load();
    } catch (err) { $('#auth-err').textContent = err.message; }
  };
}

// ---------- shell ----------
function render() {
  const d = state.data; if (!d) return;
  const title = VIEWS.find((v) => v[0] === state.view)[1];
  app.innerHTML = `
    <div class="shell">
      <aside class="side">
        <div class="brand">FlowSpace</div>
        ${VIEWS.map(([id, label, ic]) => `<button class="nav ${id === state.view ? 'on' : ''}" data-view="${id}">${svg(ic)}${label}</button>`).join('')}
        <div class="me small"><b>${esc(d.me.display_name)}</b><div class="muted">@${esc(d.me.username)}</div></div>
      </aside>
      <div class="main">
        <header class="top">
          <h2 class="grow">${title}</h2>
          <div class="who small"><b>${esc(d.me.display_name)}</b><div class="muted">@${esc(d.me.username)}</div></div>
          <button class="btn" id="theme">${d.me.theme === 'dark' ? 'Light' : 'Dark'}</button>
          <button class="btn" id="signout">Sign out</button>
        </header>
        <main class="content" id="view"></main>
      </div>
      <nav class="tabs">${VIEWS.map(([id, label, ic]) => `<button class="${id === state.view ? 'on' : ''}" data-view="${id}">${svg(ic)}${label}</button>`).join('')}</nav>
    </div>`;
  app.querySelectorAll('[data-view]').forEach((b) => (b.onclick = () => { state.view = b.dataset.view; localStorage.setItem('fs_view', state.view); render(); }));
  $('#theme').onclick = guard(async () => {
    const t = d.me.theme === 'dark' ? 'light' : 'dark';
    await api('PATCH', 'me', { theme: t }); d.me.theme = t; applyTheme(t); render();
  });
  $('#signout').onclick = guard(async () => { await api('POST', 'logout'); signedOut(); });
  const v = $('#view');
  ({ timetable: viewTimetable, tasks: viewTasks, goals: viewGoals, notes: viewNotes, users: viewUsers })[state.view](v);
}

// ---------- modal ----------
function openModal({ title, html, submitLabel = 'Save', onSubmit, onDelete, deleteLabel = 'Delete', noSubmit, onOpen }) {
  const root = $('#modal-root');
  root.innerHTML = `<div class="overlay"><form class="modal" role="dialog" aria-modal="true" aria-label="${esc(title)}">
    <h3>${esc(title)}</h3>${html}<div class="err" id="m-err"></div>
    <div class="actions">${noSubmit ? '' : `<button class="btn primary">${submitLabel}</button>`}<button type="button" class="btn" id="m-cancel">${noSubmit ? 'Close' : 'Cancel'}</button>
    <span class="grow"></span>${onDelete ? `<button type="button" class="btn danger" id="m-del">${deleteLabel}</button>` : ''}</div></form></div>`;
  const close = () => (root.innerHTML = '');
  const form = $('form', root);
  $('#m-cancel').onclick = close;
  $('.overlay', root).onmousedown = (e) => { if (e.target.classList.contains('overlay')) close(); };
  const onKey = (e) => { if (e.key === 'Escape') { close(); document.removeEventListener('keydown', onKey); } };
  document.addEventListener('keydown', onKey);
  const run = (fn) => async (e) => {
    e?.preventDefault();
    try { await fn(Object.fromEntries(new FormData(form)), form); close(); await load(); }
    catch (err) { $('#m-err').textContent = err.message; }
  };
  if (onSubmit) form.onsubmit = run(onSubmit); else form.onsubmit = (e) => e.preventDefault();
  if (onDelete) $('#m-del').onclick = () => {
    const b = $('#m-del');
    if (b.dataset.sure) return run(() => onDelete())();
    b.dataset.sure = 1; b.textContent = 'Click again to confirm';
  };
  onOpen?.(form, close);
  const first = form.querySelector('input:not([type=hidden]), textarea, select'); first?.focus();
  return close;
}
const fld = (label, inner) => `<label class="field">${label}${inner}</label>`;
// Ô ngày của trình duyệt hiện theo ngôn ngữ của máy (có máy là tháng trước ngày). Để luôn là ngày/tháng/năm,
// phủ ô thật (trong suốt, vẫn giữ giá trị yyyy-mm-dd) lên một ô chữ tự định dạng.
const dmy = (s) => (s ? s.split('-').reverse().join('/') : 'dd/mm/yyyy');
const inp = (name, val = '', attrs = '') => (attrs.includes('type="date"')
  ? `<span class="datebox"><span class="input">${esc(dmy(val))}</span><input name="${name}" value="${esc(val)}" ${attrs}></span>`
  : `<input class="input" name="${name}" value="${esc(val)}" ${attrs}>`);
document.addEventListener('input', (e) => { if (e.target.matches('.datebox input')) e.target.previousElementSibling.textContent = dmy(e.target.value); });
document.addEventListener('click', (e) => { if (e.target.matches('.datebox input')) e.target.showPicker?.(); });
const opts = (list, sel, blank) => (blank != null ? `<option value="">${esc(blank)}</option>` : '') + list.map(([v, l]) => `<option value="${esc(v)}" ${String(v) === String(sel ?? '') ? 'selected' : ''}>${esc(l)}</option>`).join('');
const swatches = (sel) => `<div class="swatches" role="radiogroup" aria-label="Colour">${Object.entries(COLORS).map(([k, c]) => `<label title="${k}"><input type="radio" name="color" value="${k}" ${k === (sel || 'Sky') ? 'checked' : ''}><span style="background:${c}"></span></label>`).join('')}</div>`;
const catSelect = (sel) => fld('Category', `<select class="input" name="category">${opts(CATEGORIES.map((c) => [c, c]), sel, 'None')}</select>`);

// ---------- Timetable ----------
function viewTimetable(v) {
  const d = state.data, hh = 44;
  const days = Array.from({ length: 7 }, (_, i) => addDays(state.weekOf, i));
  const weekEnd = days[6];
  // Khung giờ mặc định là giờ làm việc của user; nới rộng ra nếu tuần này có block nằm ngoài khung để block không bị ẩn.
  const weekItems = [...d.events.filter((e) => e.date >= days[0] && e.date <= weekEnd), ...d.fixed.filter((f) => f.start_week <= days[0])];
  const h0 = Math.min(d.me.work_start_hour, ...weekItems.map((e) => Math.floor(toMin(e.start_time) / 60)));
  const h1 = Math.max(d.me.work_end_hour, ...weekItems.map((e) => Math.ceil(toMin(e.end_time) / 60)));
  const label = `${parseYmd(days[0]).toLocaleDateString('en-GB', { day: 'numeric', month: 'short' })} – ${parseYmd(weekEnd).toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric' })}`;
  const due = d.tasks.filter((t) => !t.completed && t.deadline && t.deadline >= days[0] && t.deadline <= weekEnd);
  const blocks = (i) => {
    const date = days[i];
    const items = [
      ...d.events.filter((e) => e.date === date).map((e) => ({ ...e, kind: 'event' })),
      ...d.fixed.filter((f) => f.day_of_week === i && f.start_week <= days[0]).map((f) => ({ ...f, kind: 'fixed' })),
    ];
    return items.map((e) => {
      const s = Math.max(toMin(e.start_time), h0 * 60), en = Math.min(toMin(e.end_time), h1 * 60);
      if (en <= s) return '';
      const top = ((s - h0 * 60) / 60) * hh, height = Math.max(((en - s) / 60) * hh - 2, 18);
      return `<button class="block ${e.kind}" style="top:${top}px;height:${height}px;--bar:${accent(e.color)}" data-kind="${e.kind}" data-id="${e.id}"><b>${esc(e.title)}</b><small>${hm(e.start_time)}–${hm(e.end_time)}</small></button>`;
    }).join('');
  };
  v.innerHTML = `
    <div class="row" style="margin-bottom:16px;flex-wrap:wrap">
      <button class="btn" id="prev" aria-label="Previous week">‹</button><button class="btn" id="now">This week</button><button class="btn" id="next" aria-label="Next week">›</button>
      <b style="margin-left:6px">${label}</b><span class="grow"></span>
      <button class="btn primary" id="add">New block</button>
    </div>
    <div class="tt" style="--hh:${hh}px"><div class="tt-grid">
      <div class="tt-head"></div>
      ${days.map((x, i) => `<div class="tt-head ${x === today() ? 'today' : ''}">${DAYS[i].slice(0, 3)} <b>${parseYmd(x).getDate()}</b></div>`).join('')}
      ${due.length ? `<div class="tt-due small muted">Due</div>${days.map((x) => `<div class="tt-due">${due.filter((t) => t.deadline === x).map((t) => `<span class="chip" data-task="${t.id}" title="${esc(t.title)}">⏳ ${esc(t.title)}</span>`).join('')}</div>`).join('')}` : ''}
      <div class="tt-hours">${Array.from({ length: h1 - h0 }, (_, k) => `<div>${pad(h0 + k)}:00</div>`).join('')}</div>
      ${days.map((_, i) => `<div class="tt-col">${Array.from({ length: h1 - h0 }, () => '<div class="line"></div>').join('')}${blocks(i)}</div>`).join('')}
    </div></div>
    ${d.events.length + d.fixed.length === 0 ? '<p class="muted small" style="margin-top:12px">Nothing scheduled yet. Add a one-time block or a weekly repeat.</p>' : ''}`;
  $('#prev').onclick = () => { state.weekOf = addDays(state.weekOf, -7); render(); };
  $('#next').onclick = () => { state.weekOf = addDays(state.weekOf, 7); render(); };
  $('#now').onclick = () => { state.weekOf = mondayOf(today()); render(); };
  $('#add').onclick = () => blockModal(null, 'event');
  v.querySelectorAll('.block').forEach((b) => (b.onclick = () => {
    const list = b.dataset.kind === 'fixed' ? d.fixed : d.events;
    blockModal(list.find((x) => x.id === b.dataset.id), b.dataset.kind);
  }));
  v.querySelectorAll('[data-task]').forEach((c) => (c.onclick = () => taskModal(d.tasks.find((t) => t.id === c.dataset.task))));
}

function blockModal(item, kind) {
  const d = state.data, isNew = !item;
  const html = `
    ${isNew ? `<div class="seg" style="margin-bottom:14px"><button type="button" data-k="event" class="${kind === 'event' ? 'on' : ''}">One-time</button><button type="button" data-k="fixed" class="${kind === 'fixed' ? 'on' : ''}">Repeats weekly</button></div>` : ''}
    <input type="hidden" name="kind" value="${kind}">
    <div class="stack">
      ${fld('Title', inp('title', item?.title, 'required'))}
      <div class="grid2" data-for="event">${fld('Date', inp('date', item?.date || (state.weekOf <= today() && today() <= addDays(state.weekOf, 6) ? today() : state.weekOf), 'type="date"'))}
        ${fld('Linked task', `<select class="input" name="task_id">${opts(d.tasks.map((t) => [t.id, t.title]), item?.task_id, 'None')}</select>`)}</div>
      <div class="grid2" data-for="fixed">${fld('Day', `<select class="input" name="day_of_week">${opts(DAYS.map((x, i) => [i, x]), item?.day_of_week ?? ((new Date().getDay() + 6) % 7))}</select>`)}
        ${fld('Repeats from week of', inp('start_week', item?.start_week || state.weekOf, 'type="date"'))}</div>
      <div class="grid2">${fld('Start', inp('start_time', hm(item?.start_time) || '09:00', 'type="time" required'))}${fld('End', inp('end_time', hm(item?.end_time) || '10:00', 'type="time" required'))}</div>
      <div class="grid2">${catSelect(item?.category)}${fld('Colour', swatches(item?.color))}</div>
    </div>`;
  openModal({
    title: isNew ? 'New block' : kind === 'fixed' ? 'Edit weekly block' : 'Edit block', html,
    onOpen(form) {
      const sync = (k) => { form.kind.value = k; form.querySelectorAll('[data-for]').forEach((x) => x.classList.toggle('hidden', x.dataset.for !== k)); form.querySelectorAll('[data-k]').forEach((b) => b.classList.toggle('on', b.dataset.k === k)); };
      form.querySelectorAll('[data-k]').forEach((b) => (b.onclick = () => sync(b.dataset.k)));
      sync(kind);
    },
    async onSubmit(f) {
      const body = { title: f.title, start_time: f.start_time, end_time: f.end_time, category: f.category, color: f.color };
      if (f.kind === 'fixed' && !f.start_week) throw new Error('Cần chọn tuần bắt đầu lặp');
      if (f.kind === 'fixed') Object.assign(body, { day_of_week: +f.day_of_week, start_week: mondayOf(f.start_week) });
      else Object.assign(body, { date: f.date, task_id: f.task_id });
      const res = f.kind === 'fixed' ? 'fixed' : 'events';
      if (isNew) await api('POST', res, body); else await api('PATCH', `${res}/${item.id}`, body);
    },
    onDelete: isNew ? null : () => api('DELETE', `${kind === 'fixed' ? 'fixed' : 'events'}/${item.id}`),
  });
}

// ---------- Tasks ----------
function viewTasks(v) {
  const d = state.data, goalName = (id) => d.goals.find((g) => g.id === id)?.title;
  const open = d.tasks.filter((t) => !t.completed), done = d.tasks.filter((t) => t.completed);
  const row = (t) => {
    const ds = t.deadline && !t.completed ? deadlineStatus(t.deadline) : null;
    return `<div class="item ${t.completed ? 'done' : ''}" style="--bar:${t.category ? accent({ Coding: 'Purple', Study: 'Sky', Reading: 'Amber', Health: 'Emerald', Work: 'Slate', General: 'Slate' }[t.category]) : 'var(--border)'}">
      <input type="checkbox" class="chk" data-done="${t.id}" ${t.completed ? 'checked' : ''} aria-label="Mark done">
      <div class="grow"><div class="title">${esc(t.title)}</div>
        <div class="row small muted" style="flex-wrap:wrap;gap:6px">
          ${t.priority === 'high' ? '<span class="chip high">High</span>' : t.priority === 'low' ? '<span class="chip">Low</span>' : ''}
          ${t.category ? `<span>${esc(t.category)}</span>` : ''}${t.progress_task_id ? `<span>→ ${esc(goalName(t.progress_task_id) || '')}</span>` : ''}
          ${t.actual_minutes || t.estimated_minutes ? `<span>${fmtMin(t.actual_minutes)}${t.estimated_minutes ? ' / ' + fmtMin(t.estimated_minutes) : ''}</span>` : ''}
        </div></div>
      ${ds ? `<span class="chip ${ds.late ? 'late' : ''}">${ds.label} · ${shortDate(t.deadline).split(',')[0]}</span>` : ''}
      <button class="btn ghost" data-log="${t.id}">Log time</button>${d.sessions.some((s) => s.task_id === t.id) ? `<button class="btn ghost" data-hist="${t.id}">Sessions</button>` : ''}<button class="btn ghost" data-edit="${t.id}">Edit</button></div>`;
  };
  const dueOnly = open.filter((t) => !t.date).sort((a, b) => a.deadline.localeCompare(b.deadline));
  const dates = [...new Set(open.filter((t) => t.date).map((t) => t.date))].sort();
  const section = (h, list) => `<div class="group"><h3>${h}</h3>${list.map(row).join('')}</div>`;
  v.innerHTML = `
    <div class="row" style="margin-bottom:16px"><label class="row small secondary"><input type="checkbox" id="showdone" ${state.showDone ? 'checked' : ''}> Show completed (${done.length})</label><span class="grow"></span><button class="btn primary" id="add">New task</button></div>
    ${d.tasks.length === 0 ? '<div class="empty">No tasks yet.<br><br><button class="btn primary" id="add2">Create your first task</button></div>' : ''}
    ${dueOnly.length ? section('Due by · no fixed time', dueOnly) : ''}
    ${dates.map((x) => section(`${x === today() ? 'Today' : shortDate(x)}${x < today() ? ' <span class="chip late">earlier</span>' : ''}`, open.filter((t) => t.date === x))).join('')}
    ${state.showDone && done.length ? section('Completed', done) : ''}`;
  $('#add').onclick = $('#add2') ? ($('#add2').onclick = () => taskModal()) : () => taskModal();
  $('#showdone').onchange = (e) => { state.showDone = e.target.checked; render(); };
  v.querySelectorAll('[data-edit]').forEach((b) => (b.onclick = () => taskModal(d.tasks.find((t) => t.id === b.dataset.edit))));
  v.querySelectorAll('[data-log]').forEach((b) => (b.onclick = () => logModal({ task: d.tasks.find((t) => t.id === b.dataset.log) })));
  v.querySelectorAll('[data-hist]').forEach((b) => (b.onclick = () => historyModal({ task: d.tasks.find((t) => t.id === b.dataset.hist) })));
  v.querySelectorAll('[data-done]').forEach((c) => (c.onchange = guard(async () => { await api('PATCH', `tasks/${c.dataset.done}`, { completed: c.checked }); await load(); })));
}

function taskModal(t, preset = {}) {
  const d = state.data, isNew = !t;
  const dueMode = t ? !!t.deadline : !!preset.dueBy; // task có deadline mở ở chế độ "Due by" để Save không xóa mất deadline
  openModal({
    title: isNew ? 'New task' : 'Edit task',
    html: `<div class="stack">
      <div class="seg"><button type="button" data-m="sched" class="${dueMode ? '' : 'on'}">Scheduled</button><button type="button" data-m="due" class="${dueMode ? 'on' : ''}">Due by</button></div>
      <input type="hidden" name="mode" value="${dueMode ? 'due' : 'sched'}">
      ${fld('Title', inp('title', t?.title, 'required'))}
      ${fld('Description', `<textarea class="input" name="description" style="min-height:60px">${esc(t?.description)}</textarea>`)}
      <div class="grid2"><div data-for="sched">${fld('Date', inp('date', t?.date || today(), 'type="date"'))}</div>
        <div data-for="due">${fld('Deadline', inp('deadline', t?.deadline || today(), 'type="date"'))}</div>
        <div data-for="due">${fld('Plan to do on (optional)', inp('plan', t?.date || '', 'type="date"'))}</div></div>
      <div class="grid2">${fld('Priority', `<select class="input" name="priority">${opts([['low', 'Low'], ['medium', 'Medium'], ['high', 'High']], t?.priority || 'medium')}</select>`)}
        ${fld('Estimate (minutes)', inp('estimated_minutes', t?.estimated_minutes, 'type="number" min="1"'))}</div>
      <div class="grid2">${catSelect(t?.category)}${fld('Goal', `<select class="input" name="progress_task_id">${opts(d.goals.map((g) => [g.id, g.title]), t?.progress_task_id, 'None')}</select>`)}</div></div>`,
    onOpen(form) {
      const sync = (m) => { form.mode.value = m; form.querySelectorAll('[data-for]').forEach((x) => x.classList.toggle('hidden', x.dataset.for !== m)); form.querySelectorAll('[data-m]').forEach((b) => b.classList.toggle('on', b.dataset.m === m)); };
      form.querySelectorAll('[data-m]').forEach((b) => (b.onclick = () => sync(b.dataset.m)));
      sync(form.mode.value);
    },
    async onSubmit(f) {
      const due = f.mode === 'due';
      const body = { title: f.title, description: f.description, priority: f.priority, estimated_minutes: f.estimated_minutes, category: f.category, progress_task_id: f.progress_task_id,
        date: due ? f.plan : f.date, deadline: due ? f.deadline : '' };
      if (isNew) await api('POST', 'tasks', body); else await api('PATCH', `tasks/${t.id}`, body);
    },
    onDelete: isNew ? null : () => api('DELETE', `tasks/${t.id}`),
  });
}

// ---------- Time logging ----------
function logModal({ goal, task }) {
  const d = state.data;
  const nowLocal = new Date(Date.now() - new Date().getTimezoneOffset() * 6e4).toISOString().slice(0, 16);
  openModal({
    title: 'Log time',
    html: `<div class="stack">
      ${fld('What did you work on?', inp('title', task?.title || goal?.title || '', 'required'))}
      <div class="grid2">${fld('Minutes', inp('duration_minutes', 25, 'type="number" min="1" required'))}${fld('Started at', inp('start_time', nowLocal, 'type="datetime-local" required'))}</div>
      ${fld('Goal', `<select class="input" name="progress_task_id">${opts(d.goals.map((g) => [g.id, g.title]), goal?.id || task?.progress_task_id, 'None')}</select>`)}
      ${fld('Task', `<select class="input" name="task_id">${opts(d.tasks.map((t) => [t.id, t.title]), task?.id, 'None')}</select>`)}
      ${fld('Note (optional)', inp('note'))}</div>
      <p class="muted small" style="margin-top:10px">The database trigger adds these minutes to the goal and the task.</p>`,
    async onSubmit(f) {
      await api('POST', 'sessions', { ...f, start_time: new Date(f.start_time).toISOString() });
      toast('Time logged');
    },
  });
}

// ---------- Goals ----------
function weekMinutes(sessions, goalIds) {
  const from = new Date(parseYmd(mondayOf(today()))).getTime(), to = from + 7 * 864e5;
  return sessions.filter((s) => goalIds.includes(s.progress_task_id) && +new Date(s.start_time) >= from && +new Date(s.start_time) < to).reduce((a, s) => a + s.duration_minutes, 0);
}
function viewGoals(v) {
  const d = state.data;
  const kids = (g) => d.goals.filter((x) => x.parent_goal_id === g.id);
  const roll = (g) => [g, ...kids(g)];
  const top = d.goals.filter((g) => !g.parent_goal_id);
  const card = (g) => {
    const ids = roll(g).map((x) => x.id), actual = roll(g).reduce((a, x) => a + x.actual_minutes, 0), week = weekMinutes(d.sessions, ids);
    const pct = g.target_minutes ? Math.min(100, (actual / g.target_minutes) * 100) : 0;
    const wpct = g.weekly_target_minutes ? Math.min(100, (week / g.weekly_target_minutes) * 100) : 0;
    const expired = g.duration_days && Date.now() > +new Date(g.created_at) + g.duration_days * 864e5;
    return `<div class="card stack" style="--bar:${accent(g.color)}">
      <div class="row"><div class="grow"><b>${esc(g.title)}</b> ${expired ? '<span class="chip late">Expired</span>' : ''}<div class="small muted">${esc(g.category || '')}${g.description ? ' · ' + esc(g.description) : ''}</div></div>
        <button class="btn ghost" data-edit="${g.id}">Edit</button></div>
      <div><div class="row small"><span class="grow">Total</span><span>${fmtMin(actual)}${g.target_minutes ? ' / ' + fmtMin(g.target_minutes) : ' · no target'}</span></div>${g.target_minutes ? `<div class="bar"><i style="width:${pct}%"></i></div>` : ''}</div>
      ${g.weekly_target_minutes ? `<div><div class="row small"><span class="grow">This week</span><span>${fmtMin(week)} / ${fmtMin(g.weekly_target_minutes)}</span></div><div class="bar"><i style="width:${wpct}%"></i></div></div>` : ''}
      <div class="row"><button class="btn" data-log="${g.id}">Log time</button><button class="btn" data-hist="${g.id}">Sessions</button><button class="btn ghost" data-sub="${g.id}">+ Subgoal</button></div>
      ${kids(g).length ? `<div class="sub">${kids(g).map((k) => `<div class="row small"><span class="grow">${esc(k.title)}</span><span class="muted">${fmtMin(k.actual_minutes)}${k.target_minutes ? ' / ' + fmtMin(k.target_minutes) : ''}</span><button class="btn ghost" data-log="${k.id}">Log</button><button class="btn ghost" data-edit="${k.id}">Edit</button></div>`).join('')}</div>` : ''}
    </div>`;
  };
  v.innerHTML = `<div class="row" style="margin-bottom:16px"><span class="grow"></span><button class="btn primary" id="add">New goal</button></div>
    ${top.length ? `<div class="cards">${top.map(card).join('')}</div>` : '<div class="empty">No goals yet.<br><br><button class="btn primary" id="add2">Create your first goal</button></div>'}`;
  $('#add').onclick = () => goalModal();
  if ($('#add2')) $('#add2').onclick = () => goalModal();
  v.querySelectorAll('[data-edit]').forEach((b) => (b.onclick = () => goalModal(d.goals.find((g) => g.id === b.dataset.edit))));
  v.querySelectorAll('[data-log]').forEach((b) => (b.onclick = () => logModal({ goal: d.goals.find((g) => g.id === b.dataset.log) })));
  v.querySelectorAll('[data-sub]').forEach((b) => (b.onclick = () => goalModal(null, b.dataset.sub)));
  v.querySelectorAll('[data-hist]').forEach((b) => (b.onclick = () => historyModal({ goal: d.goals.find((g) => g.id === b.dataset.hist) })));
}

function goalModal(g, parentId) {
  const d = state.data, isNew = !g;
  const hasKids = g && d.goals.some((x) => x.parent_goal_id === g.id);
  const parents = d.goals.filter((x) => !x.parent_goal_id && x.id !== g?.id);
  const hrs = (m) => (m ? +(m / 60).toFixed(2) : '');
  openModal({
    title: isNew ? (parentId ? 'New subgoal' : 'New goal') : 'Edit goal',
    html: `<div class="stack">
      ${fld('Title', inp('title', g?.title, 'required'))}${fld('Description', inp('description', g?.description))}
      <div class="grid2">${fld('Total target (hours, optional)', inp('target_hours', hrs(g?.target_minutes), 'type="number" min="0" step="0.25"'))}
        ${fld('Weekly target (hours)', inp('weekly_hours', hrs(g?.weekly_target_minutes), 'type="number" min="0" step="0.25"'))}</div>
      <div class="grid2">${fld('Duration (days, optional)', inp('duration_days', g?.duration_days, 'type="number" min="1"'))}
        ${hasKids ? '' : fld('Parent goal', `<select class="input" name="parent_goal_id">${opts(parents.map((x) => [x.id, x.title]), g?.parent_goal_id || parentId, 'None (top level)')}</select>`)}</div>
      <div class="grid2">${catSelect(g?.category)}${fld('Colour', swatches(g?.color))}</div></div>`,
    async onSubmit(f) {
      const mins = (h) => (h ? Math.round(parseFloat(h) * 60) : '');
      const body = { title: f.title, description: f.description, target_minutes: mins(f.target_hours), weekly_target_minutes: mins(f.weekly_hours), duration_days: f.duration_days, category: f.category, color: f.color };
      if ('parent_goal_id' in f) body.parent_goal_id = f.parent_goal_id;
      if (isNew) await api('POST', 'goals', body); else await api('PATCH', `goals/${g.id}`, body);
    },
    onDelete: isNew ? null : () => api('DELETE', `goals/${g.id}`),
  });
}

// Danh sách session của một goal (gộp cả mục tiêu con) hoặc của một task.
function historyModal({ goal, task }) {
  const d = state.data, item = goal || task;
  const ids = goal ? [goal.id, ...d.goals.filter((x) => x.parent_goal_id === goal.id).map((x) => x.id)] : [];
  const list = d.sessions.filter((s) => (goal ? ids.includes(s.progress_task_id) : s.task_id === task.id));
  const goalName = (id) => d.goals.find((x) => x.id === id)?.title;
  // Với goal: ghi tên mục tiêu con nếu session thuộc mục tiêu con. Với task: ghi tên goal mà session gắn vào.
  const extra = (s) => (goal ? (s.progress_task_id !== goal.id ? goalName(s.progress_task_id) : '') : (s.progress_task_id ? goalName(s.progress_task_id) : ''));
  openModal({
    title: `Sessions · ${item.title}`, noSubmit: true,
    html: list.length ? `<div class="stack" style="gap:6px">${list.map((s) => `<div class="row"><div class="grow"><div>${esc(s.title)}</div><div class="small muted">${new Date(s.start_time).toLocaleString('en-GB', { dateStyle: 'medium', timeStyle: 'short' })}${extra(s) ? ' · ' + esc(extra(s)) : ''}${s.note ? ' · ' + esc(s.note) : ''}</div></div><b>${fmtMin(s.duration_minutes)}</b><button type="button" class="btn ghost danger" data-del="${s.id}">Delete</button></div>`).join('')}</div>` : '<p class="muted">No sessions logged yet.</p>',
    onOpen(form, close) {
      form.querySelectorAll('[data-del]').forEach((b) => (b.onclick = guard(async () => {
        if (!b.dataset.sure) { b.dataset.sure = 1; b.textContent = 'Sure?'; return; }
        await api('DELETE', `sessions/${b.dataset.del}`); close(); await load();
        const again = goal ? { goal: state.data.goals.find((x) => x.id === goal.id) } : { task: state.data.tasks.find((x) => x.id === task.id) };
        if (again.goal || again.task) historyModal(again);
      })));
    },
  });
}

// ---------- Notes ----------
function viewNotes(v) {
  const d = state.data, q = state.search.toLowerCase();
  const list = d.notes.filter((n) => !q || (n.title + ' ' + n.content + ' ' + n.tags.join(' ')).toLowerCase().includes(q));
  v.innerHTML = `<div class="row" style="margin-bottom:16px"><input class="input" id="q" placeholder="Search notes" value="${esc(state.search)}" style="max-width:280px"><span class="grow"></span><button class="btn primary" id="add">New note</button></div>
    ${list.length ? `<div class="cards">${list.map((n) => `<div class="card note" data-id="${n.id}" tabindex="0" role="button"><div class="row"><b class="grow">${esc(n.title)}</b>${n.pinned ? '<span class="chip">Pinned</span>' : ''}</div>
      <p>${esc(n.content)}</p>${n.tags.length ? `<div class="row small" style="margin-top:8px;flex-wrap:wrap">${n.tags.map((t) => `<span class="chip">#${esc(t)}</span>`).join('')}</div>` : ''}</div>`).join('')}</div>` : `<div class="empty">${d.notes.length ? 'No note matches your search.' : 'No notes yet.<br><br><button class="btn primary" id="add2">Write your first note</button>'}</div>`}`;
  $('#add').onclick = () => noteModal();
  if ($('#add2')) $('#add2').onclick = () => noteModal();
  $('#q').oninput = (e) => { state.search = e.target.value; const pos = e.target.selectionStart; render(); const q2 = $('#q'); q2.focus(); q2.setSelectionRange(pos, pos); };
  v.querySelectorAll('.note').forEach((c) => { const open = () => noteModal(d.notes.find((n) => n.id === c.dataset.id)); c.onclick = open; c.onkeydown = (e) => { if (e.key === 'Enter') open(); }; });
}
function noteModal(n) {
  const isNew = !n;
  openModal({
    title: isNew ? 'New note' : 'Edit note',
    html: `<div class="stack">${fld('Title', inp('title', n?.title, 'required'))}${fld('Content', `<textarea class="input" name="content">${esc(n?.content)}</textarea>`)}
      ${fld('Tags (comma separated)', inp('tags', (n?.tags || []).join(', ')))}
      <label class="row"><input type="checkbox" name="pinned" class="chk" ${n?.pinned ? 'checked' : ''}> Pin to top</label></div>`,
    async onSubmit(f) {
      const body = { title: f.title, content: f.content, pinned: f.pinned === 'on', tags: f.tags.split(',').map((x) => x.replace(/^[\s#]+/, '').trim()).filter(Boolean) };
      if (isNew) await api('POST', 'notes', body); else await api('PATCH', `notes/${n.id}`, body);
    },
    onDelete: isNew ? null : () => api('DELETE', `notes/${n.id}`),
  });
}

// ---------- Users (xem dữ liệu của nhiều tài khoản trong DB) ----------
async function viewUsers(v) {
  v.innerHTML = '<p class="muted">Loading…</p>';
  const users = await api('GET', 'users').catch((e) => { toast(e.message, true); return []; });
  v.innerHTML = `<p class="secondary" style="margin-bottom:16px;max-width:60ch">Every account is a row in the <code>users</code> table. You only ever see your own goals, tasks and notes; this page shows only counts for everyone.</p>
    <div class="card" style="padding:0;overflow:auto"><table><thead><tr><th>Account</th><th class="num">Goals</th><th class="num">Tasks done / total</th><th class="num">Notes</th><th class="num">Time logged</th></tr></thead><tbody>
    ${users.map((u) => `<tr class="${u.id === state.data.me.id ? 'me' : ''}"><td><b>${esc(u.display_name)}</b> <span class="muted">@${esc(u.username)}</span>${u.id === state.data.me.id ? ' <span class="chip">you</span>' : ''}</td><td class="num">${u.goals}</td><td class="num">${u.tasks_done} / ${u.tasks}</td><td class="num">${u.notes}</td><td class="num">${fmtMin(u.minutes)}</td></tr>`).join('')}</tbody></table></div>
    <div class="row" style="margin-top:16px"><span class="grow"></span><button class="btn danger" id="delacc">Delete my account</button></div>`;
  $('#delacc').onclick = deleteAccountModal;
}

// Xóa tài khoản: nhập lại mật khẩu để xác nhận. Không dùng onSubmit mặc định của openModal
// vì nó gọi load() sau khi lưu, mà lúc này tài khoản và token đã bị xóa.
function deleteAccountModal() {
  openModal({
    title: 'Delete account', submitLabel: 'Delete account', onSubmit() {},
    html: `<p class="secondary" style="margin-bottom:12px">This permanently deletes <b>@${esc(state.data.me.username)}</b> and all of its goals, tasks, timetable blocks, time sessions and notes. This cannot be undone.</p>
      ${fld('Enter your password to confirm', '<input class="input" type="password" name="password" required autocomplete="current-password">')}
      <label class="row small secondary" style="margin-top:10px"><input type="checkbox" id="showpw2"> Show password</label>`,
    onOpen(form, close) {
      $('#showpw2').onchange = (e) => { form.password.type = e.target.checked ? 'text' : 'password'; };
      form.onsubmit = async (e) => {
        e.preventDefault();
        try { await api('DELETE', 'me', { password: form.password.value }); close(); signedOut(); toast('Account deleted'); }
        catch (err) { $('#m-err').textContent = err.message; }
      };
    },
  });
}

// ---------- start ----------
if (state.token) load().catch(() => signedOut()); else renderAuth();
