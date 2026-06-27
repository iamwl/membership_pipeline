-- ============================================================================
-- Top 3 Most Frequently Bought Items
-- ============================================================================

SELECT
    i.item_id,
    i.item_name,
    mf.manufacturer_name,
    COUNT(DISTINCT ti.transaction_id) as times_purchased,
    SUM(ti.quantity) as total_quantity_sold,
    SUM(ti.total_price) as total_revenue,
    AVG(ti.unit_price) as avg_unit_price,
    COUNT(DISTINCT t.membership_id) as unique_buyers
FROM
    items i
    INNER JOIN transaction_items ti ON i.item_id = ti.item_id
    INNER JOIN transactions t ON ti.transaction_id = t.transaction_id
    INNER JOIN manufacturers mf ON i.manufacturer_id = mf.manufacturer_id
WHERE
    t.status = 'completed'
GROUP BY
    i.item_id,
    i.item_name,
    mf.manufacturer_name
ORDER BY
    times_purchased DESC
LIMIT 3;
