// Server nhỏ nối trang HTML (thư mục public/) với PostgreSQL.
// Không dùng framework: chỉ có http của Node và thư viện `pg`.
// Mọi câu truy vấn đều có điều kiện user_id = người đang đăng nhập.

const http = require('http');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { Pool, types } = require('pg');

const PORT = process.env.PORT || 3000;
const DATABASE_URL = process.env.DATABASE_URL || 'postgres://flowspace:flowspace@localhost:5433/flowspace';

// date -> 'YYYY-MM-DD' (không để pg đổi thành Date theo múi giờ), bigint/count -> number
types.setTypeParser(1082, (v) => v);
types.setTypeParser(20, (v) => parseInt(v, 10));

const pool = new Pool({ connectionString: DATABASE_URL });
const PUBLIC_DIR = path.join(__dirname, 'public');
const DATA_FILE = path.join(__dirname, 'db', 'data.sql');
// Thứ tự theo khóa ngoại. Không xuất auth_sessions (chứa token đăng nhập).
const DATA_TABLES = ['users', 'progress_tasks', 'tasks', 'calendar_events', 'fixed_schedule_items', 'time_sessions', 'notes'];

// Các bảng được phép CRUD qua API. `cols`: cột client được ghi; `refs`: khóa ngoại phải thuộc cùng user.
const RESOURCES = {
  goals: {
    table: 'progress_tasks', order: 'created_at',
    cols: ['parent_goal_id', 'title', 'description', 'target_minutes', 'weekly_target_minutes', 'duration_days', 'category', 'color'],
    refs: { parent_goal_id: 'progress_tasks' },
  },
  tasks: {
    table: 'tasks', order: 'created_at',
    cols: ['progress_task_id', 'title', 'description', 'completed', 'date', 'deadline', 'priority', 'estimated_minutes', 'category'],
    refs: { progress_task_id: 'progress_tasks' },
  },
  events: {
    table: 'calendar_events', order: 'date, start_time',
    cols: ['task_id', 'title', 'description', 'date', 'start_time', 'end_time', 'color', 'category'],
    refs: { task_id: 'tasks' },
  },
  fixed: {
    table: 'fixed_schedule_items', order: 'day_of_week, start_time',
    cols: ['day_of_week', 'title', 'description', 'start_time', 'end_time', 'color', 'category', 'start_week'],
    refs: {},
  },
  sessions: {
    table: 'time_sessions', order: 'start_time desc',
    cols: ['progress_task_id', 'task_id', 'title', 'start_time', 'duration_minutes', 'note'],
    refs: { progress_task_id: 'progress_tasks', task_id: 'tasks' },
  },
  notes: {
    table: 'notes', order: 'pinned desc, updated_at desc',
    cols: ['title', 'content', 'tags', 'pinned'],
    refs: {},
  },
};

// Thông báo dễ đọc cho từng ràng buộc. Không dùng e.detail của Postgres: nó in nguyên dòng dữ liệu
// ("Failing row contains ..."), với bảng users là lộ cả password_hash.
const CONSTRAINT_MSG = {
  tasks_needs_date_or_deadline: 'Task cần có ngày dự kiến hoặc hạn chót',
  tasks_priority_check: 'Độ ưu tiên chỉ nhận low, medium hoặc high',
  tasks_estimated_minutes_check: 'Thời gian ước tính phải lớn hơn 0',
  progress_tasks_target_minutes_check: 'Mục tiêu tổng giờ phải lớn hơn 0',
  progress_tasks_weekly_target_minutes_check: 'Mục tiêu giờ mỗi tuần phải lớn hơn 0',
  progress_tasks_duration_days_check: 'Số ngày phải lớn hơn 0',
  calendar_events_check: 'Giờ kết thúc phải sau giờ bắt đầu',
  fixed_schedule_items_check: 'Giờ kết thúc phải sau giờ bắt đầu',
  fixed_schedule_items_day_of_week_check: 'Thứ trong tuần phải từ 0 (Thứ Hai) đến 6 (Chủ Nhật)',
  time_sessions_duration_minutes_check: 'Số phút phải lớn hơn 0',
  users_theme_check: 'Giao diện chỉ nhận light hoặc dark',
  users_username_key: 'Tên đăng nhập đã tồn tại',
};

