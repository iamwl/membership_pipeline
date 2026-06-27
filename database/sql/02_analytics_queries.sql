-- ============================================================================
-- E-Commerce Analytics Queries
-- ============================================================================

-- ============================================================================
-- Query 1: Top 10 Members by Spending
-- Description: Returns the top 10 members ranked by total spending amount
-- ============================================================================

-- Option 1: Basic query with total spending
SELECT
    m.membership_id,
    m.first_name,
    m.last_name,
    m.email,
    COUNT(DISTINCT t.transaction_id) AS total_transactions,
    SUM(t.total_amount) AS total_spending,
    AVG(t.total_amount) AS avg_transaction_amount,
    MAX(t.transaction_date) AS last_transaction_date
FROM
    members m
    INNER JOIN transactions t ON m.membership_id = t.membership_id
WHERE
    t.status = 'completed'
GROUP BY
    m.membership_id, m.first_name, m.last_name, m.email
ORDER BY
    total_spending DESC
LIMIT 10;


-- Option 2: With additional insights (items purchased, avg basket size)
SELECT
    m.membership_id,
    m.first_name || ' ' || m.last_name AS full_name,
    m.email,
    COUNT(DISTINCT t.transaction_id) AS total_transactions,
    SUM(t.total_items) AS total_items_purchased,
    SUM(t.total_amount) AS total_spending,
    ROUND(AVG(t.total_amount), 2) AS avg_transaction_amount,
    ROUND(SUM(t.total_amount) / COUNT(DISTINCT t.transaction_id), 2) AS avg_basket_size,
    MAX(t.transaction_date) AS last_purchase_date,
    MIN(t.transaction_date) AS first_purchase_date
FROM
    members m
    INNER JOIN transactions t ON m.membership_id = t.membership_id
WHERE
    t.status = 'completed'
GROUP BY
    m.membership_id, m.first_name, m.last_name, m.email
ORDER BY
    total_spending DESC
LIMIT 10;


-- Option 3: With percentage of total revenue
WITH member_spending AS (
    SELECT
        m.membership_id,
        m.first_name || ' ' || m.last_name AS full_name,
        m.email,
        COUNT(DISTINCT t.transaction_id) AS total_transactions,
        SUM(t.total_amount) AS total_spending
    FROM
        members m
        INNER JOIN transactions t ON m.membership_id = t.membership_id
    WHERE
        t.status = 'completed'
    GROUP BY
        m.membership_id, m.first_name, m.last_name, m.email
),
total_revenue AS (
    SELECT SUM(total_amount) AS total FROM transactions WHERE status = 'completed'
)
SELECT
    ms.membership_id,
    ms.full_name,
    ms.email,
    ms.total_transactions,
    ms.total_spending,
    ROUND((ms.total_spending / tr.total * 100), 2) AS percent_of_total_revenue,
    RANK() OVER (ORDER BY ms.total_spending DESC) AS spending_rank
FROM
    member_spending ms
    CROSS JOIN total_revenue tr
ORDER BY
    ms.total_spending DESC
LIMIT 10;


-- ============================================================================
-- Query 2: Top 3 Most Frequently Bought Items
-- Description: Returns the top 3 items by purchase frequency (number of times bought)
-- ============================================================================

-- Option 1: By number of transactions containing the item
SELECT
    i.item_id,
    i.item_name,
    m.manufacturer_name,
    i.cost AS current_cost,
    COUNT(DISTINCT ti.transaction_id) AS times_purchased,
    SUM(ti.quantity) AS total_quantity_sold,
    SUM(ti.total_price) AS total_revenue,
    COUNT(DISTINCT t.membership_id) AS unique_buyers
FROM
    items i
    INNER JOIN transaction_items ti ON i.item_id = ti.item_id
    INNER JOIN transactions t ON ti.transaction_id = t.transaction_id
    INNER JOIN manufacturers m ON i.manufacturer_id = m.manufacturer_id
WHERE
    t.status = 'completed'
GROUP BY
    i.item_id, i.item_name, m.manufacturer_name, i.cost
ORDER BY
    times_purchased DESC
