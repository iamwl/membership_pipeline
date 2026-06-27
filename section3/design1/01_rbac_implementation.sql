-- ============================================================================
-- Design 1: Role-Based Access Control (RBAC) Implementation
-- Database Access Strategy for E-Commerce Platform
-- ============================================================================

-- ============================================================================
-- PART 1: CREATE ROLES
-- ============================================================================

-- Logistics Team Role
CREATE ROLE logistics_role;

-- Analytics Team Role
CREATE ROLE analytics_role;

-- Sales Team Role
CREATE ROLE sales_role;

COMMENT ON ROLE logistics_role IS 'Role for logistics team - read sales details, update transaction status';
COMMENT ON ROLE analytics_role IS 'Role for analytics team - read-only access for analysis';
COMMENT ON ROLE sales_role IS 'Role for sales team - manage items catalog';

-- ============================================================================
-- PART 2: LOGISTICS TEAM PERMISSIONS
-- Requirements:
-- - Get sales details (especially weight of total items)
-- - Update table for completed transactions
-- ============================================================================

-- Grant SELECT on relevant tables
GRANT SELECT ON transactions TO logistics_role;
GRANT SELECT ON transaction_items TO logistics_role;
GRANT SELECT ON items TO logistics_role;
GRANT SELECT ON members TO logistics_role;

-- Grant UPDATE only on transaction status field
-- PostgreSQL doesn't support column-level UPDATE, so we use table-level with restriction
GRANT UPDATE (status, updated_at) ON transactions TO logistics_role;

-- Create a specific view for logistics operations
CREATE OR REPLACE VIEW logistics_order_details AS
SELECT
    t.transaction_id,
    t.membership_id,
    m.first_name || ' ' || m.last_name AS customer_name,
    m.email AS customer_email,
    t.transaction_date,
    t.total_amount,
    t.total_weight_kg,
    t.total_items,
    t.status,
    -- Item details
    ti.item_id,
    i.item_name,
    ti.quantity,
    ti.total_weight_kg AS item_total_weight,
    i.weight_kg AS unit_weight
FROM
    transactions t
    INNER JOIN members m ON t.membership_id = m.membership_id
    INNER JOIN transaction_items ti ON t.transaction_id = ti.transaction_id
    INNER JOIN items i ON ti.item_id = i.item_id;

GRANT SELECT ON logistics_order_details TO logistics_role;

-- Create function for updating transaction status (enforces business rules)
CREATE OR REPLACE FUNCTION update_transaction_status(
    p_transaction_id INTEGER,
    p_new_status VARCHAR(20)
) RETURNS BOOLEAN AS $$
DECLARE
    v_current_status VARCHAR(20);
    v_updated BOOLEAN;
BEGIN
    -- Validate status
    IF p_new_status NOT IN ('pending', 'completed', 'cancelled', 'refunded') THEN
        RAISE EXCEPTION 'Invalid status: %. Must be pending, completed, cancelled, or refunded', p_new_status;
    END IF;

    -- Get current status
    SELECT status INTO v_current_status FROM transactions WHERE transaction_id = p_transaction_id;

    IF v_current_status IS NULL THEN
        RAISE EXCEPTION 'Transaction ID % not found', p_transaction_id;
    END IF;

    -- Business rule: Cannot change status from 'completed' to 'pending'
    IF v_current_status = 'completed' AND p_new_status = 'pending' THEN
        RAISE EXCEPTION 'Cannot revert completed transaction to pending status';
    END IF;

    -- Update transaction status
    UPDATE transactions
    SET status = p_new_status,
        updated_at = CURRENT_TIMESTAMP
    WHERE transaction_id = p_transaction_id;

    v_updated := FOUND;

    -- Log the status change (audit trail)
    INSERT INTO transaction_audit_log (transaction_id, old_status, new_status, changed_by, changed_at)
    VALUES (p_transaction_id, v_current_status, p_new_status, CURRENT_USER, CURRENT_TIMESTAMP);

    RETURN v_updated;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Grant execute permission on the function
