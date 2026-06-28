-- ============================================================
-- User Account Creation
-- Section 3 - Design 1: Database Access Strategy
-- ============================================================
-- This script creates example users for each team role
-- In production, use stronger passwords and consider external auth
-- ============================================================

-- Create logistics team user
CREATE USER logistics_user WITH PASSWORD 'logistics_pass_2026';
GRANT logistics_role TO logistics_user;

-- Create analytics team user
CREATE USER analytics_user WITH PASSWORD 'analytics_pass_2026';
GRANT analytics_role TO analytics_user;

-- Create sales team user
CREATE USER sales_user WITH PASSWORD 'sales_pass_2026';
GRANT sales_role TO sales_user;

-- ============================================================
-- Connection String Examples:
-- ============================================================
-- Logistics: postgresql://logistics_user:logistics_pass_2026@localhost:5432/ecommerce_db
-- Analytics: postgresql://analytics_user:analytics_pass_2026@localhost:5432/ecommerce_db
-- Sales:     postgresql://sales_user:sales_pass_2026@localhost:5432/ecommerce_db
-- ============================================================
