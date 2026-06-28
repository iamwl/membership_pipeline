-- ============================================================
-- Role-Based Access Control Setup
-- Section 3 - Design 1: Database Access Strategy
-- ============================================================
-- This script creates three roles for different teams:
-- 1. logistics_role - View sales/weight data and update transaction status
-- 2. analytics_role - Read-only access for analysis
-- 3. sales_role - Manage product catalog (add/update/delete items)
-- ============================================================

-- Create three team roles
CREATE ROLE logistics_role;
CREATE ROLE analytics_role;
CREATE ROLE sales_role;

-- ============================================================
-- LOGISTICS ROLE: View sales/weight + update transaction status
-- ============================================================
GRANT CONNECT ON DATABASE ecommerce_db TO logistics_role;
GRANT USAGE ON SCHEMA public TO logistics_role;

-- Read access to relevant tables
GRANT SELECT ON members, items, transactions, transaction_items TO logistics_role;

-- Column-level update permission: can only update status and updated_at
GRANT UPDATE (status, updated_at) ON transactions TO logistics_role;

-- ============================================================
-- ANALYTICS ROLE: Read-only access to all tables
-- ============================================================
GRANT CONNECT ON DATABASE ecommerce_db TO analytics_role;
GRANT USAGE ON SCHEMA public TO analytics_role;

-- Read-only access to all tables for analysis
GRANT SELECT ON members, manufacturers, items, transactions, transaction_items TO analytics_role;

-- ============================================================
-- SALES ROLE: Manage product catalog
-- ============================================================
GRANT CONNECT ON DATABASE ecommerce_db TO sales_role;
GRANT USAGE ON SCHEMA public TO sales_role;

-- Read access to all tables (needed to see relationships)
GRANT SELECT ON ALL TABLES IN SCHEMA public TO sales_role;

-- Write access to items and manufacturers only
GRANT INSERT ON items, manufacturers TO sales_role;
GRANT UPDATE, DELETE ON items TO sales_role;

-- Sequence permissions for auto-increment IDs
GRANT USAGE, SELECT ON SEQUENCE items_item_id_seq TO sales_role;
GRANT USAGE, SELECT ON SEQUENCE manufacturers_manufacturer_id_seq TO sales_role;

-- ============================================================
-- Security: Prevent roles from creating objects
-- ============================================================
ALTER ROLE logistics_role NOSUPERUSER NOCREATEDB NOCREATEROLE;
ALTER ROLE analytics_role NOSUPERUSER NOCREATEDB NOCREATEROLE;
ALTER ROLE sales_role NOSUPERUSER NOCREATEDB NOCREATEROLE;