GRANT EXECUTE ON FUNCTION update_transaction_status(INTEGER, VARCHAR) TO logistics_role;

-- ============================================================================
-- PART 3: ANALYTICS TEAM PERMISSIONS
-- Requirements:
-- - Perform analysis on sales and membership status
-- - Read-only access (no updates)
-- ============================================================================

-- Grant SELECT on all tables (read-only)
GRANT SELECT ON ALL TABLES IN SCHEMA public TO analytics_role;

-- Grant SELECT on future tables automatically
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO analytics_role;

-- Explicitly grant on specific tables
GRANT SELECT ON members TO analytics_role;
GRANT SELECT ON manufacturers TO analytics_role;
GRANT SELECT ON items TO analytics_role;
GRANT SELECT ON transactions TO analytics_role;
GRANT SELECT ON transaction_items TO analytics_role;

-- Create analytics-specific views for common queries
CREATE OR REPLACE VIEW analytics_member_summary AS
SELECT
    m.membership_id,
    m.first_name || ' ' || m.last_name AS full_name,
    m.email,
    m.date_of_birth,
    EXTRACT(YEAR FROM AGE(CURRENT_DATE, m.date_of_birth)) AS age,
    m.created_at AS member_since,
    COUNT(DISTINCT t.transaction_id) AS total_orders,
    SUM(t.total_amount) AS lifetime_value,
    AVG(t.total_amount) AS avg_order_value,
    MAX(t.transaction_date) AS last_order_date,
    CASE
        WHEN MAX(t.transaction_date) >= CURRENT_DATE - INTERVAL '30 days' THEN 'Active'
        WHEN MAX(t.transaction_date) >= CURRENT_DATE - INTERVAL '90 days' THEN 'At Risk'
        ELSE 'Churned'
    END AS customer_status
FROM
    members m
    LEFT JOIN transactions t ON m.membership_id = t.membership_id AND t.status = 'completed'
GROUP BY
    m.membership_id, m.first_name, m.last_name, m.email, m.date_of_birth, m.created_at;

CREATE OR REPLACE VIEW analytics_product_performance AS
SELECT
    i.item_id,
    i.item_name,
    m.manufacturer_name,
    i.cost AS current_price,
    i.weight_kg,
    COUNT(DISTINCT ti.transaction_id) AS times_ordered,
    SUM(ti.quantity) AS total_units_sold,
    SUM(ti.total_price) AS total_revenue,
    AVG(ti.unit_price) AS avg_selling_price,
    COUNT(DISTINCT t.membership_id) AS unique_customers
FROM
    items i
    LEFT JOIN transaction_items ti ON i.item_id = ti.item_id
    LEFT JOIN transactions t ON ti.transaction_id = t.transaction_id AND t.status = 'completed'
    LEFT JOIN manufacturers m ON i.manufacturer_id = m.manufacturer_id
GROUP BY
    i.item_id, i.item_name, m.manufacturer_name, i.cost, i.weight_kg;

CREATE OR REPLACE VIEW analytics_daily_sales AS
SELECT
    DATE(transaction_date) AS sale_date,
    COUNT(DISTINCT transaction_id) AS total_orders,
    COUNT(DISTINCT membership_id) AS unique_customers,
    SUM(total_amount) AS daily_revenue,
    SUM(total_items) AS items_sold,
    AVG(total_amount) AS avg_order_value,
    SUM(total_weight_kg) AS total_weight_shipped
FROM
    transactions
WHERE
    status = 'completed'
GROUP BY
    DATE(transaction_date);

GRANT SELECT ON analytics_member_summary TO analytics_role;
GRANT SELECT ON analytics_product_performance TO analytics_role;
GRANT SELECT ON analytics_daily_sales TO analytics_role;

-- ============================================================================
-- PART 4: SALES TEAM PERMISSIONS
-- Requirements:
-- - Update database with new items
-- - Remove old items from database
-- ============================================================================

