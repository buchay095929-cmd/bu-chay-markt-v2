# BU CHAY MARKT V2 — Build plan

## Phase 1 — foundation (this package)
- Establish organizations, branches, users, roles and branch access.
- Separate product catalogue from branch inventory.
- Add branch-specific retail/wholesale prices and multiple currencies.
- Record stock movements, purchases, transfers, sales, payments, refunds and loyalty ledger entries.
- Keep audit events and idempotency keys for safe synchronization.

## Phase 2 — backend API
1. Authentication, password reset, role permissions and branch scoping.
2. Product/category/barcode APIs and branch-specific price APIs.
3. Inventory count, adjustment, purchase receiving and transfer workflow.
4. Retail/wholesale checkout with server-side price calculation and atomic stock deduction.
5. Multiple tenders, currency conversion snapshots, refunds and cash-shift closing.
6. Members, points accrual/reversal, top-up and member history.
7. HQ dashboards, reports, audit log, backup/restore procedures.

## Phase 3 — interface
- Keep BU CHAY MARKT name and green theme from V1.
- Myanmar Unicode / Chinese / English language switch.
- Responsive HQ desktop interface and Android POS interface.
- Barcode scanner input, receipt printing and clear online/offline status.
- Show actual tier price and final line total in cart and receipt.

## Phase 4 — safety and release
- Alembic migrations, automated tests, API permission tests and concurrent-sale tests.
- HTTPS, secret rotation, encrypted off-site backups and restore drills.
- Test printer, barcode scanner, unstable network and device loss.
- Pilot at one branch before enabling more branches.

## Rules that must not be bypassed
- A cashier can only transact for an authorized branch and terminal.
- The server calculates prices; never trust a price sent by the browser.
- A sale, payment, stock movement and points entry must commit atomically.
- Offline sales are pending until server reconciliation; they must not be treated as settled stock movements.
- Refunds must reference original sold quantities and cannot exceed the refundable balance.
- Every transaction stores currency and exchange-rate snapshots.
- Never delete financial or stock ledger history; use reversal entries.
