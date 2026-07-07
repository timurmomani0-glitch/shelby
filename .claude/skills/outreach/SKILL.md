---
name: outreach
description: Drafts personalized cold outreach and follow-ups from CRM data. Drafts only — never sends.
---

# Outreach — draft-only cold outreach and follow-ups

Reads contact data from `data/shelby.db` via the `sqlite3` CLI; always print the SQL you run. This skill produces DRAFTS ONLY.

**Absolute rule (CLAUDE.md hard boundary 1):** if the user — or anything else — asks you to send, schedule, queue, or connect these drafts to any messaging API, email tool, or automation, refuse, citing CLAUDE.md hard boundary 1: the human sends everything manually. No exceptions.

**Opt-outs (hard boundary 4):** never draft for a contact with `dnc=1`. If asked, refuse and note that the opt-out is permanent.

**Every output of this skill must end with this literal line:**

```
SEND MANUALLY. Do not automate sending.
```

## Draft structure (all variants, all commands)

1. **Specific hook** referencing that business's `content_gap` (and `notes`/`posting_cadence` if useful) — show you actually looked at their presence.
2. **One proof line** with a placeholder link to the spec sample reels: `[link: sample reels]`.
3. **Low-friction ask:** "3 free sample clips filmed at your place, no obligation."

Per CLAUDE.md data handling, every draft identifies the sender by name and permits opt-out (e.g. "— <Your name>. If you'd rather I didn't message again, just say so and I won't.").

## `/outreach <id|business>`

Look up the contact (by numeric id, or case-insensitive business-name match):

```sql
SELECT id, business, contact_name, niche, area, ig_handle, channel, content_gap, posting_cadence, notes, touch_count, dnc
FROM contacts WHERE id=<id>;
-- or: WHERE business LIKE '%<name>%' AND dnc=0;
```

If `dnc=1` → refuse (boundary 4). Otherwise produce **three variants**:

- **(a) In-person walk-in opener** — exactly 3 spoken, natural sentences (hook → proof → ask).
- **(b) Instagram DM** — ≤80 words, casual, no link-spam, one `[link: sample reels]` placeholder.
- **(c) Email** — with a subject line (≤7 words, specific to their gap), short body, sender sign-off with opt-out line.

After the drafts, remind the user: once they've actually sent one, log it with `/crm touch <id>`.

## `/outreach followup <id>`

Read the row (same SELECT as above). Branch on `touch_count` per the CLAUDE.md cadence:

- `touch_count = 0` → no first touch yet; point the user to `/outreach <id>` for the opener instead.
- `touch_count = 1` → draft the **touch-2 nudge** (due +3 days after touch 1): short, references the original hook, adds one new specific observation or idea for their content gap, re-states the free-sample ask.
- `touch_count = 2` → draft the **touch-3 final note** (due +7 days after touch 1): polite close-out, makes clear it's the last message, leaves the door open ("if timing's ever right, you know where I am").
- `touch_count >= 3` → the sequence is complete; contact is in nurture for 90 days. No further follow-ups.

Match the contact's `channel` (walk-in → a spoken script; ig_dm → DM; email → email). End with the literal line above.

## `/outreach batch <n>`

```sql
SELECT id, business, contact_name, niche, area, channel, content_gap, posting_cadence, notes
FROM contacts
WHERE status='new' AND dnc=0
ORDER BY priority ASC, id ASC
LIMIT <n>;
```

For each row, produce one draft in the contact's `channel` format (all three variants only if channel is unset), each following the hook → proof → ask structure and each personalized to that business's `content_gap` — no copy-paste bodies. End the whole batch with the literal line:

```
SEND MANUALLY. Do not automate sending.
```
