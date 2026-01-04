
require("dotenv").config();

const express = require("express");
const cors = require("cors");
const bcrypt = require("bcryptjs");
const crypto = require("crypto");

const pool = require("./db");
const { signToken } = require("./auth");
const { requireAuth, requireRole } = require("./middleware");

const app = express();
app.use(cors());
app.use(express.json());

app.get("/", (req, res) => res.json({ ok: true, service: "attendance-backend" }));

function makeJoinCode(len = 8) {
  const chars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  let out = "";
  for (let i = 0; i < len; i++) out += chars[Math.floor(Math.random() * chars.length)];
  return out;
}


app.post("/auth/register", async (req, res) => {
  const { full_name, email, password, role } = req.body;
  if (!full_name || !email || !password || !role) {
    return res.status(400).json({ error: "Missing fields" });
  }
  if (!["teacher", "student"].includes(role)) {
    return res.status(400).json({ error: "Invalid role" });
  }

  const password_hash = await bcrypt.hash(password, 10);

  try {
    const [result] = await pool.execute(
      "INSERT INTO users (full_name, email, password_hash, role) VALUES (?, ?, ?, ?)",
      [full_name, String(email).toLowerCase(), password_hash, role]
    );

    const user = {
      id: result.insertId,
      full_name,
      email: String(email).toLowerCase(),
      role,
    };

    return res.json({ token: signToken(user), user });
} catch (e) {
  console.error("REGISTER ERROR:", e);

  if (String(e.message || "").includes("uq_users_email")) {
    return res.status(409).json({ error: "Email already exists" });
  }
  return res.status(500).json({ error: "Server error" });
}

});

app.post("/auth/login", async (req, res) => {
  const { email, password } = req.body;
  if (!email || !password) return res.status(400).json({ error: "Missing fields" });

  const [rows] = await pool.execute("SELECT * FROM users WHERE email = ?", [String(email).toLowerCase()]);
  if (rows.length === 0) return res.status(401).json({ error: "Invalid credentials" });

  const u = rows[0];
  const ok = await bcrypt.compare(password, u.password_hash);
  if (!ok) return res.status(401).json({ error: "Invalid credentials" });

  const user = { id: u.id, full_name: u.full_name, email: u.email, role: u.role };
  return res.json({ token: signToken(user), user });
});

app.post("/classes", requireAuth, requireRole("teacher"), async (req, res) => {
  const { name, section } = req.body;
  if (!name) return res.status(400).json({ error: "Missing class name" });

  let join_code = makeJoinCode();
  for (let i = 0; i < 5; i++) {
    try {
      const [result] = await pool.execute(
        "INSERT INTO classes (teacher_id, name, section, join_code) VALUES (?, ?, ?, ?)",
        [req.user.id, name, section || null, join_code]
      );

      return res.json({
        id: result.insertId,
        teacher_id: req.user.id,
        name,
        section: section || null,
        join_code,
      });
    } catch (e) {
      if (String(e.message || "").includes("uq_classes_join_code")) join_code = makeJoinCode();
      else return res.status(500).json({ error: "Server error" });
    }
  }
  return res.status(500).json({ error: "Could not generate join code" });
});

app.get("/classes", requireAuth, async (req, res) => {
  if (req.user.role === "teacher") {
    const [rows] = await pool.execute(
      "SELECT * FROM classes WHERE teacher_id = ? ORDER BY created_at DESC",
      [req.user.id]
    );
    return res.json(rows);
  }

  const [rows] = await pool.execute(
    `SELECT c.* FROM classes c
     JOIN enrollments e ON e.class_id = c.id
     WHERE e.student_id = ?
     ORDER BY c.created_at DESC`,
    [req.user.id]
  );
  return res.json(rows);
});
app.post("/classes/join", requireAuth, requireRole("student"), async (req, res) => {
  const { join_code } = req.body;
  if (!join_code) return res.status(400).json({ error: "Missing join_code" });

  const [classes] = await pool.execute("SELECT * FROM classes WHERE join_code = ?", [join_code]);
  if (classes.length === 0) return res.status(404).json({ error: "Class not found" });

  const c = classes[0];
  try {
    await pool.execute("INSERT INTO enrollments (class_id, student_id) VALUES (?, ?)", [c.id, req.user.id]);
  } catch (e) {
    if (!String(e.message || "").includes("uq_enrollments")) {
      return res.status(500).json({ error: "Server error" });
    }
  }
  return res.json({ ok: true, class: c });
});

app.get("/classes/:id/students", requireAuth, async (req, res) => {
  const classId = Number(req.params.id);

  const [rows] = await pool.execute(
    `SELECT u.id, u.full_name, u.email
     FROM enrollments e
     JOIN users u ON u.id = e.student_id
     WHERE e.class_id = ?
     ORDER BY u.full_name ASC`,
    [classId]
  );

  return res.json(rows);
});

