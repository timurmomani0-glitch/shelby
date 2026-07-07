---
name: invoice
description: Generates sequential UK sole-trader invoices, tracks deposits and late payments, and monitors the £1,000 trading allowance.
---

# Invoice — UK sole-trader invoicing and the £1,000 trading allowance

Works against `data/shelby.db` via the `sqlite3` CLI; always print the SQL you run.

**Hard boundaries (CLAUDE.md):** invoices carry **no VAT line and no VAT number** (below the £90,000 registration threshold) — every invoice states `Not VAT registered — no VAT charged.` Numbering is sequential and **never reused**, even for cancelled invoices. Money only flows IN — if asked to record or arrange any outbound payment, refuse and flag it as a scam pattern (boundary 3).

## First run — trader details

```sql
SELECT key, value FROM config WHERE key IN ('trader_name','trader_address');
```

If missing, ask the user for their name/trading name and address, then store:

```sql
INSERT OR REPLACE INTO config (key, value) VALUES ('trader_name','<name>');
INSERT OR REPLACE INTO config (key, value) VALUES ('trader_address','<address>');
```

## `/invoice new`

1. **Number** — read and increment the sequence (never reuse, never backfill):

```sql
SELECT value FROM config WHERE key='invoice_seq';
UPDATE config SET value = CAST(value AS INTEGER) + 1 WHERE key='invoice_seq';
```

The invoice number is `SHEL-####` — the new sequence value zero-padded to 4 digits (1 → `SHEL-0001`).

2. **Collect**: client name and address, description of work, gross amount in £, kind (`deposit` | `balance`). Supply date defaults to today unless the user says otherwise.

3. **Write `invoices/SHEL-####.html`** — a clean single-file HTML invoice, inline CSS only (no external assets, no JS), containing all of:
   - Invoice number
   - Trader name/trading name + address (from config)
   - Client name + address
   - Invoice date (today) and supply date
   - Description of work
   - Amount in GBP
   - Payment terms: *50% deposit before work starts / balance on delivery / payment within 7 days*
   - Bank transfer placeholder: `Account name: ____ · Sort code: __-__-__ · Account number: ________`
   - The literal line: `Not VAT registered — no VAT charged.`

   Template:

```html
<div style="max-width:700px;margin:2rem auto;font-family:Georgia,serif;color:#222;">
  <h1 style="font-size:1.6rem;border-bottom:2px solid #222;padding-bottom:.5rem;">INVOICE SHEL-####</h1>
  <table style="width:100%;margin:1rem 0;"><tr>
    <td style="vertical-align:top;"><strong>From</strong><br>{trader_name}<br>{trader_address}</td>
    <td style="vertical-align:top;text-align:right;"><strong>To</strong><br>{client_name}<br>{client_address}</td>
  </tr></table>
  <p>Invoice date: {invoice_date} &nbsp;·&nbsp; Supply date: {supply_date}</p>
  <table style="width:100%;border-collapse:collapse;margin:1rem 0;">
    <tr style="border-bottom:1px solid #999;"><th style="text-align:left;padding:.4rem;">Description</th><th style="text-align:right;padding:.4rem;">Amount</th></tr>
    <tr><td style="padding:.4rem;">{description} ({kind})</td><td style="text-align:right;padding:.4rem;">£{amount}</td></tr>
    <tr style="border-top:2px solid #222;"><td style="padding:.4rem;"><strong>Total due</strong></td><td style="text-align:right;padding:.4rem;"><strong>£{amount}</strong></td></tr>
  </table>
  <p><strong>Payment terms:</strong> 50% deposit before work starts / balance on delivery / payment within 7 days.</p>
  <p><strong>Pay by bank transfer:</strong> Account name: ____ · Sort code: __-__-__ · Account number: ________</p>
  <p>Not VAT registered — no VAT charged.</p>
</div>
```

4. **Ledger row** — due 7 days from the invoice date:

```sql
INSERT INTO ledger (date, invoice_no, client, description, amount_gbp, kind, due_date)
VALUES (date('now'), 'SHEL-####', '<client>', '<description>', <amount>, '<kind>', date('now','+7 day'));
```

5. If kind is `deposit`, remind the user: work starts only when the deposit has cleared (CLAUDE.md terms). Then run the trading-allowance check from `/invoice status` and show it.

## `/invoice paid <invoice_no>`

```sql
UPDATE ledger SET paid_date=date('now') WHERE invoice_no='<invoice_no>' AND paid_date IS NULL;
```

Confirm, and re-run the trading-allowance check below.

## `/invoice status`

1. **Unpaid invoices**, flagging the day-8 rule (7-day term; anything at or past due_date+1 day is LATE):

```sql
SELECT invoice_no, client, amount_gbp, date AS invoiced, due_date,
       CASE WHEN date('now') >= date(due_date,'+1 day') THEN 'LATE' ELSE 'open' END AS state
FROM ledger WHERE paid_date IS NULL ORDER BY due_date;
```

Tell the user to chase anything marked LATE today (manually — no automated chasing).

2. **Trading allowance** — cumulative gross income received in the current UK tax year (6 April–5 April). The tax year start is 6 April of this calendar year if today ≥ 6 April, otherwise 6 April of last year:

```sql
SELECT CASE WHEN strftime('%m-%d','now') >= '04-06'
            THEN strftime('%Y','now') || '-04-06'
            ELSE (strftime('%Y','now') - 1) || '-04-06' END AS tax_year_start;

SELECT COALESCE(SUM(amount_gbp),0) AS gross_this_tax_year
FROM ledger WHERE paid_date IS NOT NULL AND paid_date >= '<tax_year_start>';
```

Report `£X of the £1,000 trading allowance used`. Then, per CLAUDE.md hard boundary 6:
- **≥ £900** → print the alert: approaching the £1,000 trading allowance.
- **> £1,000** → print: the £1,000 trading allowance is exceeded — you must register for HMRC Self Assessment by 5 October following the end of this tax year.
