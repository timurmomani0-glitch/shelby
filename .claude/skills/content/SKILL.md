---
name: content
description: Generates weekly short-form content packs per client — hooks, scripts, captions, hashtags, shot list, calendar.
---

# Content — weekly short-form content packs

Generates one content pack per client per week. Client context comes from the `contacts` table in `data/shelby.db` (read via `sqlite3`, print the SQL) plus what the user tells you. **Trends are supplied by the user, never fetched** — do not browse, search, or access any platform for trend data (CLAUDE.md hard boundary 2). If the user wants current trends reflected, ask them to paste what they're seeing.

## `/content <client>`

1. Look up the client:

```sql
SELECT id, business, niche, area, content_gap, posting_cadence, notes
FROM contacts WHERE business LIKE '%<client>%';
```

2. If the niche or content angle is unknown (not in the DB and not stated by the user), ask **once** — a single question covering both niche and desired angle — then proceed with whatever you have. Do not ask again.

3. Write the pack to `content/<client>/week-<YYYY-WW>.md` (create the directory; `YYYY-WW` is the ISO year-week from `date +%G-%V`, e.g. `2026-28`). The file contains, in this order:

### 1. Hooks — 10 hook lines
Each ≤8 words, specific to the client's niche and gap. Numbered list.

### 2. Scripts — 3 scripts, 15–30 seconds each
Each structured as:
- **Hook** (first 2 seconds, spoken or on-screen text)
- **Body** (the substance — demo, transformation, behind-the-scenes, tip)
- **CTA** (one clear ask: visit, comment, book, follow)

### 3. Captions + hashtags — one set per script
A caption (1–2 lines, written to be pasted as-is) and a hashtag set mixing **niche tags** (e.g. #barberlife, #specialtycoffee — match the client) and **local London tags** (e.g. #londonfood, #shoreditch, #<their area>). 8–12 tags per set.

### 4. Shot list
A practical filming checklist for one visit: each shot with location/angle/action, ordered so the whole list is shootable in one session.

### 5. 7-day posting calendar
Day-by-day (Mon–Sun) with a posting time per slot (use sensible peak times for the client's audience, e.g. 07:30 café, 18:00 gym), stating which script/hook goes out when. Match the client's contracted volume (8–12 videos/month ≈ 2–3 posts/week; fill remaining days with story/engagement prompts, clearly marked).

After writing, confirm the file path and remind the user of the CLAUDE.md delivery terms if this is a new client (calendar within 5 working days of deposit, first posts live within 10).
