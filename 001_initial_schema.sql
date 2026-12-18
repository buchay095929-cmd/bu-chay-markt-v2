-- BU CHAY MARKT V2 initial PostgreSQL schema
-- Apply only to a NEW V2 database. Do not apply to the V1 database.
BEGIN;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE organizations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code VARCHAR(40) NOT NULL UNIQUE,
  name VARCHAR(180) NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE branches (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES organizations(id),
  code VARCHAR(40) NOT NULL,
  name_my VARCHAR(180) NOT NULL DEFAULT '',
  name_zh VARCHAR(180) NOT NULL DEFAULT '',
  name_en VARCHAR(180) NOT NULL DEFAULT '',
  address TEXT NOT NULL DEFAULT '',
  timezone VARCHAR(80) NOT NULL DEFAULT 'Asia/Yangon',
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (organization_id, code)
);
CREATE TABLE currencies (
  code CHAR(3) PRIMARY KEY,
  name VARCHAR(80) NOT NULL,
  symbol VARCHAR(8) NOT NULL DEFAULT '',
  minor_units SMALLINT NOT NULL DEFAULT 2 CHECK (minor_units BETWEEN 0 AND 4),
  active BOOLEAN NOT NULL DEFAULT TRUE
);
CREATE TABLE exchange_rates (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES organizations(id),
  base_currency CHAR(3) NOT NULL REFERENCES currencies(code),
  quote_currency CHAR(3) NOT NULL REFERENCES currencies(code),
  rate NUMERIC(20,8) NOT NULL CHECK (rate > 0),
  effective_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_by UUID,
  CHECK (base_currency <> quote_currency)
);
CREATE INDEX ix_exchange_rates_lookup ON exchange_rates(organization_id, base_currency, quote_currency, effective_at DESC);

CREATE TABLE roles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES organizations(id),
  code VARCHAR(50) NOT NULL,
  name VARCHAR(100) NOT NULL,
  permissions JSONB NOT NULL DEFAULT '{}'::jsonb,
  UNIQUE (organization_id, code)
);
CREATE TABLE users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES organizations(id),
  username VARCHAR(80) NOT NULL,
  full_name VARCHAR(160) NOT NULL,
  password_hash TEXT NOT NULL,
  phone VARCHAR(50),
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (organization_id, username)
);
CREATE TABLE user_branch_access (
  user_id UUID NOT NULL REFERENCES users(id),
  branch_id UUID NOT NULL REFERENCES branches(id),
  role_id UUID NOT NULL REFERENCES roles(id),
  PRIMARY KEY (user_id, branch_id, role_id)
);
CREATE TABLE terminals (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  branch_id UUID NOT NULL REFERENCES branches(id),
  terminal_code VARCHAR(40) NOT NULL,
  display_name VARCHAR(100) NOT NULL,
  credential_hash TEXT,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  last_seen_at TIMESTAMPTZ,
  UNIQUE (branch_id, terminal_code)
);

CREATE TABLE categories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES organizations(id),
  parent_id UUID REFERENCES categories(id),
  name_my VARCHAR(180) NOT NULL DEFAULT '',
  name_zh VARCHAR(180) NOT NULL DEFAULT '',
  name_en VARCHAR(180) NOT NULL DEFAULT '',
  active BOOLEAN NOT NULL DEFAULT TRUE
);
CREATE TABLE products (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES organizations(id),
  category_id UUID REFERENCES categories(id),
  sku VARCHAR(80) NOT NULL,
  barcode VARCHAR(120),
  name_my VARCHAR(220) NOT NULL DEFAULT '',
  name_zh VARCHAR(220) NOT NULL DEFAULT '',
  name_en VARCHAR(220) NOT NULL DEFAULT '',
  unit VARCHAR(40) NOT NULL DEFAULT 'pcs',
  track_stock BOOLEAN NOT NULL DEFAULT TRUE,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (organization_id, sku),
  UNIQUE (organization_id, barcode)
);
CREATE TABLE product_prices (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES products(id),
  branch_id UUID NOT NULL REFERENCES branches(id),
  price_type VARCHAR(20) NOT NULL CHECK (price_type IN ('retail','wholesale')),
  min_quantity NUMERIC(18,3) NOT NULL DEFAULT 1 CHECK (min_quantity > 0),
  currency_code CHAR(3) NOT NULL REFERENCES currencies(code),
  unit_price NUMERIC(18,4) NOT NULL CHECK (unit_price >= 0),
  valid_from TIMESTAMPTZ NOT NULL DEFAULT now(),
  valid_to TIMESTAMPTZ,
  CHECK (valid_to IS NULL OR valid_to > valid_from)
);
CREATE INDEX ix_product_prices_current ON product_prices(product_id, branch_id, price_type, currency_code, min_quantity, valid_from DESC);