-- Grant SELECT on relevant tables
GRANT SELECT ON items TO sales_role;
GRANT SELECT ON manufacturers TO sales_role;

-- Grant INSERT, UPDATE, DELETE on items table
GRANT INSERT, UPDATE, DELETE ON items TO sales_role;

-- Grant INSERT on manufacturers (in case they need to add new manufacturers)
GRANT INSERT, SELECT ON manufacturers TO sales_role;

-- Grant usage on sequences (for auto-increment IDs)
GRANT USAGE, SELECT ON SEQUENCE items_item_id_seq TO sales_role;
GRANT USAGE, SELECT ON SEQUENCE manufacturers_manufacturer_id_seq TO sales_role;

-- Create view for items management
CREATE OR REPLACE VIEW sales_items_management AS
SELECT
    i.item_id,
    i.item_name,
    m.manufacturer_id,
    m.manufacturer_name,
    i.cost,
    i.weight_kg,
    i.is_active,
    i.created_at,
    i.updated_at,
    -- Show if item has been ordered
    EXISTS(SELECT 1 FROM transaction_items ti WHERE ti.item_id = i.item_id) AS has_orders
FROM
    items i
    INNER JOIN manufacturers m ON i.manufacturer_id = m.manufacturer_id;

GRANT SELECT ON sales_items_management TO sales_role;

-- Create function for safely removing items (soft delete)
CREATE OR REPLACE FUNCTION deactivate_item(p_item_id INTEGER) RETURNS BOOLEAN AS $$
DECLARE
    v_has_orders BOOLEAN;
    v_updated BOOLEAN;
BEGIN
    -- Check if item has existing orders
    SELECT EXISTS(SELECT 1 FROM transaction_items WHERE item_id = p_item_id)
    INTO v_has_orders;

    IF v_has_orders THEN
        -- Soft delete: mark as inactive instead of deleting
        UPDATE items
        SET is_active = FALSE,
            updated_at = CURRENT_TIMESTAMP
        WHERE item_id = p_item_id;

        v_updated := FOUND;

        RAISE NOTICE 'Item ID % has existing orders. Marked as inactive instead of deleting.', p_item_id;
    ELSE
        -- No orders, safe to delete
        DELETE FROM items WHERE item_id = p_item_id;

        v_updated := FOUND;

        RAISE NOTICE 'Item ID % deleted successfully.', p_item_id;
    END IF;

    RETURN v_updated;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

GRANT EXECUTE ON FUNCTION deactivate_item(INTEGER) TO sales_role;

-- Create function for adding new items
CREATE OR REPLACE FUNCTION add_new_item(
    p_item_name VARCHAR(255),
    p_manufacturer_name VARCHAR(255),
    p_cost DECIMAL(10,2),
    p_weight_kg DECIMAL(10,3)
) RETURNS INTEGER AS $$
DECLARE
    v_manufacturer_id INTEGER;
    v_item_id INTEGER;
BEGIN
    -- Validate inputs
    IF p_cost <= 0 THEN
        RAISE EXCEPTION 'Cost must be greater than 0';
    END IF;

    IF p_weight_kg <= 0 THEN
        RAISE EXCEPTION 'Weight must be greater than 0';
    END IF;

    -- Get or create manufacturer
    SELECT manufacturer_id INTO v_manufacturer_id
    FROM manufacturers
    WHERE manufacturer_name = p_manufacturer_name;

    IF v_manufacturer_id IS NULL THEN
        INSERT INTO manufacturers (manufacturer_name)
        VALUES (p_manufacturer_name)
        RETURNING manufacturer_id INTO v_manufacturer_id;

        RAISE NOTICE 'Created new manufacturer: %', p_manufacturer_name;
    END IF;

    -- Insert new item
    INSERT INTO items (item_name, manufacturer_id, cost, weight_kg, is_active)
    VALUES (p_item_name, v_manufacturer_id, p_cost, p_weight_kg, TRUE)
    RETURNING item_id INTO v_item_id;

    RAISE NOTICE 'Added new item: % (ID: %)', p_item_name, v_item_id;

    RETURN v_item_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

