-- ============================================================
-- Permission Testing Script
-- Section 3 - Design 1: Database Access Strategy
-- ============================================================
-- This script tests that each role has the correct permissions
-- Run with: psql -U user -d ecommerce_db -f 06_test_permissions.sql
-- ============================================================

\echo '============================================================'
\echo 'TESTING LOGISTICS ROLE PERMISSIONS'
\echo '============================================================'
SET ROLE logistics_user;

\echo '✓ Test 1: Read transactions with weight (should succeed)'
SELECT transaction_id, total_weight_kg, status FROM transactions LIMIT 3;

\echo ''
\echo '✓ Test 2: Read transaction items with weight (should succeed)'
SELECT ti.transaction_item_id, ti.quantity, ti.total_weight_kg, i.item_name
FROM transaction_items ti
JOIN items i ON ti.item_id = i.item_id
LIMIT 3;

\echo ''
\echo '✓ Test 3: Read member information (should succeed)'
SELECT membership_id, first_name, last_name FROM members LIMIT 3;

\echo ''
\echo '✓ Test 4: Update transaction status (should succeed)'
UPDATE transactions SET status = 'completed', updated_at = NOW()
WHERE transaction_id = 1;

\echo ''
\echo '✗ Test 5: Try to update total_amount (should FAIL with permission denied)'
UPDATE transactions SET total_amount = 999.99 WHERE transaction_id = 1;

\echo ''
\echo '✗ Test 6: Try to delete transaction (should FAIL with permission denied)'
DELETE FROM transactions WHERE transaction_id = 1;

RESET ROLE;

\echo ''
\echo '============================================================'
\echo 'TESTING ANALYTICS ROLE PERMISSIONS'
\echo '============================================================'
SET ROLE analytics_user;

\echo '✓ Test 1: Read members table (should succeed)'
SELECT COUNT(*) as member_count FROM members;

\echo ''
\echo '✓ Test 2: Read transactions table (should succeed)'
SELECT COUNT(*) as transaction_count FROM transactions;

\echo ''
\echo '✓ Test 3: Read items table (should succeed)'
SELECT COUNT(*) as item_count FROM items;

\echo ''
\echo '✓ Test 4: Complex analytical query (should succeed)'
SELECT
    m.membership_id,
    m.first_name,
    m.last_name,
    COUNT(t.transaction_id) as total_orders,
    SUM(t.total_amount) as total_spent
FROM members m
LEFT JOIN transactions t ON m.membership_id = t.membership_id
GROUP BY m.membership_id, m.first_name, m.last_name
ORDER BY total_spent DESC
LIMIT 5;

\echo ''
\echo '✗ Test 5: Try to insert item (should FAIL with permission denied)'
INSERT INTO items (item_name, manufacturer_id, cost, weight_kg)
VALUES ('Unauthorized Item', 1, 10.0, 1.0);

\echo ''
\echo '✗ Test 6: Try to update member email (should FAIL with permission denied)'
UPDATE members SET email = 'hacked@example.com' WHERE membership_id = 'M001';

RESET ROLE;

\echo ''
\echo '============================================================'
\echo 'TESTING SALES ROLE PERMISSIONS'
\echo '============================================================'
SET ROLE sales_user;

\echo '✓ Test 1: Insert new manufacturer (should succeed)'
INSERT INTO manufacturers (manufacturer_name)
VALUES ('Test Manufacturer Co');

\echo ''
\echo '✓ Test 2: Insert new item (should succeed)'
INSERT INTO items (item_name, manufacturer_id, cost, weight_kg)
VALUES ('Test Product Alpha', 1, 29.99, 0.5);

\echo ''
\echo '✓ Test 3: Update item (soft delete via is_active flag, should succeed)'
UPDATE items SET is_active = FALSE
WHERE item_name = 'Test Product Alpha';

\echo ''
\echo '✓ Test 4: Read items to verify update (should succeed)'
SELECT item_id, item_name, is_active
FROM items
WHERE item_name = 'Test Product Alpha';

\echo ''
\echo '✓ Test 5: Delete test item (should succeed)'
DELETE FROM items WHERE item_name = 'Test Product Alpha';

\echo ''
\echo '✓ Test 6: Delete test manufacturer (should succeed)'
DELETE FROM manufacturers WHERE manufacturer_name = 'Test Manufacturer Co';

\echo ''
\echo '✗ Test 7: Try to modify member data (should FAIL with permission denied)'
UPDATE members SET email = 'unauthorized@evil.com' WHERE membership_id = 'M001';

\echo ''
\echo '✗ Test 8: Try to modify transaction amounts (should FAIL with permission denied)'
UPDATE transactions SET total_amount = 0.01 WHERE transaction_id = 1;

RESET ROLE;

\echo ''
\echo '============================================================'
\echo 'PERMISSION TESTING COMPLETE'
\echo '============================================================'
\echo 'Expected results:'
\echo '  - Tests marked with ✓ should succeed'
\echo '  - Tests marked with ✗ should fail with "permission denied"'
\echo '============================================================'
