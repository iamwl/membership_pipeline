-- ============================================================================
-- Top 10 Members by Total Spending
-- ============================================================================

SELECT
    m.membership_id,
    m.first_name,
    m.last_name,
    m.email,
    COUNT(t.transaction_id) as total_transactions,
    SUM(t.total_amount) as total_spending,
    AVG(t.total_amount) as avg_transaction_amount,
    MAX(t.transaction_date) as last_purchase_date
FROM
    members m
    INNER JOIN transactions t ON m.membership_id = t.membership_id
WHERE
    t.status = 'completed'
GROUP BY
    m.membership_id,
    m.first_name,
    m.last_name,
    m.email
ORDER BY
    total_spending DESC
LIMIT 10;