LIMIT 3;


-- Option 2: By total quantity sold
SELECT
    i.item_id,
    i.item_name,
    m.manufacturer_name,
    i.cost AS current_cost,
    i.weight_kg,
    SUM(ti.quantity) AS total_quantity_sold,
    COUNT(DISTINCT ti.transaction_id) AS times_purchased,
    SUM(ti.total_price) AS total_revenue,
    ROUND(AVG(ti.quantity), 2) AS avg_quantity_per_transaction,
    COUNT(DISTINCT t.membership_id) AS unique_buyers
FROM
    items i
    INNER JOIN transaction_items ti ON i.item_id = ti.item_id
    INNER JOIN transactions t ON ti.transaction_id = t.transaction_id
    INNER JOIN manufacturers m ON i.manufacturer_id = m.manufacturer_id
WHERE
    t.status = 'completed'
GROUP BY
    i.item_id, i.item_name, m.manufacturer_name, i.cost, i.weight_kg
ORDER BY
    total_quantity_sold DESC
LIMIT 3;


-- Option 3: With market share and trend analysis
WITH item_stats AS (
    SELECT
        i.item_id,
        i.item_name,
        m.manufacturer_name,
        SUM(ti.quantity) AS total_quantity_sold,
        COUNT(DISTINCT ti.transaction_id) AS times_purchased,
        SUM(ti.total_price) AS total_revenue,
        COUNT(DISTINCT t.membership_id) AS unique_buyers
    FROM
        items i
        INNER JOIN transaction_items ti ON i.item_id = ti.item_id
        INNER JOIN transactions t ON ti.transaction_id = t.transaction_id
        INNER JOIN manufacturers m ON i.manufacturer_id = m.manufacturer_id
    WHERE
        t.status = 'completed'
    GROUP BY
        i.item_id, i.item_name, m.manufacturer_name
),
totals AS (
    SELECT
        SUM(total_quantity_sold) AS total_items_sold,
        SUM(total_revenue) AS total_revenue
    FROM item_stats
)
SELECT
    ist.item_id,
    ist.item_name,
    ist.manufacturer_name,
    ist.times_purchased,
    ist.total_quantity_sold,
    ROUND((ist.total_quantity_sold::NUMERIC / t.total_items_sold * 100), 2) AS market_share_by_quantity,
    ist.total_revenue,
    ROUND((ist.total_revenue / t.total_revenue * 100), 2) AS market_share_by_revenue,
    ist.unique_buyers,
    RANK() OVER (ORDER BY ist.times_purchased DESC) AS popularity_rank
FROM
    item_stats ist
    CROSS JOIN totals t
ORDER BY
    ist.times_purchased DESC
LIMIT 3;


-- ============================================================================
-- Additional Useful Business Queries
-- ============================================================================

-- Query 3: Member Lifetime Value (LTV) Analysis
SELECT
    m.membership_id,
    m.first_name || ' ' || m.last_name AS full_name,
    COUNT(DISTINCT t.transaction_id) AS total_orders,
    SUM(t.total_amount) AS lifetime_value,
    ROUND(AVG(t.total_amount), 2) AS avg_order_value,
    EXTRACT(DAYS FROM (MAX(t.transaction_date) - MIN(t.transaction_date))) AS customer_lifetime_days,
    CASE
        WHEN EXTRACT(DAYS FROM (CURRENT_TIMESTAMP - MAX(t.transaction_date))) <= 30 THEN 'Active'
        WHEN EXTRACT(DAYS FROM (CURRENT_TIMESTAMP - MAX(t.transaction_date))) <= 90 THEN 'At Risk'
        ELSE 'Churned'
    END AS customer_status
FROM
    members m
    INNER JOIN transactions t ON m.membership_id = t.membership_id
WHERE
    t.status = 'completed'
GROUP BY
    m.membership_id, m.first_name, m.last_name
ORDER BY
    lifetime_value DESC;


