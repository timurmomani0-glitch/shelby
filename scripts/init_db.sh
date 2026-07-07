#!/usr/bin/env bash
# Shelby Protocol — database initializer.
# Creates data/shelby.db with the canonical schema and seeds config.
# Safe to re-run: if the DB is already initialized it leaves all data untouched.
set -euo pipefail

cd "$(dirname "$0")/.."
mkdir -p data
DB="data/shelby.db"

if [ -f "$DB" ] && [ -n "$(sqlite3 "$DB" ".tables" 2>/dev/null)" ]; then
  echo "$DB already initialized — existing data left untouched."
  exit 0
fi

sqlite3 "$DB" <<'SQL'
CREATE TABLE contacts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  business TEXT NOT NULL,
  contact_name TEXT,
  niche TEXT,
  area TEXT,
  ig_handle TEXT,
  tiktok_handle TEXT,
  channel TEXT,                          -- walk-in | ig_dm | email
  status TEXT DEFAULT 'new' CHECK(status IN
    ('new','contacted','replied','call_booked','offer_sent','won','lost','nurture')),
  content_gap TEXT,
  posting_cadence TEXT,
  last_checked TEXT,
  priority INTEGER DEFAULT 2,            -- 1 high, 2 normal, 3 low
  dnc INTEGER DEFAULT 0,                 -- do-not-contact
  first_touch_date TEXT,
  last_touch_date TEXT,
  touch_count INTEGER DEFAULT 0,
  next_action TEXT,
  next_action_date TEXT,
  notes TEXT,
  created_at TEXT DEFAULT (date('now'))
);
CREATE TABLE interactions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  contact_id INTEGER REFERENCES contacts(id),
  date TEXT DEFAULT (date('now')),
  type TEXT,                             -- touch1|touch2|touch3|reply|call|offer|won|lost|note
  summary TEXT
);
CREATE TABLE ledger (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  date TEXT DEFAULT (date('now')),
  invoice_no TEXT,
  client TEXT,
  description TEXT,
  amount_gbp REAL,
  kind TEXT CHECK(kind IN ('deposit','balance','other')),
  due_date TEXT,
  paid_date TEXT
);
CREATE TABLE kpi_weekly (
  week_start TEXT PRIMARY KEY,           -- Monday, YYYY-MM-DD
  contacts_made INTEGER DEFAULT 0,
  replies INTEGER DEFAULT 0,
  calls_booked INTEGER DEFAULT 0,
  offers_sent INTEGER DEFAULT 0,
  revenue_gbp REAL DEFAULT 0,
  give_first_acts INTEGER DEFAULT 0,
  venture_hours REAL DEFAULT 0
);
CREATE TABLE config (key TEXT PRIMARY KEY, value TEXT);
INSERT INTO config (key, value) VALUES ('day0', date('now'));
INSERT INTO config (key, value) VALUES ('invoice_seq', '0');
SQL

echo "Initialized $DB"
sqlite3 "$DB" ".tables"
