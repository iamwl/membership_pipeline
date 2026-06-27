-- ============================================================================
-- Team Usage Examples - Role-Based Access Control
-- ============================================================================

-- ============================================================================
-- LOGISTICS TEAM EXAMPLES
-- ============================================================================

-- Example 1: Get order details with weights for shipping
SELECT
    transaction_id,
    customer_name,
    customer_email,
    total_weight_kg,
    total_items,
    status
FROM logistics_order_details
WHERE status = 'completed'
ORDER BY transaction_date DESC
LIMIT 100;

-- Example 2: Get detailed weight breakdown for a specific order
SELECT
    transaction_id,
    item_name,
    quantity,
    unit_weight,
    item_total_weight,
    total_weight_kg AS order_total_weight
FROM logistics_order_details
WHERE transaction_id = 1;

-- Example 3: Get orders ready for shipping (completed but not yet processed)
SELECT
    transaction_id,
    customer_name,
    total_weight_kg,
    total_items,
    transaction_date
FROM logistics_order_details
WHERE status = 'completed'
ORDER BY transaction_date ASC;

-- Example 4: Update transaction status using the safe function
SELECT update_transaction_status(1, 'completed');

-- Example 5: Mark transaction as shipped (custom status handling)
UPDATE transactions
SET status = 'completed',
    updated_at = CURRENT_TIMESTAMP
WHERE transaction_id = 5
  AND status = 'pending';

-- Example 6: Get orders by weight range (for shipping optimization)
SELECT
    transaction_id,
    customer_name,
    total_weight_kg,
    total_amount,
    CASE
        WHEN total_weight_kg < 1 THEN 'Light'
        WHEN total_weight_kg < 5 THEN 'Medium'
        ELSE 'Heavy'
    END AS weight_category
FROM logistics_order_details
WHERE status = 'completed'
ORDER BY total_weight_kg DESC;

-- Example 7: View audit trail of status changes
SELECT
    transaction_id,
    old_status,
    new_status,
    changed_by,
    changed_at
FROM transaction_audit_log
ORDER BY changed_at DESC
LIMIT 50;

-- ============================================================================
-- ANALYTICS TEAM EXAMPLES
-- ============================================================================

-- Example 1: Top 10 members by lifetime value
SELECT
    membership_id,
    full_name,
    email,
    total_orders,
    lifetime_value,
    avg_order_value,
    customer_status
FROM analytics_member_summary
ORDER BY lifetime_value DESC
LIMIT 10;

-- Example 2: Customer segmentation analysis
SELECT
    customer_status,
    COUNT(*) AS customer_count,
    SUM(total_orders) AS total_orders,
    SUM(lifetime_value) AS total_revenue,
    AVG(lifetime_value) AS avg_ltv,
    AVG(avg_order_value) AS avg_aov
FROM analytics_member_summary
GROUP BY customer_status
ORDER BY total_revenue DESC;

-- Example 3: Product performance analysis
SELECT
    item_name,
    manufacturer_name,
    times_ordered,
    total_units_sold,
    total_revenue,
    ROUND(total_revenue / NULLIF(total_units_sold, 0), 2) AS revenue_per_unit
FROM analytics_product_performance
WHERE total_units_sold > 0
ORDER BY total_revenue DESC
LIMIT 20;

-- Example 4: Monthly sales trends
SELECT
    TO_CHAR(sale_date, 'YYYY-MM') AS month,
    SUM(total_orders) AS monthly_orders,
    SUM(daily_revenue) AS monthly_revenue,
    AVG(avg_order_value) AS avg_order_value,
    SUM(items_sold) AS items_sold
FROM analytics_daily_sales
GROUP BY TO_CHAR(sale_date, 'YYYY-MM')
ORDER BY month DESC;