function pgErrorMessage(e) {
  if (CONSTRAINT_MSG[e.constraint]) return CONSTRAINT_MSG[e.constraint];
  if (e.code === '23502') return `Thiếu giá trị cho cột ${e.column}`;
  if (e.code.startsWith('23')) return `Dữ liệu vi phạm ràng buộc ${e.constraint || ''}`.trim();
  return e.message; // 22xxx (sai kiểu dữ liệu): thông báo chỉ chứa giá trị client gửi lên
}

// Ghi toàn bộ dữ liệu hiện tại ra db/data.sql dưới dạng câu INSERT để mở đọc / xem git diff.
async function writeDataFile() {
  let out = '-- Bản sao dữ liệu, server.js tự ghi đè sau mỗi thay đổi trên web. Chỉ để xem: sửa file này không đổi database.\n';
  for (const table of DATA_TABLES) {
    const cols = (await pool.query(
      `select column_name from information_schema.columns where table_schema = 'public' and table_name = $1 order by ordinal_position`,
      [table])).rows.map((r) => r.column_name);
    const order = table === 'time_sessions' ? 'start_time, id' : 'created_at, id';
    const { rows } = await pool.query(
      `select concat_ws(', ', ${cols.map((c) => `quote_nullable(${c})`).join(', ')}) as v from ${table} order by ${order}`);
    out += `\n-- ${table}: ${rows.length} dòng\n`;
    for (const r of rows) out += `insert into ${table} (${cols.join(', ')}) values (${r.v});\n`;
  }
  await fs.promises.writeFile(DATA_FILE, out);
}

// Xếp hàng để hai request cùng lúc không ghi đè file lẫn nhau. Lỗi ghi file không làm hỏng request.
let dataFileQueue = Promise.resolve();
function saveDataFile() {
  dataFileQueue = dataFileQueue.then(writeDataFile).catch((e) => console.error('Không ghi được db/data.sql:', e.message));
  return dataFileQueue;
}

// In thay đổi ra terminal rồi cập nhật db/data.sql.
async function recordChange(action, table, row) {
  console.log(`[${new Date().toLocaleTimeString('vi-VN')}] ${action} ${table} ${JSON.stringify(row)}`);
  await saveDataFile();
}

class HttpError extends Error {
  constructor(status, message) { super(message); this.status = status; }
}

function send(res, status, body) {
  const data = JSON.stringify(body);
  res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8' });
  res.end(data);
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    // Quá 1 MB thì bỏ qua phần còn lại và báo lỗi khi đọc xong (không ngắt kết nối, để client nhận được 413).
    let raw = '', tooBig = false;
    req.on('data', (c) => { if (tooBig) return; raw += c; if (raw.length > 1e6) { tooBig = true; raw = ''; } });
    req.on('end', () => {
      if (tooBig) return reject(new HttpError(413, 'Dữ liệu quá lớn'));
      if (!raw) return resolve({});
      try { resolve(JSON.parse(raw)); } catch { reject(new HttpError(400, 'JSON không hợp lệ')); }
    });
  });
}

async function authUser(req) {
  const m = /^Bearer (.+)$/.exec(req.headers.authorization || '');
  if (!m) throw new HttpError(401, 'Cần đăng nhập');
  const { rows } = await pool.query(
    `select u.id, u.username, u.display_name, u.theme, u.work_start_hour, u.work_end_hour
       from auth_sessions s join users u on u.id = s.user_id where s.token = $1`, [m[1]]);
  if (!rows[0]) throw new HttpError(401, 'Phiên đăng nhập đã hết hạn');
  return rows[0];
}

async function createSession(userId) {
  const token = crypto.randomBytes(24).toString('hex');
  await pool.query('insert into auth_sessions (token, user_id) values ($1, $2)', [token, userId]);
  return token;
}

// Lấy các cột hợp lệ từ body; '' -> null (trừ content). title được cắt khoảng trắng và không được rỗng.
function pickFields(res, body, partial) {
  const out = {};
  for (const c of res.cols) {
    if (!(c in body)) continue;
    let v = body[c];
    if (c === 'title') {
      v = String(v ?? '').trim();
      if (!v) throw new HttpError(400, 'Cần có tiêu đề');
    }
    if (v === '' && c !== 'content') v = null;
    out[c] = v;
  }
  if (!partial && Object.keys(out).length === 0) throw new HttpError(400, 'Thiếu dữ liệu');
  return out;
}

async function checkRefs(res, fields, userId) {
  for (const [col, table] of Object.entries(res.refs)) {
    if (fields[col]) {
      const { rowCount } = await pool.query(`select 1 from ${table} where id = $1 and user_id = $2`, [fields[col], userId]);
      if (!rowCount) throw new HttpError(400, 'Mục liên kết không tồn tại');
    }
  }
}

