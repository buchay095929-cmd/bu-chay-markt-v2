# BU CHAY MARKT V2 — Foundation

A separate V2 foundation for the BU CHAY MARKT retail + wholesale system. V1 is not modified.

## Product decisions
- Brand: BU CHAY MARKT; retain the existing green visual identity when the frontend is integrated.
- Languages planned: Myanmar Unicode, Chinese, English.
- Usage: multi-branch, with branch-level stock separated.
- Currency: multi-currency, with transaction-time exchange-rate snapshots.
- Access: owner, HQ manager, branch manager, cashier, stock clerk and other configurable roles.
- Clients: Android phone/tablet POS and desktop HQ management.

## What is in this first V2 package
- `migrations/001_initial_schema.sql`: PostgreSQL schema foundation.
- `docs/BUILD_PLAN.md`: implementation order and safety notes.

## Database design
The schema separates global product definitions from branch inventory, branch-specific prices, currencies, and user-to-branch access. Sales retain currency and exchange-rate snapshots so historical receipts do not change when rates are updated. Inventory changes are recorded in an append-only movement ledger. Refunds reference original sale lines. Purchase orders and inter-branch transfers have separate documents and line tables.

## Important
This is a schema foundation, not a complete application or production deployment. It has not yet been applied to a live database or tested under concurrent cashier load. Do not connect it to live store transactions yet. The existing V1 project remains unchanged and should be backed up before any later data migration.

## Apply to a new PostgreSQL database
Create a new empty database for V2, then run:

```bash
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f migrations/001_initial_schema.sql
```

Never run this migration against the V1 production database. A reviewed upgrade/data-migration plan is required before importing V1 data.