-- Example 5: Cohort analysis - members by signup month
SELECT
    TO_CHAR(member_since, 'YYYY-MM') AS cohort_month,
    COUNT(*) AS members_count,
    SUM(total_orders) AS total_orders,
    SUM(lifetime_value) AS cohort_revenue,
    AVG(lifetime_value) AS avg_ltv,
    SUM(CASE WHEN customer_status = 'Active' THEN 1 ELSE 0 END) AS active_members
FROM analytics_member_summary
GROUP BY TO_CHAR(member_since, 'YYYY-MM')
ORDER BY cohort_month DESC;

-- Example 6: Revenue by day of week
SELECT
    TO_CHAR(sale_date, 'Day') AS day_of_week,
    EXTRACT(DOW FROM sale_date) AS day_number,
    AVG(daily_revenue) AS avg_revenue,
    AVG(total_orders) AS avg_orders,
    AVG(avg_order_value) AS avg_order_value
FROM analytics_daily_sales
GROUP BY TO_CHAR(sale_date, 'Day'), EXTRACT(DOW FROM sale_date)
ORDER BY day_number;

-- Example 7: Product category analysis
SELECT
    manufacturer_name,
    COUNT(DISTINCT item_id) AS products_count,
    SUM(total_units_sold) AS units_sold,
    SUM(total_revenue) AS revenue,
    AVG(current_price) AS avg_price
FROM analytics_product_performance
GROUP BY manufacturer_name
ORDER BY revenue DESC;

-- Example 8: Customer purchase frequency distribution
SELECT
    CASE
        WHEN total_orders = 1 THEN '1 order'
        WHEN total_orders BETWEEN 2 AND 3 THEN '2-3 orders'
        WHEN total_orders BETWEEN 4 AND 5 THEN '4-5 orders'
        ELSE '6+ orders'
    END AS order_frequency,
    COUNT(*) AS customer_count,
    SUM(lifetime_value) AS segment_revenue,
    AVG(lifetime_value) AS avg_revenue_per_customer
FROM analytics_member_summary
GROUP BY
    CASE
        WHEN total_orders = 1 THEN '1 order'
        WHEN total_orders BETWEEN 2 AND 3 THEN '2-3 orders'
        WHEN total_orders BETWEEN 4 AND 5 THEN '4-5 orders'
        ELSE '6+ orders'
    END
ORDER BY segment_revenue DESC;

-- Example 9: Items frequently bought together (market basket analysis)
SELECT
    i1.item_name AS item_1,
    i2.item_name AS item_2,
    COUNT(DISTINCT ti1.transaction_id) AS times_bought_together
FROM
    transaction_items ti1
    INNER JOIN transaction_items ti2 ON ti1.transaction_id = ti2.transaction_id
        AND ti1.item_id < ti2.item_id
    INNER JOIN items i1 ON ti1.item_id = i1.item_id
    INNER JOIN items i2 ON ti2.item_id = i2.item_id
    INNER JOIN transactions t ON ti1.transaction_id = t.transaction_id
WHERE
    t.status = 'completed'
GROUP BY
    i1.item_name, i2.item_name
HAVING
    COUNT(DISTINCT ti1.transaction_id) >= 2
ORDER BY
    times_bought_together DESC
LIMIT 10;

-- Example 10: Revenue forecast based on historical trends
WITH daily_stats AS (
    SELECT
        sale_date,
        daily_revenue,
        AVG(daily_revenue) OVER (
            ORDER BY sale_date
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) AS moving_avg_7day
    FROM analytics_daily_sales
)
SELECT
    sale_date,
    daily_revenue,
    moving_avg_7day,
    CASE
        WHEN daily_revenue > moving_avg_7day * 1.2 THEN 'High'
        WHEN daily_revenue < moving_avg_7day * 0.8 THEN 'Low'
        ELSE 'Normal'
    END AS performance
FROM daily_stats
ORDER BY sale_date DESC
LIMIT 30;

-- ============================================================================
-- SALES TEAM EXAMPLES
-- ============================================================================

-- Example 1: View all items with order history
SELECT
    item_id,
    item_name,
    manufacturer_name,
    cost,
    weight_kg,
    is_active,
    has_orders,
    created_at