async function handleApi(req, res, url) {
  const parts = url.pathname.split('/').filter(Boolean).slice(1); // bỏ 'api'
  const method = req.method;
  const [first, id] = parts;

  // ----- không cần đăng nhập -----
  if (first === 'register' && method === 'POST') {
    const b = await readBody(req);
    const username = String(b.username || '').trim().toLowerCase();
    const password = String(b.password || '');
    if (!/^[a-z0-9_]{2,30}$/.test(username)) throw new HttpError(400, 'Tên đăng nhập 2-30 ký tự: chữ thường, số, dấu _');
    if (password.length < 4) throw new HttpError(400, 'Mật khẩu tối thiểu 4 ký tự');
    const { rowCount } = await pool.query('select 1 from users where username = $1', [username]);
    if (rowCount) throw new HttpError(409, 'Tên đăng nhập đã tồn tại');
    const display = String(b.display_name || '').trim() || username;
    const { rows } = await pool.query(
      `insert into users (username, password_hash, display_name) values ($1, crypt($2, gen_salt('bf')), $3) returning id`,
      [username, password, display]);
    await recordChange('INSERT', 'users', { id: rows[0].id, username, display_name: display });
    return send(res, 201, { token: await createSession(rows[0].id) });
  }
  if (first === 'login' && method === 'POST') {
    const b = await readBody(req);
    const { rows } = await pool.query(
      `select id from users where username = $1 and password_hash = crypt($2, password_hash)`,
      [String(b.username || '').trim().toLowerCase(), String(b.password || '')]);
    if (!rows[0]) throw new HttpError(401, 'Sai tên đăng nhập hoặc mật khẩu');
    return send(res, 200, { token: await createSession(rows[0].id) });
  }

  // ----- cần đăng nhập -----
  const user = await authUser(req);

  if (first === 'logout' && method === 'POST') {
    await pool.query('delete from auth_sessions where token = $1', [req.headers.authorization.slice(7)]);
    return send(res, 200, { ok: true });
  }
  if (first === 'me' && method === 'PATCH') {
    const b = await readBody(req);
    const name = 'display_name' in b ? String(b.display_name ?? '').trim() : null;
    if (name === '') throw new HttpError(400, 'Tên hiển thị không được để trống');
    if (b.theme) await pool.query('update users set theme = $1 where id = $2', [b.theme, user.id]);
    if (name) await pool.query('update users set display_name = $1 where id = $2', [name, user.id]);
    if (b.theme || name) await recordChange('UPDATE', 'users', { id: user.id, theme: b.theme || undefined, display_name: name || undefined });
    return send(res, 200, { ok: true });
  }
  // Xóa tài khoản: phải nhập đúng mật khẩu. Mọi bảng có user_id ... on delete cascade,
  // nên một câu delete này xóa luôn goal, task, lịch, session, note và token đăng nhập của user.
  if (first === 'me' && method === 'DELETE') {
    const b = await readBody(req);
    const { rowCount } = await pool.query(
      'delete from users where id = $1 and password_hash = crypt($2, password_hash)', [user.id, String(b.password || '')]);
    if (!rowCount) throw new HttpError(400, 'Mật khẩu không đúng');
    await recordChange('DELETE', 'users', { id: user.id, username: user.username });
    return send(res, 200, { ok: true });
  }
  if (first === 'bootstrap' && method === 'GET') {
    const data = { me: (await pool.query('select id, username, display_name, theme, work_start_hour, work_end_hour from users where id = $1', [user.id])).rows[0] };
    for (const [name, r] of Object.entries(RESOURCES)) {
      data[name] = (await pool.query(`select * from ${r.table} where user_id = $1 order by ${r.order}`, [user.id])).rows;
    }
    return send(res, 200, data);
  }
  if (first === 'users' && method === 'GET') {
    const { rows } = await pool.query(`
      select u.id, u.username, u.display_name, u.created_at,
             (select count(*) from progress_tasks g where g.user_id = u.id) as goals,
             (select count(*) from tasks t where t.user_id = u.id) as tasks,
             (select count(*) from tasks t where t.user_id = u.id and t.completed) as tasks_done,
             (select count(*) from notes n where n.user_id = u.id) as notes,
             (select coalesce(sum(duration_minutes), 0) from time_sessions s where s.user_id = u.id) as minutes
        from users u order by u.created_at`);
    return send(res, 200, rows);
  }

  const resource = RESOURCES[first];
  if (!resource) throw new HttpError(404, 'Không tìm thấy');

  if (method === 'POST' && !id) {
    const fields = pickFields(resource, await readBody(req), false);
    if (!fields.title) throw new HttpError(400, 'Cần có tiêu đề');
    await checkRefs(resource, fields, user.id);
    if (resource.table === 'progress_tasks' && fields.parent_goal_id) await checkParentGoal(null, fields.parent_goal_id);
    const cols = ['user_id', ...Object.keys(fields)];
    const vals = [user.id, ...Object.values(fields)];
    const { rows } = await pool.query(
      `insert into ${resource.table} (${cols.join(', ')}) values (${cols.map((_, i) => '$' + (i + 1)).join(', ')}) returning *`, vals);
    await recordChange('INSERT', resource.table, rows[0]);
    return send(res, 201, rows[0]);
  }
  if (method === 'PATCH' && id) {
    const fields = pickFields(resource, await readBody(req), true);
    const keys = Object.keys(fields);
    if (!keys.length) throw new HttpError(400, 'Không có gì để cập nhật');
    await checkRefs(resource, fields, user.id);
    if (resource.table === 'progress_tasks' && fields.parent_goal_id) await checkParentGoal(id, fields.parent_goal_id);
    const sets = keys.map((k, i) => `${k} = $${i + 1}`).join(', ');
    const { rows } = await pool.query(
      `update ${resource.table} set ${sets} where id = $${keys.length + 1} and user_id = $${keys.length + 2} returning *`,
      [...Object.values(fields), id, user.id]);
    if (!rows[0]) throw new HttpError(404, 'Không tìm thấy');
    await recordChange('UPDATE', resource.table, rows[0]);
    return send(res, 200, rows[0]);
  }
  if (method === 'DELETE' && id) {
    const { rows } = await pool.query(`delete from ${resource.table} where id = $1 and user_id = $2 returning *`, [id, user.id]);
    if (!rows[0]) throw new HttpError(404, 'Không tìm thấy');
    await recordChange('DELETE', resource.table, rows[0]);
    return send(res, 200, { ok: true });
  }
  throw new HttpError(405, 'Không hỗ trợ');
}

