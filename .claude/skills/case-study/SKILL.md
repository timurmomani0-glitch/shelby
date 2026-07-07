---
name: case-study
description: Converts real client before/after metrics into a one-page case study plus a testimonial request.
---

# Case study — real clients, real numbers only

**Absolute rule: refuse hypothetical or unverifiable numbers.** Case studies use real named clients and real metrics only. If the client isn't in the CRM as `won`, or the user can't state where a number came from (their own analytics screenshot, the client's insights, the ledger), refuse to include it — a case study with invented numbers is worthless and dishonest. Never pad, extrapolate, or "estimate" a metric. Any metric the user can't verify is simply left out.

Verify the client first via `sqlite3 data/shelby.db` (print the SQL):

```sql
SELECT id, business, niche, area, status FROM contacts WHERE business LIKE '%<client>%';
SELECT invoice_no, amount_gbp, kind, paid_date FROM ledger WHERE client LIKE '%<client>%';
```

## Input

Collect from the user (ask for anything missing):

- **Client** — must match a real `won` contact
- **Period** — e.g. "March–May 2026"
- **Deliverables** — what was actually shipped (e.g. "10 Reels/month, filmed + edited + scheduled")
- **Before metrics** — verified numbers at the start (followers, avg views, weekly covers/bookings, whatever the client measured)
- **After metrics** — the same measures at the end of the period, verified

## Output 1 — `case-studies/<client>.md`

One page, exactly this structure:

```markdown
# <Client> — <one-line result headline with a real number>

**Period:** <period> · **Deliverables:** <deliverables>

## Challenge
<2–3 sentences: where the client was before — the content gap, what it was costing them. Grounded in the before metrics.>

## Approach
<2–3 sentences: what was actually done — volume, format, angle, cadence.>

## Result
<The before → after numbers, stated plainly. A small table if there are 3+ metrics:>

| Metric | Before | After |
|---|---|---|
| ... | ... | ... |

## In their words
> [Testimonial quote slot — to be filled in verbatim when the client replies.]
```

## Output 2 — testimonial request

A short, warm message (2–4 sentences) for the user to send to the client manually: reference one specific result, ask for 1–2 sentences in their own words, and ask permission to use their business name. This is a draft only — per CLAUDE.md hard boundary 1, the user sends it themselves. End it with:

```
SEND MANUALLY. Do not automate sending.
```