CREATE TABLE suppliers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES organizations(id),
  name VARCHAR(180) NOT NULL,
  phone VARCHAR(50),
  address TEXT NOT NULL DEFAULT '',
  active BOOLEAN NOT NULL DEFAULT TRUE
);
CREATE TABLE inventory_balances (
  branch_id UUID NOT NULL REFERENCES branches(id),
  product_id UUID NOT NULL REFERENCES products(id),
  quantity NUMERIC(18,3) NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (branch_id, product_id)
);
CREATE TABLE stock_movements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  branch_id UUID NOT NULL REFERENCES branches(id),
  product_id UUID NOT NULL REFERENCES products(id),
  movement_type VARCHAR(30) NOT NULL CHECK (movement_type IN ('opening','purchase_receive','sale','sale_return','refund_return','adjustment','transfer_out','transfer_in','waste','reversal')),
  quantity_change NUMERIC(18,3) NOT NULL CHECK (quantity_change <> 0),
  reference_type VARCHAR(40),
  reference_id UUID,
  note TEXT NOT NULL DEFAULT '',
  created_by UUID REFERENCES users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX ix_stock_moves_branch_product_date ON stock_movements(branch_id, product_id, created_at DESC);

CREATE TABLE purchase_orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  branch_id UUID NOT NULL REFERENCES branches(id),
  supplier_id UUID REFERENCES suppliers(id),
  order_no VARCHAR(80) NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','ordered','partial','received','cancelled')),
  currency_code CHAR(3) NOT NULL REFERENCES currencies(code),
  exchange_rate_snapshot NUMERIC(20,8) NOT NULL DEFAULT 1 CHECK (exchange_rate_snapshot > 0),
  subtotal NUMERIC(18,4) NOT NULL DEFAULT 0,
  created_by UUID REFERENCES users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (branch_id, order_no)
);
CREATE TABLE purchase_order_lines (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  purchase_order_id UUID NOT NULL REFERENCES purchase_orders(id),
  product_id UUID NOT NULL REFERENCES products(id),
  ordered_qty NUMERIC(18,3) NOT NULL CHECK (ordered_qty > 0),
  received_qty NUMERIC(18,3) NOT NULL DEFAULT 0 CHECK (received_qty >= 0 AND received_qty <= ordered_qty),
  unit_cost NUMERIC(18,4) NOT NULL CHECK (unit_cost >= 0)
);
CREATE TABLE stock_transfers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  from_branch_id UUID NOT NULL REFERENCES branches(id),
  to_branch_id UUID NOT NULL REFERENCES branches(id),
  transfer_no VARCHAR(80) NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','sent','received','cancelled')),
  created_by UUID REFERENCES users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (from_branch_id <> to_branch_id),
  UNIQUE (from_branch_id, transfer_no)
);
CREATE TABLE stock_transfer_lines (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  transfer_id UUID NOT NULL REFERENCES stock_transfers(id),
  product_id UUID NOT NULL REFERENCES products(id),
  quantity NUMERIC(18,3) NOT NULL CHECK (quantity > 0)
);