-- Query 4: Product Performance by Manufacturer
SELECT
    m.manufacturer_name,
    COUNT(DISTINCT i.item_id) AS total_products,
    COUNT(DISTINCT ti.transaction_id) AS total_transactions,
    SUM(ti.quantity) AS total_units_sold,
    SUM(ti.total_price) AS total_revenue,
    ROUND(AVG(ti.unit_price), 2) AS avg_selling_price,
    ROUND(AVG(ti.quantity), 2) AS avg_units_per_transaction
FROM
    manufacturers m
    INNER JOIN items i ON m.manufacturer_id = i.manufacturer_id
    INNER JOIN transaction_items ti ON i.item_id = ti.item_id
    INNER JOIN transactions t ON ti.transaction_id = t.transaction_id
WHERE
    t.status = 'completed'
GROUP BY
    m.manufacturer_name
ORDER BY
    total_revenue DESC;


-- Query 5: Monthly Sales Trends
SELECT
    TO_CHAR(t.transaction_date, 'YYYY-MM') AS month,
    COUNT(DISTINCT t.transaction_id) AS total_transactions,
    COUNT(DISTINCT t.membership_id) AS unique_customers,
    SUM(t.total_amount) AS total_revenue,
    SUM(t.total_items) AS total_items_sold,
    ROUND(AVG(t.total_amount), 2) AS avg_transaction_value,
    ROUND(SUM(t.total_weight_kg), 2) AS total_weight_shipped_kg
FROM
    transactions t
WHERE
    t.status = 'completed'
GROUP BY
    TO_CHAR(t.transaction_date, 'YYYY-MM')
ORDER BY
    month DESC;


-- Query 6: Customer Segmentation by Purchase Frequency
WITH customer_segments AS (
    SELECT
        m.membership_id,
        m.first_name || ' ' || m.last_name AS full_name,
        COUNT(DISTINCT t.transaction_id) AS total_transactions,
        SUM(t.total_amount) AS total_spending,
        CASE
            WHEN COUNT(DISTINCT t.transaction_id) >= 10 THEN 'VIP'
            WHEN COUNT(DISTINCT t.transaction_id) >= 5 THEN 'Frequent'
            WHEN COUNT(DISTINCT t.transaction_id) >= 2 THEN 'Regular'
            ELSE 'Occasional'
        END AS customer_segment
    FROM
        members m
        INNER JOIN transactions t ON m.membership_id = t.membership_id
    WHERE
        t.status = 'completed'
    GROUP BY
        m.membership_id, m.first_name, m.last_name
)
SELECT
    customer_segment,
    COUNT(*) AS customer_count,
    SUM(total_transactions) AS total_orders,
    SUM(total_spending) AS total_revenue,
    ROUND(AVG(total_spending), 2) AS avg_revenue_per_customer,
    ROUND(AVG(total_transactions), 2) AS avg_orders_per_customer
FROM
    customer_segments
GROUP BY
    customer_segment
ORDER BY
    CASE customer_segment
        WHEN 'VIP' THEN 1
        WHEN 'Frequent' THEN 2
        WHEN 'Regular' THEN 3
        WHEN 'Occasional' THEN 4
    END;


-- Query 7: Items Frequently Bought Together (Market Basket Analysis)
SELECT
    i1.item_name AS item_1,
    i2.item_name AS item_2,
    COUNT(DISTINCT ti1.transaction_id) AS times_bought_together,
    ROUND(AVG(t.total_amount), 2) AS avg_transaction_value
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
    COUNT(DISTINCT ti1.transaction_id) >= 5
ORDER BY
    times_bought_together DESC
LIMIT 10;


-- Query 8: Revenue by Date Range
SELECT
    DATE(t.transaction_date) AS transaction_date,
    COUNT(DISTINCT t.transaction_id) AS total_transactions,
    SUM(t.total_amount) AS daily_revenue,
    AVG(t.total_amount) AS avg_transaction_value,
    SUM(t.total_items) AS items_sold
FROM
    transactions t
WHERE
    t.status = 'completed'
    AND t.transaction_date >= CURRENT_DATE - INTERVAL '30 days'
GROUP BY
    DATE(t.transaction_date)
ORDER BY
    transaction_date DESC;