FROM sales_items_management
ORDER BY created_at DESC;

-- Example 2: Add a new item using the safe function
SELECT add_new_item(
    'iPad Pro 12.9"',
    'Apple Inc.',
    1099.00,
    0.682
);

-- Example 3: Update item price
UPDATE items
SET cost = 899.00,
    updated_at = CURRENT_TIMESTAMP
WHERE item_name = 'iPhone 14 Pro';

-- Example 4: Deactivate an old item (soft delete)
SELECT deactivate_item(5);

-- Example 5: Get inactive items that can be purged
SELECT
    item_id,
    item_name,
    manufacturer_name,
    cost,
    is_active,
    has_orders
FROM sales_items_management
WHERE is_active = FALSE
ORDER BY updated_at DESC;

-- Example 6: Add multiple items in batch
INSERT INTO items (item_name, manufacturer_id, cost, weight_kg, is_active)
VALUES
    ('AirPods Max', 1, 549.00, 0.385, TRUE),
    ('Magic Mouse', 1, 99.00, 0.099, TRUE),
    ('Magic Keyboard', 1, 149.00, 0.231, TRUE);

-- Example 7: Update item weight after verification
UPDATE items
SET weight_kg = 0.208,
    updated_at = CURRENT_TIMESTAMP
WHERE item_name = 'iPhone 14 Pro';

-- Example 8: Find items that have never been ordered (candidates for removal)
SELECT
    i.item_id,
    i.item_name,
    m.manufacturer_name,
    i.cost,
    i.created_at,
    EXTRACT(DAYS FROM (CURRENT_DATE - i.created_at::DATE)) AS days_in_catalog
FROM items i
    LEFT JOIN manufacturers m ON i.manufacturer_id = m.manufacturer_id
WHERE NOT EXISTS (
    SELECT 1 FROM transaction_items ti WHERE ti.item_id = i.item_id
)
  AND i.is_active = TRUE
ORDER BY i.created_at ASC;

-- Example 9: Get slow-moving items (low sales)
SELECT
    i.item_id,
    i.item_name,
    m.manufacturer_name,
    i.cost,
    COUNT(ti.transaction_item_id) AS times_ordered,
    SUM(ti.quantity) AS total_quantity
FROM items i
    LEFT JOIN manufacturers m ON i.manufacturer_id = m.manufacturer_id
    LEFT JOIN transaction_items ti ON i.item_id = ti.item_id
WHERE i.is_active = TRUE
GROUP BY i.item_id, i.item_name, m.manufacturer_name, i.cost
HAVING COUNT(ti.transaction_item_id) < 5
ORDER BY times_ordered ASC;

-- Example 10: Add a new manufacturer and item
-- First, add manufacturer (if not exists)
INSERT INTO manufacturers (manufacturer_name)
VALUES ('Bose Corporation')
ON CONFLICT DO NOTHING;

-- Then add item
SELECT add_new_item(
    'QuietComfort 45 Headphones',
    'Bose Corporation',
    329.00,
    0.240
);

-- ============================================================================
-- CROSS-TEAM COLLABORATION EXAMPLES
-- ============================================================================

-- Example: Analytics provides insights, Sales takes action
-- Analytics identifies low-performing items
-- Sales team can then decide whether to discount or remove them

-- Analytics query (read-only)
SELECT
    item_name,
    manufacturer_name,
    times_ordered,
    total_revenue,
    CASE
        WHEN times_ordered = 0 THEN 'Never Ordered'
        WHEN times_ordered < 3 THEN 'Very Low'
        WHEN times_ordered < 10 THEN 'Low'
        ELSE 'Performing'
    END AS sales_status
FROM analytics_product_performance
WHERE times_ordered < 10 OR times_ordered IS NULL
ORDER BY times_ordered ASC NULLS FIRST;

-- Sales team action (if logged in as sales_role)
-- UPDATE items SET cost = cost * 0.8 WHERE item_id IN (...);
