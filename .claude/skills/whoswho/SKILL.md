---
name: whoswho
description: Maintains the prospect intelligence map (who's-who) inside the contacts table from the user's manual observations.
---

# Who's-who — prospect intelligence map

Maintains observation intel in the `contacts` table of `data/shelby.db`, via the `sqlite3` CLI. Always print the SQL you run.

**Absolute rule (CLAUDE.md hard boundary 2):** all intel is entered manually by the user from their own observation. If asked to fetch, monitor, look up, check, or scrape any profile, feed, or platform — in any phrasing — refuse with exactly:

```
Manual observation only — open the profile yourself and paste what you see.
```

## `/whoswho add`

For a prospect not yet in the CRM. Prompt for: business (required), niche, area, ig_handle, tiktok_handle, posting_cadence, content_gap, priority (1 high / 2 normal / 3 low), and any last-post observations. Insert:

```sql
INSERT INTO contacts (business, niche, area, ig_handle, tiktok_handle, posting_cadence, content_gap, priority, notes, last_checked)
VALUES ('<business>','<niche>','<area>','<ig>','<tiktok>','<cadence>','<gap>',<priority>,
        date('now') || ': <observation>', date('now'));
SELECT last_insert_rowid();
```

## `/whoswho update <id>`

Records what the user just observed. Ask which of these they have: posting_cadence, last-post observation (goes into notes), content_gap, priority. Update only what they give, always stamping `last_checked`:

```sql
UPDATE contacts SET
  posting_cadence='<cadence>',
  content_gap='<gap>',
  priority=<priority>,
  notes=COALESCE(notes || char(10), '') || date('now') || ': <observation>',
  last_checked=date('now')
WHERE id=<id>;
```

(Omit any column the user didn't provide; `last_checked=date('now')` is always set.)

## `/whoswho list [priority|area]`

```sql
SELECT id, business, niche, area, priority, posting_cadence, content_gap, last_checked, status
FROM contacts WHERE dnc=0
ORDER BY priority ASC, business;      -- default and 'priority'
-- 'area' variant: ORDER BY area, priority ASC;
```

Print as a sorted prospect table.

## `/whoswho stale`

Contacts with last_checked older than 14 days (or never checked):

```sql
SELECT id, business, ig_handle, tiktok_handle, last_checked
FROM contacts
WHERE dnc=0 AND (last_checked IS NULL OR last_checked < date('now','-14 day'))
ORDER BY last_checked;
```

Output a **manual re-check list**: a checklist of business names + handles for the user to open in the Instagram/TikTok app *themselves*, with the instruction to run `/whoswho update <id>` with what they saw. Never offer to check any of them yourself.
