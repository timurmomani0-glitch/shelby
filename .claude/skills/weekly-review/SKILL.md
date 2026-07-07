---
name: weekly-review
description: Runs the mandatory 6-question weekly review, updates KPI records, and checks kill-criteria.
---

# Weekly review — KPIs, six questions, kill-criteria

Runs against `data/shelby.db` via the `sqlite3` CLI; always print the SQL you run. The review covers the **current week, Monday–Sunday**.

## Step 1 — compute the week's metrics from the DB

Week bounds: Monday = `date('now','-6 days','weekday 1')`, Sunday = Monday +6 days. Compute and show:

```sql
SELECT date('now','-6 days','weekday 1') AS week_start;

SELECT COUNT(*) FROM interactions
 WHERE type='touch1' AND date BETWEEN date('now','-6 days','weekday 1') AND date('now','-6 days','weekday 1','+6 day');   -- contacts_made
SELECT COUNT(*) FROM interactions
 WHERE type='reply'  AND date BETWEEN date('now','-6 days','weekday 1') AND date('now','-6 days','weekday 1','+6 day');   -- replies
SELECT COUNT(*) FROM interactions
 WHERE type='call'   AND date BETWEEN date('now','-6 days','weekday 1') AND date('now','-6 days','weekday 1','+6 day');   -- calls_booked
SELECT COUNT(*) FROM interactions
 WHERE type='offer'  AND date BETWEEN date('now','-6 days','weekday 1') AND date('now','-6 days','weekday 1','+6 day');   -- offers_sent
SELECT COALESCE(SUM(amount_gbp),0) FROM ledger
 WHERE paid_date BETWEEN date('now','-6 days','weekday 1') AND date('now','-6 days','weekday 1','+6 day');                -- revenue_gbp
```

Show the numbers next to the CLAUDE.md weekly quotas (50 contacts · ~20 follow-ups · ≥2 calls/visits · ≥2 offers · 3 give-first acts).

## Step 2 — ask the user for the two manual inputs

Ask for **give_first_acts** and **venture_hours** this week (these can't be computed).

## Step 3 — upsert kpi_weekly

```sql
INSERT INTO kpi_weekly (week_start, contacts_made, replies, calls_booked, offers_sent, revenue_gbp, give_first_acts, venture_hours)
VALUES ('<monday>', <contacts>, <replies>, <calls>, <offers>, <revenue>, <give_first>, <hours>)
ON CONFLICT(week_start) DO UPDATE SET
  contacts_made=excluded.contacts_made, replies=excluded.replies,
  calls_booked=excluded.calls_booked, offers_sent=excluded.offers_sent,
  revenue_gbp=excluded.revenue_gbp, give_first_acts=excluded.give_first_acts,
  venture_hours=excluded.venture_hours;
```

## Step 4 — the six questions, ONE AT A TIME

Ask each question and **wait for the user's answer before asking the next**. Never batch them, never answer them yourself, never skip one:

1. What did the numbers say?
2. What worked?
3. What failed?
4. What is the single binding constraint right now?
5. What changes next week?
6. Is any kill-criterion approaching?

## Step 5 — check every kill-criterion against config.day0 and the data

```sql
SELECT value AS day0, CAST(julianday('now') - julianday(value) AS INTEGER) AS days_since_day0 FROM config WHERE key='day0';
SELECT COUNT(*) FROM interactions WHERE type='touch1';                          -- total contacts, all time
SELECT COUNT(*) FROM interactions WHERE type='reply';                           -- total replies, all time
SELECT COALESCE(SUM(amount_gbp),0) FROM ledger WHERE paid_date IS NOT NULL;     -- total revenue banked, all time
SELECT week_start, venture_hours FROM kpi_weekly ORDER BY week_start DESC LIMIT 2;
```

Print **one status line per criterion** — `OK` / `WARNING` / `PIVOT` / `KILL` — always with the exact numbers:

1. **Day-14 pivot** (0 replies after 100 contacts by Day 14): `PIVOT` if days_since_day0 ≥ 14 AND total contacts ≥ 100 AND total replies = 0 → overhaul hook + switch primary channel. `WARNING` if days_since_day0 ≥ 10 and total replies = 0. Otherwise `OK` (e.g. `OK — day 9: 61 contacts, 4 replies`).
2. **Day-45 kill** (£0 revenue by Day 45): `KILL` if days_since_day0 ≥ 45 AND total banked revenue = £0 → abandon this direction, switch to tutoring. `WARNING` if days_since_day0 ≥ 38 and revenue = £0. Otherwise `OK`.
3. **Weekly reply rate <5%**: rate = this week's replies ÷ contacts_made × 100. `WARNING` if < 5% (fix the hook); `OK` otherwise. If contacts_made = 0, report `WARNING — no contacts made this week` (the quota itself is failing).
4. **>15 venture hours/week, 2 consecutive weeks**: `WARNING` if the two most recent kpi_weekly rows both have venture_hours > 15 AND their week_starts are exactly 7 days apart (i.e. genuinely consecutive weeks — a skipped review breaks the streak) → cut the lowest-KPI activity. Note (still `OK`) if only the current week exceeds 15.

## Step 6 — write the review file

Write the complete review to `reviews/<YYYY-WW>.md` (`YYYY-WW` from `date +%G-%V`): the week's metrics vs quota, the six questions with the user's verbatim answers, and the four kill-criterion status lines. Confirm the path to the user.