CREATE TABLE members (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES organizations(id),
  member_code VARCHAR(80) NOT NULL,
  name VARCHAR(180) NOT NULL,
  phone VARCHAR(50),
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (organization_id, member_code)
);
CREATE TABLE sales (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  branch_id UUID NOT NULL REFERENCES branches(id),
  terminal_id UUID REFERENCES terminals(id),
  cashier_id UUID NOT NULL REFERENCES users(id),
  member_id UUID REFERENCES members(id),
  receipt_no VARCHAR(100) NOT NULL,
  client_txn_id VARCHAR(100) NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'paid' CHECK (status IN ('pending_sync','paid','partially_refunded','refunded','voided')),
  currency_code CHAR(3) NOT NULL REFERENCES currencies(code),
  exchange_rate_snapshot NUMERIC(20,8) NOT NULL DEFAULT 1 CHECK (exchange_rate_snapshot > 0),
  subtotal NUMERIC(18,4) NOT NULL CHECK (subtotal >= 0),
  discount_total NUMERIC(18,4) NOT NULL DEFAULT 0 CHECK (discount_total >= 0),
  tax_total NUMERIC(18,4) NOT NULL DEFAULT 0 CHECK (tax_total >= 0),
  grand_total NUMERIC(18,4) NOT NULL CHECK (grand_total >= 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (branch_id, receipt_no),
  UNIQUE (branch_id, client_txn_id)
);
CREATE TABLE sale_lines (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  sale_id UUID NOT NULL REFERENCES sales(id),
  product_id UUID NOT NULL REFERENCES products(id),
  sku_snapshot VARCHAR(80) NOT NULL,
  name_snapshot VARCHAR(220) NOT NULL,
  unit_snapshot VARCHAR(40) NOT NULL,
  price_type VARCHAR(20) NOT NULL CHECK (price_type IN ('retail','wholesale')),
  quantity NUMERIC(18,3) NOT NULL CHECK (quantity > 0),
  unit_price NUMERIC(18,4) NOT NULL CHECK (unit_price >= 0),
  discount_amount NUMERIC(18,4) NOT NULL DEFAULT 0 CHECK (discount_amount >= 0),
  line_total NUMERIC(18,4) NOT NULL CHECK (line_total >= 0)
);
CREATE TABLE sale_payments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  sale_id UUID NOT NULL REFERENCES sales(id),
  payment_method VARCHAR(30) NOT NULL,
  currency_code CHAR(3) NOT NULL REFERENCES currencies(code),
  exchange_rate_snapshot NUMERIC(20,8) NOT NULL DEFAULT 1 CHECK (exchange_rate_snapshot > 0),
  amount NUMERIC(18,4) NOT NULL CHECK (amount > 0),
  amount_in_sale_currency NUMERIC(18,4) NOT NULL CHECK (amount_in_sale_currency > 0),
  reference_no VARCHAR(120),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE refunds (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  sale_id UUID NOT NULL REFERENCES sales(id),
  branch_id UUID NOT NULL REFERENCES branches(id),
  refund_no VARCHAR(100) NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'completed' CHECK (status IN ('pending','completed','cancelled')),
  currency_code CHAR(3) NOT NULL REFERENCES currencies(code),
  refund_total NUMERIC(18,4) NOT NULL CHECK (refund_total >= 0),
  reason TEXT NOT NULL DEFAULT '',
  created_by UUID NOT NULL REFERENCES users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (branch_id, refund_no)
);
CREATE TABLE refund_lines (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  refund_id UUID NOT NULL REFERENCES refunds(id),
  sale_line_id UUID NOT NULL REFERENCES sale_lines(id),
  quantity NUMERIC(18,3) NOT NULL CHECK (quantity > 0),
  amount NUMERIC(18,4) NOT NULL CHECK (amount >= 0)
);
CREATE TABLE loyalty_ledger (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  member_id UUID NOT NULL REFERENCES members(id),
  branch_id UUID NOT NULL REFERENCES branches(id),
  sale_id UUID REFERENCES sales(id),
  refund_id UUID REFERENCES refunds(id),
  points_change INTEGER NOT NULL CHECK (points_change <> 0),
  note VARCHAR(180) NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE member_wallet_ledger (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  member_id UUID NOT NULL REFERENCES members(id),
  branch_id UUID NOT NULL REFERENCES branches(id),
  currency_code CHAR(3) NOT NULL REFERENCES currencies(code),
  amount_change NUMERIC(18,4) NOT NULL CHECK (amount_change <> 0),
  reference_type VARCHAR(40) NOT NULL,
  reference_id UUID,
  note TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE cash_sessions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  branch_id UUID NOT NULL REFERENCES branches(id),
  terminal_id UUID NOT NULL REFERENCES terminals(id),
  cashier_id UUID NOT NULL REFERENCES users(id),
  status VARCHAR(20) NOT NULL DEFAULT 'open' CHECK (status IN ('open','closed')),
  opening_amount NUMERIC(18,4) NOT NULL DEFAULT 0,
  closing_amount NUMERIC(18,4),
  opened_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  closed_at TIMESTAMPTZ
);
CREATE TABLE audit_logs (
  id BIGSERIAL PRIMARY KEY,
  organization_id UUID REFERENCES organizations(id),
  branch_id UUID REFERENCES branches(id),
  user_id UUID REFERENCES users(id),
  action VARCHAR(100) NOT NULL,
  entity_type VARCHAR(80),
  entity_id UUID,
  details JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE sync_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  terminal_id UUID NOT NULL REFERENCES terminals(id),
  client_event_id VARCHAR(120) NOT NULL,
  event_type VARCHAR(80) NOT NULL,
  payload JSONB NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'received' CHECK (status IN ('received','processed','rejected')),
  error_message TEXT,
  received_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  processed_at TIMESTAMPTZ,
  UNIQUE (terminal_id, client_event_id)
);
CREATE TABLE app_settings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES organizations(id),
  branch_id UUID REFERENCES branches(id),
  setting_key VARCHAR(100) NOT NULL,
  setting_value JSONB NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (organization_id, branch_id, setting_key)
);

INSERT INTO currencies(code,name,symbol,minor_units) VALUES
 ('MMK','Myanmar Kyat','Ks',0),('MYR','Malaysian Ringgit','RM',2),('USD','US Dollar','$',2)
ON CONFLICT (code) DO NOTHING;
COMMIT;