app.post("/classes/:id/students", requireAuth, requireRole("teacher"), async (req, res) => {
  const classId = Number(req.params.id);
  const { full_name, email } = req.body;

  if (!full_name || String(full_name).trim().length < 2) {
    return res.status(400).json({ error: "Student name is required" });
  }

  const [crows] = await pool.execute("SELECT id FROM classes WHERE id=? AND teacher_id=?", [classId, req.user.id]);
  if (crows.length === 0) return res.status(404).json({ error: "Class not found" });

  const randomPass = crypto.randomBytes(16).toString("hex");
  const password_hash = await bcrypt.hash(randomPass, 10);

  const finalEmail =
    email && String(email).trim().length > 0
      ? String(email).trim().toLowerCase()
      : `student_${crypto.randomBytes(8).toString("hex")}@local.invalid`;

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();

    let studentId;

    try {
      const [u] = await conn.execute(
        "INSERT INTO users (full_name, email, password_hash, role) VALUES (?, ?, ?, 'student')",
        [String(full_name).trim(), finalEmail, password_hash]
      );
      studentId = u.insertId;
    } catch (e) {
      if (String(e.message || "").includes("uq_users_email")) {
        const [existing] = await conn.execute("SELECT id, role FROM users WHERE email=?", [finalEmail]);
        if (existing.length === 0) throw e;

        if (existing[0].role !== "student") {
          await conn.rollback();
          return res.status(409).json({ error: "Email already used by a teacher account" });
        }
        studentId = existing[0].id;

        await conn.execute("UPDATE users SET full_name=? WHERE id=?", [String(full_name).trim(), studentId]);
      } else {
        throw e;
      }
    }

    await conn.execute(
      "INSERT INTO enrollments (class_id, student_id) VALUES (?, ?) ON DUPLICATE KEY UPDATE class_id=class_id",
      [classId, studentId]
    );

    await conn.commit();
    return res.json({ ok: true, student_id: studentId, full_name: String(full_name).trim(), email: finalEmail });
  } catch (e) {
    await conn.rollback();
    return res.status(500).json({ error: "Server error" });
  } finally {
    conn.release();
  }
});

app.post("/classes/:id/sessions", requireAuth, requireRole("teacher"), async (req, res) => {
  const classId = Number(req.params.id);
  const { session_date } = req.body;
  if (!session_date) return res.status(400).json({ error: "Missing session_date" });

  const [crows] = await pool.execute("SELECT * FROM classes WHERE id=? AND teacher_id=?", [classId, req.user.id]);
  if (crows.length === 0) return res.status(404).json({ error: "Class not found" });

  try {
    const [result] = await pool.execute("INSERT INTO sessions (class_id, session_date) VALUES (?, ?)", [
      classId,
      session_date,
    ]);
    return res.json({ id: result.insertId, class_id: classId, session_date });
  } catch (e) {
    if (String(e.message || "").includes("uq_sessions")) {
      return res.status(409).json({ error: "Session already exists for that date" });
    }
    return res.status(500).json({ error: "Server error" });
  }
});

app.get("/classes/:id/sessions", requireAuth, async (req, res) => {
  const classId = Number(req.params.id);
  const [rows] = await pool.execute("SELECT * FROM sessions WHERE class_id=? ORDER BY session_date DESC", [classId]);
  return res.json(rows);
});

app.post("/sessions/:id/attendance", requireAuth, requireRole("teacher"), async (req, res) => {
  const sessionId = Number(req.params.id);
  const { records } = req.body;
  if (!Array.isArray(records)) return res.status(400).json({ error: "records must be an array" });

  const [srows] = await pool.execute(
    `SELECT s.id, s.class_id FROM sessions s
     JOIN classes c ON c.id = s.class_id
     WHERE s.id=? AND c.teacher_id=?`,
    [sessionId, req.user.id]
  );
  if (srows.length === 0) return res.status(404).json({ error: "Session not found" });

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();

    for (const r of records) {
      const student_id = Number(r.student_id);
      const status = r.status || "present";
      const note = r.note || null;
      if (!student_id) continue;

      await conn.execute(
        `INSERT INTO attendance (session_id, student_id, status, note)
         VALUES (?, ?, ?, ?)
         ON DUPLICATE KEY UPDATE status=VALUES(status), note=VALUES(note)`,
        [sessionId, student_id, status, note]
      );
    }

    await conn.commit();
    return res.json({ ok: true });
  } catch (e) {
    await conn.rollback();
    return res.status(500).json({ error: "Server error" });
  } finally {
    conn.release();
  }
});

app.get("/sessions/:id/attendance", requireAuth, async (req, res) => {
  const sessionId = Number(req.params.id);
  const [rows] = await pool.execute(
    `SELECT a.student_id, u.full_name, a.status, a.note
     FROM attendance a
     JOIN users u ON u.id = a.student_id
     WHERE a.session_id = ?
     ORDER BY u.full_name ASC`,
    [sessionId]
  );
  return res.json(rows);
});

app.listen(process.env.PORT || 8080, () => {
  console.log(`API listening on ${process.env.PORT || 8080}`);
});