GRANT EXECUTE ON FUNCTION add_new_item(VARCHAR, VARCHAR, DECIMAL, DECIMAL) TO sales_role;

-- ============================================================================
-- PART 5: CREATE AUDIT LOG TABLE
-- ============================================================================

CREATE TABLE IF NOT EXISTS transaction_audit_log (
    audit_id SERIAL PRIMARY KEY,
    transaction_id INTEGER NOT NULL,
    old_status VARCHAR(20),
    new_status VARCHAR(20),
    changed_by VARCHAR(100) NOT NULL,
    changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_audit_transaction ON transaction_audit_log(transaction_id);
CREATE INDEX idx_audit_timestamp ON transaction_audit_log(changed_at);

-- Only allow INSERT on audit log (no updates or deletes)
GRANT INSERT, SELECT ON transaction_audit_log TO logistics_role;
GRANT SELECT ON transaction_audit_log TO analytics_role;

-- ============================================================================
-- PART 6: CREATE USERS AND ASSIGN ROLES
-- ============================================================================

-- Logistics team users
CREATE USER logistics_user1 WITH PASSWORD 'SecurePass123!';
CREATE USER logistics_user2 WITH PASSWORD 'SecurePass123!';

-- Analytics team users
CREATE USER analytics_user1 WITH PASSWORD 'SecurePass123!';
CREATE USER analytics_user2 WITH PASSWORD 'SecurePass123!';

-- Sales team users
CREATE USER sales_user1 WITH PASSWORD 'SecurePass123!';
CREATE USER sales_user2 WITH PASSWORD 'SecurePass123!';

-- Assign roles to users
GRANT logistics_role TO logistics_user1, logistics_user2;
GRANT analytics_role TO analytics_user1, analytics_user2;
GRANT sales_role TO sales_user1, sales_user2;

-- ============================================================================
-- PART 7: REVOKE PUBLIC PERMISSIONS
-- ============================================================================

-- Revoke default public permissions for security
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;

-- ============================================================================
-- COMMENTS AND DOCUMENTATION
-- ============================================================================

COMMENT ON ROLE logistics_role IS 'Logistics team: Read sales/orders, update transaction status';
COMMENT ON ROLE analytics_role IS 'Analytics team: Read-only access for analysis and reporting';
COMMENT ON ROLE sales_role IS 'Sales team: Manage items catalog (add/update/remove items)';

COMMENT ON VIEW logistics_order_details IS 'Logistics view showing order details with weights for shipping';
COMMENT ON VIEW analytics_member_summary IS 'Analytics view showing member statistics and customer lifetime value';
COMMENT ON VIEW analytics_product_performance IS 'Analytics view showing product sales performance';
COMMENT ON VIEW analytics_daily_sales IS 'Analytics view showing daily sales metrics';
COMMENT ON VIEW sales_items_management IS 'Sales view showing items with order history flags';

COMMENT ON FUNCTION update_transaction_status IS 'Safely update transaction status with business rules and audit logging';
COMMENT ON FUNCTION deactivate_item IS 'Safely remove items (soft delete if orders exist, hard delete otherwise)';
COMMENT ON FUNCTION add_new_item IS 'Add new item to catalog, creating manufacturer if needed';

-- ============================================================================
-- SUMMARY OF PERMISSIONS
-- ============================================================================

/*
LOGISTICS ROLE:
- SELECT: transactions, transaction_items, items, members
- UPDATE: transactions.status, transactions.updated_at
- EXECUTE: update_transaction_status()
- View: logistics_order_details

ANALYTICS ROLE:
- SELECT: All tables (read-only)
- Views: analytics_member_summary, analytics_product_performance, analytics_daily_sales
- NO: INSERT, UPDATE, DELETE permissions

SALES ROLE:
- SELECT: items, manufacturers
- INSERT, UPDATE, DELETE: items
- INSERT: manufacturers
- EXECUTE: add_new_item(), deactivate_item()
- View: sales_items_management
*/
