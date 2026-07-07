---
name: crm
description: Daily pipeline briefing and contact management for the Shelby CRM. Use for the morning briefing, adding contacts, logging touches/replies/calls/offers/outcomes, and status updates.
---

# CRM — Shelby pipeline management

All data lives in `data/shelby.db` at the project root. Every read and write goes through the `sqlite3` CLI, and you must ALWAYS print the exact SQL you run before showing its results. Use `sqlite3 -header -column data/shelby.db "<SQL>"` for readable output.

Obey the hard boundaries in CLAUDE.md at all times. In particular: never include contacts with `dnc=1` in any briefing or action list (boundary 4), and never send anything — this skill logs and reports only.

## `/crm` (no arguments) — DAILY BRIEFING

Produce the briefing in exactly this order, one section per item:

### 1. Due TOUCH 2 today

```sql
SELECT id, business, contact_name, channel, first_touch_date, content_gap
FROM contacts
WHERE status='contacted' AND touch_count=1
  AND first_touch_date <= date('now','-3 day') AND dnc=0
ORDER BY priority, first_touch_date;
```

### 2. Due TOUCH 3 today

```sql
SELECT id, business, contact_name, channel, first_touch_date, content_gap
FROM contacts
WHERE touch_count=2
  AND first_touch_date <= date('now','-7 day')
  AND status NOT IN ('replied','call_booked','offer_sent','won','lost')
  AND dnc=0
ORDER BY priority, first_touch_date;
```

### 3. Overdue next-action items (due today or earlier)

```sql
SELECT id, business, next_action, next_action_date
FROM contacts
WHERE next_action_date IS NOT NULL AND next_action_date <= date('now') AND dnc=0
ORDER BY next_action_date;
```

### 4. New-contact quota

```sql
SELECT COUNT(*) FROM contacts WHERE created_at = date('now');
SELECT COUNT(*) FROM contacts WHERE created_at >= date('now','-6 days','weekday 1');
```

Report today's count against the 10/day quota and this week's count (Monday–today) against the weekly 50, e.g. `Today: 3/10 · Week: 21/50`.

### 5. Pipeline counts by status

```sql
SELECT status, COUNT(*) AS n FROM contacts GROUP BY status
ORDER BY CASE status
  WHEN 'new' THEN 1 WHEN 'contacted' THEN 2 WHEN 'replied' THEN 3
  WHEN 'call_booked' THEN 4 WHEN 'offer_sent' THEN 5 WHEN 'won' THEN 6
  WHEN 'lost' THEN 7 WHEN 'nurture' THEN 8 END;
```

### 6. Day-45 countdown

```sql
SELECT value AS day0,
       CAST(julianday('now') - julianday(value) AS INTEGER) AS days_since_day0,
       45 - CAST(julianday('now') - julianday(value) AS INTEGER) AS days_to_day45
FROM config WHERE key='day0';
```

Print: `Day X of the protocol — Y days to the Day-45 kill-switch.`

If every section is empty (fresh DB), say so cleanly and still print the quota line (`Today: 0/10 · Week: 0/50`) and the Day-45 countdown.

## `/crm add`

Prompt the user for: business (required), niche, area, ig_handle, tiktok_handle, channel (`walk-in` | `ig_dm` | `email`), content_gap. Then insert (status defaults to `'new'`, priority to 2):

```sql
INSERT INTO contacts (business, niche, area, ig_handle, tiktok_handle, channel, content_gap)
VALUES ('<business>','<niche>','<area>','<ig>','<tiktok>','<channel>','<content_gap>');
SELECT last_insert_rowid();
```

Report the new id back to the user.

## `/crm touch <id>`

First read the row:

```sql
SELECT id, business, status, touch_count, first_touch_date, dnc FROM contacts WHERE id=<id>;
```

- If `dnc=1` → refuse: this contact opted out (CLAUDE.md hard boundary 4). Do nothing.
- If the id doesn't exist → say so and stop.

Then branch on the current `touch_count` (cadence per CLAUDE.md: touch 2 at +3 days after touch 1, touch 3 at +7 days after touch 1, then nurture at +90 days):

**touch_count = 0 → this is TOUCH 1:**

```sql
UPDATE contacts SET touch_count=1, status='contacted',
  first_touch_date=date('now'), last_touch_date=date('now'),
  next_action='Touch 2 follow-up (if no reply)',
  next_action_date=date('now','+3 day')
WHERE id=<id>;
INSERT INTO interactions (contact_id, type, summary) VALUES (<id>,'touch1','<one-line summary from user>');
```

**touch_count = 1 → this is TOUCH 2:**

```sql
UPDATE contacts SET touch_count=2, status='contacted', last_touch_date=date('now'),
  next_action='Touch 3 final note (if no reply)',
  next_action_date=(SELECT date(first_touch_date,'+7 day') FROM contacts WHERE id=<id>)
WHERE id=<id>;
INSERT INTO interactions (contact_id, type, summary) VALUES (<id>,'touch2','<summary>');
```

**touch_count = 2 → this is TOUCH 3 (final):**

```sql
UPDATE contacts SET touch_count=3, last_touch_date=date('now'),
  status='nurture', next_action='Nurture re-check',
  next_action_date=date('now','+90 day')
WHERE id=<id>;
INSERT INTO interactions (contact_id, type, summary) VALUES (<id>,'touch3','<summary>');
```

Tell the user the contact has moved to `nurture` with a re-check in 90 days.

- If `touch_count >= 3` → the sequence is complete; the contact is in nurture. Don't add further touches unless the user explicitly says the nurture window has passed.

## `/crm reply <id>` · `/crm call <id>` · `/crm offer <id>` · `/crm won <id>` · `/crm lost <id>`

For each, check the row exists (and warn if `dnc=1`), then update status and log the interaction (ask for a one-line summary if not given):

| Command | status | interaction type |
|---|---|---|
| reply | `replied` | `reply` |
| call  | `call_booked` | `call` |
| offer | `offer_sent` | `offer` |
| won   | `won` | `won` |
| lost  | `lost` | `lost` |

```sql
UPDATE contacts SET status='<status>', last_touch_date=date('now') WHERE id=<id>;
INSERT INTO interactions (contact_id, type, summary) VALUES (<id>,'<type>','<summary>');
```

**On `won`, additionally remind the user:** "Run `/invoice new` now for the 50% deposit. Per CLAUDE.md terms, work starts only when the deposit has cleared." Also note the 2-active-client cap if the count of `won` contacts exceeds 2.

## `/crm dnc <id>`

```sql
UPDATE contacts SET dnc=1 WHERE id=<id>;
INSERT INTO interactions (contact_id, type, summary) VALUES (<id>,'note','Marked do-not-contact — opt-out honoured permanently');
```

Confirm to the user. This is irreversible without explicit user instruction — never unset `dnc` on your own initiative, and per hard boundary 4 the contact is excluded from all future briefings and drafts immediately and permanently.
