---
name: kpi
description: Generates the plain HTML KPI report — weekly metrics, pipeline funnel, milestones, kill-criteria lights.
---

# KPI report — plain HTML dashboard

`/kpi` reads `data/shelby.db` via the `sqlite3` CLI (always print the SQL you run) and writes a single plain-HTML file: `kpi/report-<YYYY-WW>.html` (`YYYY-WW` from `date +%G-%V`). **Plain HTML with inline CSS only — no frameworks, no JavaScript, no external assets.**

## Data to gather

```sql
SELECT * FROM kpi_weekly ORDER BY week_start;

SELECT status, COUNT(*) AS n FROM contacts GROUP BY status;

SELECT value AS day0, CAST(julianday('now') - julianday(value) AS INTEGER) AS days_since_day0 FROM config WHERE key='day0';

SELECT COUNT(*) FROM interactions WHERE type='touch1';                       -- total contacts, all time
SELECT COUNT(*) FROM interactions WHERE type='reply';                        -- total replies, all time
SELECT COALESCE(SUM(amount_gbp),0) FROM ledger WHERE paid_date IS NOT NULL;  -- total banked, all time
SELECT MIN(paid_date) FROM ledger WHERE paid_date IS NOT NULL;               -- first £ date
SELECT COALESCE(SUM(amount_gbp),0) FROM ledger
 WHERE paid_date IS NOT NULL AND paid_date >= date('now','-30 day');         -- rough recurring £/month
SELECT week_start, venture_hours FROM kpi_weekly ORDER BY week_start DESC LIMIT 2;
```

## Report sections (in order)

1. **Weekly metrics table** — every `kpi_weekly` row: week_start, contacts_made, replies, calls_booked, offers_sent, revenue_gbp, give_first_acts, venture_hours, plus a computed **reply rate %** column (`replies ÷ contacts_made × 100`, `—` when contacts_made is 0).

2. **Pipeline funnel** — counts by status in funnel order: new → contacted → replied → call_booked → offer_sent → won, with lost and nurture listed beneath. Render as a table with a proportional inline-CSS bar per row (a `<div>` whose width % = count ÷ max count — no JS).

3. **Milestone tracker vs day0**:

| Milestone | Deadline | Status |
|---|---|---|
| First £ banked | Day 30 | HIT (date) / PENDING (days left) / MISSED |
| £500 banked | Day 60 | HIT / PENDING / MISSED |
| Recurring £/month | Day 90 | HIT (show last-30-day banked £) / PENDING / MISSED |

   Deadline dates are `day0 + N days`; a milestone is MISSED when today is past the deadline and the target isn't met.

4. **Kill-criteria lights** — one status light per criterion (colored inline-CSS chip: green `OK`, amber `WARNING`, red `PIVOT`/`KILL`), each with its exact numbers, using the same rules as `/weekly-review`:
   - Day-14: 0 replies after ≥100 contacts by Day 14 → PIVOT
   - Day-45: £0 banked by Day 45 → KILL
   - This week's reply rate <5% → WARNING (fix the hook)
   - venture_hours >15 for the 2 most recent weeks → WARNING (cut the lowest-KPI activity)

Style: one `<div style="max-width:900px;margin:2rem auto;font-family:system-ui,sans-serif;">` wrapper, bordered tables via inline `style` attributes, status chips like `<span style="background:#2e7d32;color:#fff;padding:2px 10px;border-radius:10px;">OK</span>` (amber `#f9a825`, red `#c62828`).

## After writing

Open the report for the user: `xdg-open kpi/report-<YYYY-WW>.html` on Linux, `open kpi/report-<YYYY-WW>.html` on macOS (pick by `uname`). If neither works (headless), just print the file path.