// Mục tiêu con chỉ 1 cấp: cha không được là chính nó và không được là mục tiêu con khác.
async function checkParentGoal(selfId, parentId) {
  if (selfId && selfId === parentId) throw new HttpError(400, 'Mục tiêu không thể là con của chính nó');
  const { rows } = await pool.query('select parent_goal_id from progress_tasks where id = $1', [parentId]);
  if (rows[0] && rows[0].parent_goal_id) throw new HttpError(400, 'Chỉ cho phép 1 cấp mục tiêu con');
  if (selfId) {
    const kids = await pool.query('select 1 from progress_tasks where parent_goal_id = $1 limit 1', [selfId]);
    if (kids.rowCount) throw new HttpError(400, 'Mục tiêu đang có mục tiêu con nên không thể làm con của mục tiêu khác');
  }
}

const MIME = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.svg': 'image/svg+xml', '.png': 'image/png' };

function serveStatic(req, res, url) {
  const rel = url.pathname === '/' ? '/index.html' : decodeURIComponent(url.pathname);
  const file = path.normalize(path.join(PUBLIC_DIR, rel));
  if (!file.startsWith(PUBLIC_DIR + path.sep)) { res.writeHead(403); return res.end(); }
  fs.readFile(file, (err, data) => {
    if (err) { res.writeHead(404); return res.end('Not found'); }
    res.writeHead(200, { 'Content-Type': MIME[path.extname(file)] || 'application/octet-stream', 'Cache-Control': 'no-store' });
    res.end(data);
  });
}

http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://localhost');
  try {
    if (url.pathname.startsWith('/api/')) await handleApi(req, res, url);
    else serveStatic(req, res, url);
  } catch (e) {
    if (e instanceof HttpError) return send(res, e.status, { error: e.message });
    // Lỗi từ Postgres (vi phạm CHECK, kiểu dữ liệu sai...) -> 400 kèm thông báo
    if (e && e.code && /^(22|23)/.test(e.code)) return send(res, 400, { error: pgErrorMessage(e) });
    console.error(e);
    send(res, 500, { error: 'Lỗi máy chủ: ' + e.message });
  }
}).listen(PORT, () => {
  console.log(`FlowSpace chạy tại http://localhost:${PORT}  (DB: ${DATABASE_URL.replace(/:[^:@/]*@/, ':***@')})`);
  saveDataFile();
});
