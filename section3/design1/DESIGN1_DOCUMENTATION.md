# Design 1: Database Access Strategy - Role-Based Access Control (RBAC)

## Overview

This design implements a comprehensive **Role-Based Access Control (RBAC)** strategy for the e-commerce database, ensuring that different teams have appropriate access levels based on their operational needs while maintaining data security and integrity.

---

## Team Requirements Summary

| Team | Read Access | Write Access | Special Requirements |
|------|-------------|--------------|---------------------|
| **Logistics** | Sales details, weights | Update transaction status | Cannot modify items or members |
| **Analytics** | All tables | None (read-only) | Should not perform any updates |
| **Sales** | Items, manufacturers | Add/update/remove items | Cannot modify transactions |

---

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                    E-COMMERCE DATABASE                          │
│                                                                 │
│  ┌──────────┐  ┌──────────────┐  ┌────────┐  ┌──────────────┐│
│  │ Members  │  │Transactions  │  │ Items  │  │Manufacturers ││
│  └────┬─────┘  └──────┬───────┘  └───┬────┘  └──────┬───────┘│
│       │               │               │              │         │
└───────┼───────────────┼───────────────┼──────────────┼─────────┘
        │               │               │              │
        │               │               │              │
┌───────┴───────────────┴───────────────┴──────────────┴─────────┐
│                   ROLE-BASED ACCESS CONTROL                     │
│                                                                 │
│  ┌─────────────────┐  ┌─────────────────┐  ┌────────────────┐ │
│  │ LOGISTICS_ROLE  │  │ ANALYTICS_ROLE  │  │   SALES_ROLE   │ │
│  ├─────────────────┤  ├─────────────────┤  ├────────────────┤ │
│  │ Permissions:    │  │ Permissions:    │  │ Permissions:   │ │
│  │ • SELECT trans. │  │ • SELECT all    │  │ • SELECT items │ │
│  │ • SELECT items  │  │ • Read-only     │  │ • INSERT items │ │
│  │ • UPDATE status │  │ • No writes     │  │ • UPDATE items │ │
│  │ • Audit logs    │  │ • All views     │  │ • DELETE items │ │
│  └────────┬────────┘  └────────┬────────┘  └────────┬───────┘ │
└───────────┼────────────────────┼────────────────────┼─────────┘
            │                    │                    │
            │                    │                    │
    ┌───────┴────────┐   ┌───────┴────────┐  ┌──────┴───────┐
    │  Logistics     │   │   Analytics    │  │    Sales     │
    │  Users         │   │   Users        │  │    Users     │
    │  • user1       │   │   • user1      │  │    • user1   │
    │  • user2       │   │   • user2      │  │    • user2   │
    └────────────────┘   └────────────────┘  └──────────────┘
```

---

## Implementation Details

### 1. Logistics Team Access

#### Permissions

✅ **Read Access:**
- `transactions` (all columns)
- `transaction_items` (all columns)
- `items` (for weight information)
- `members` (for customer details)

✅ **Write Access:**
- `transactions.status` (UPDATE only)
- `transactions.updated_at` (UPDATE only)

✅ **Special Features:**
- Custom view: `logistics_order_details`
- Function: `update_transaction_status()` with business rules
- Audit logging for all status changes

#### Use Cases

**Use Case 1: Get Orders for Shipping**
```sql
SELECT
    transaction_id,
    customer_name,
    customer_email,
    total_weight_kg,
    total_items,
    status
FROM logistics_order_details
WHERE status = 'completed'
ORDER BY transaction_date DESC;
```

**Use Case 2: Mark Order as Shipped**
```sql
SELECT update_transaction_status(123, 'completed');
```

**Use Case 3: Weight Analysis for Shipping**
```sql
SELECT
    transaction_id,
    total_weight_kg,
    CASE
        WHEN total_weight_kg < 1 THEN 'Light Package'
        WHEN total_weight_kg < 5 THEN 'Standard Package'
        ELSE 'Heavy Package'
    END AS shipping_category
FROM logistics_order_details
WHERE status = 'completed';
```

#### Business Rules Enforced

1. **Status Transition Rules:**
   - Cannot revert `completed` → `pending`
   - Only valid statuses: pending, completed, cancelled, refunded

2. **Audit Trail:**
   - All status changes logged with timestamp
   - Logs include: who changed, when changed, old/new status

3. **Data Integrity:**
   - Cannot modify transaction amounts
   - Cannot modify customer information
   - Cannot delete transactions

---

### 2. Analytics Team Access

#### Permissions

✅ **Read Access:**
- ALL tables in the database (read-only)
- All custom views
- All future tables (via DEFAULT PRIVILEGES)

❌ **Write Access:**
- NO INSERT, UPDATE, or DELETE permissions
- NO function execution (except read-only functions)

✅ **Special Features:**
- View: `analytics_member_summary`
- View: `analytics_product_performance`
- View: `analytics_daily_sales`

#### Use Cases

**Use Case 1: Customer Lifetime Value Analysis**
```sql
SELECT
    membership_id,
    full_name,
    lifetime_value,
    total_orders,
    customer_status
FROM analytics_member_summary
ORDER BY lifetime_value DESC
LIMIT 10;
```

**Use Case 2: Product Performance Analysis**
```sql
SELECT
    item_name,
    manufacturer_name,
    times_ordered,
    total_revenue,
    unique_customers
FROM analytics_product_performance
ORDER BY total_revenue DESC;
```

**Use Case 3: Sales Trends Over Time**
```sql
SELECT
    TO_CHAR(sale_date, 'YYYY-MM') AS month,
    SUM(daily_revenue) AS monthly_revenue,
    AVG(avg_order_value) AS avg_order_value
FROM analytics_daily_sales
GROUP BY TO_CHAR(sale_date, 'YYYY-MM')
ORDER BY month DESC;
```

**Use Case 4: Customer Segmentation**
```sql
SELECT
    customer_status,
    COUNT(*) AS customer_count,
    AVG(lifetime_value) AS avg_ltv,
    SUM(total_orders) AS total_orders
FROM analytics_member_summary
GROUP BY customer_status;
```

#### Analytical Views Benefits

1. **Pre-aggregated Data:** Faster query performance
2. **Simplified Queries:** Complex joins abstracted away
3. **Consistent Definitions:** Same metrics across all analysts
4. **Security:** Hides sensitive raw data transformations

---

### 3. Sales Team Access

#### Permissions

✅ **Read Access:**
- `items` (all columns)
- `manufacturers` (all columns)

✅ **Write Access:**
- `items`: INSERT, UPDATE, DELETE
- `manufacturers`: INSERT (for new manufacturers)

✅ **Special Features:**
- View: `sales_items_management`
- Function: `add_new_item()`
- Function: `deactivate_item()` (smart delete)

#### Use Cases

**Use Case 1: Add New Product**
```sql
SELECT add_new_item(
    'iPad Pro 12.9"',
    'Apple Inc.',
    1099.00,
    0.682
);
```

**Use Case 2: Update Product Price**
```sql
UPDATE items
SET cost = 899.00,
    updated_at = CURRENT_TIMESTAMP
WHERE item_name = 'iPhone 14 Pro';
```

**Use Case 3: Remove Old Product (Safe Delete)**
```sql
SELECT deactivate_item(15);
```

**Use Case 4: Find Slow-Moving Products**
```sql
SELECT
    item_name,
    manufacturer_name,
    cost,
    has_orders
FROM sales_items_management
WHERE has_orders = FALSE
ORDER BY created_at ASC;
```

#### Smart Delete Logic

The `deactivate_item()` function implements intelligent deletion:

1. **Check Order History:**
   - If item has been ordered → **Soft delete** (mark `is_active = FALSE`)
   - If item never ordered → **Hard delete** (remove from database)

2. **Why This Matters:**
   - Preserves historical transaction data
   - Prevents orphaned foreign keys
   - Allows data integrity for reporting

```sql
-- Example: Item with orders
SELECT deactivate_item(5);
-- Result: Marked as inactive (soft delete)

-- Example: Item never ordered
SELECT deactivate_item(99);
-- Result: Deleted from database (hard delete)
```

---

## Security Features

### 1. Principle of Least Privilege

Each role has **minimum necessary permissions**:
- Logistics: Only what's needed for shipping operations
- Analytics: Read-only for analysis
- Sales: Only items catalog management

### 2. Function-Based Security

Custom functions enforce business rules:
- `update_transaction_status()`: Validates status transitions
- `add_new_item()`: Validates inputs (cost > 0, weight > 0)
- `deactivate_item()`: Prevents data integrity issues

### 3. Audit Logging

All critical operations logged:
```sql
SELECT * FROM transaction_audit_log
WHERE transaction_id = 123
ORDER BY changed_at DESC;
```

Output:
```
transaction_id | old_status | new_status | changed_by       | changed_at
---------------|------------|------------|------------------|-----------
123            | pending    | completed  | logistics_user1  | 2026-06-27 14:30:00
```

### 4. View-Based Security

Custom views limit data exposure:
- Hide sensitive columns
- Pre-filter data
- Aggregate sensitive information

### 5. Public Schema Lockdown

```sql
-- Revoke all default permissions
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;
```

Only explicitly granted roles can access data.

---

## Setup Instructions

### Step 1: Apply RBAC Implementation

```bash
# Connect to database as superuser
docker exec -it ecommerce_db psql -U postgres -d ecommerce_db

# Run RBAC script
\i /sql/01_rbac_implementation.sql
```

### Step 2: Verify Roles

```sql
-- List all roles
\du

-- Check role permissions
\dp transactions
\dp items
```

### Step 3: Test Access

```bash
# Test logistics user
docker exec -it ecommerce_db psql -U logistics_user1 -d ecommerce_db

# Try allowed operation
SELECT * FROM logistics_order_details LIMIT 5;

# Try forbidden operation (should fail)
DELETE FROM items WHERE item_id = 1;
```

### Step 4: Create Additional Users

```sql
-- Create new logistics user
CREATE USER logistics_user3 WITH PASSWORD 'SecurePass123!';
GRANT logistics_role TO logistics_user3;
```

---

## Testing & Validation

### Test 1: Logistics User Permissions

```sql
-- Login as logistics_user1

-- ✅ Should work: Read order details
SELECT * FROM logistics_order_details LIMIT 5;

-- ✅ Should work: Update transaction status
SELECT update_transaction_status(1, 'completed');

-- ❌ Should fail: Delete transaction
DELETE FROM transactions WHERE transaction_id = 1;
-- ERROR: permission denied for table transactions

-- ❌ Should fail: Update item price
UPDATE items SET cost = 100 WHERE item_id = 1;
-- ERROR: permission denied for table items
```

### Test 2: Analytics User Permissions

```sql
-- Login as analytics_user1

-- ✅ Should work: Read all tables
SELECT COUNT(*) FROM members;
SELECT COUNT(*) FROM transactions;

-- ✅ Should work: Use analytics views
SELECT * FROM analytics_member_summary LIMIT 5;

-- ❌ Should fail: Update any data
UPDATE members SET email = 'test@test.com' WHERE membership_id = 'Doe_53058';
-- ERROR: permission denied for table members

-- ❌ Should fail: Delete data
DELETE FROM items WHERE item_id = 1;
-- ERROR: permission denied for table items
```

### Test 3: Sales User Permissions

```sql
-- Login as sales_user1

-- ✅ Should work: Add new item
SELECT add_new_item('New Product', 'Apple Inc.', 99.00, 0.5);

-- ✅ Should work: Update item
UPDATE items SET cost = 79.99 WHERE item_id = 21;

-- ✅ Should work: Deactivate item
SELECT deactivate_item(21);

-- ❌ Should fail: Access transactions
SELECT * FROM transactions;
-- ERROR: permission denied for table transactions

-- ❌ Should fail: Modify members
UPDATE members SET email = 'test@test.com' WHERE membership_id = 'Doe_53058';
-- ERROR: permission denied for table members
```

---

## Benefits of This Design

### 1. **Security** 🔒
- Role-based access prevents unauthorized operations
- Audit trail for accountability
- Function-based security enforces business rules

### 2. **Data Integrity** ✅
- Smart delete prevents orphaned records
- Status transition rules prevent invalid states
- Check constraints enforce data quality

### 3. **Operational Efficiency** ⚡
- Custom views simplify complex queries
- Pre-aggregated analytics views improve performance
- Teams can work independently without conflicts

### 4. **Compliance** 📋
- Audit logs for regulatory requirements
- Read-only access for analytics (prevents accidental modifications)
- Separation of duties (SOD)

### 5. **Scalability** 📈
- Easy to add new users (just grant role)
- Easy to add new roles (copy existing pattern)
- Views abstract underlying schema changes

---

## Migration from Existing Setup

### Step 1: Backup Current Database

```bash
docker exec ecommerce_db pg_dump -U ecommerce_user ecommerce_db > backup.sql
```

### Step 2: Create Roles (Non-Disruptive)

```bash
# Apply RBAC without affecting existing users
docker exec -it ecommerce_db psql -U ecommerce_user -d ecommerce_db -f /sql/01_rbac_implementation.sql
```

### Step 3: Migrate Existing Users

```sql
-- Grant appropriate roles to existing users
GRANT logistics_role TO existing_logistics_user;
GRANT analytics_role TO existing_analytics_user;
GRANT sales_role TO existing_sales_user;
```

### Step 4: Test Before Revoking Old Permissions

```sql
-- Test new access patterns
-- Verify all team operations work
-- Then revoke old broad permissions
```

---

## Maintenance & Operations

### Adding New User

```sql
-- 1. Create user
CREATE USER new_user WITH PASSWORD 'SecurePassword123!';

-- 2. Grant appropriate role
GRANT analytics_role TO new_user;

-- 3. Test access
\c ecommerce_db new_user
SELECT * FROM analytics_member_summary LIMIT 5;
```

### Removing User Access

```sql
-- 1. Revoke role
REVOKE analytics_role FROM old_user;

-- 2. Optional: Drop user
DROP USER old_user;
```

### Auditing Access

```sql
-- Check who can access what
SELECT
    grantee,
    table_name,
    privilege_type
FROM information_schema.role_table_grants
WHERE table_schema = 'public'
ORDER BY grantee, table_name;
```

### Reviewing Audit Logs

```sql
-- Recent status changes
SELECT
    t.transaction_id,
    m.first_name || ' ' || m.last_name AS customer,
    al.old_status,
    al.new_status,
    al.changed_by,
    al.changed_at
FROM transaction_audit_log al
    JOIN transactions t ON al.transaction_id = t.transaction_id
    JOIN members m ON t.membership_id = m.membership_id
ORDER BY al.changed_at DESC
LIMIT 50;
```

---

## Best Practices

### 1. Password Management
- ✅ Use strong passwords (min 12 characters, mixed case, numbers, symbols)
- ✅ Rotate passwords quarterly
- ✅ Use environment variables, not hardcoded passwords
- ✅ Consider using database authentication via external identity providers

### 2. Role Management
- ✅ Create roles for functions, not individuals
- ✅ Grant roles to users, not direct permissions
- ✅ Regularly review and audit role assignments
- ✅ Follow principle of least privilege

### 3. Monitoring
- ✅ Set up alerts for failed login attempts
- ✅ Monitor unusual query patterns
- ✅ Review audit logs weekly
- ✅ Track privilege escalation attempts

### 4. Documentation
- ✅ Document all role definitions
- ✅ Maintain user-to-role mapping
- ✅ Document business justification for permissions
- ✅ Keep runbooks for common operations

---

## Troubleshooting

### Issue: User Can't Access Table

```sql
-- Check user's roles
SELECT * FROM pg_roles WHERE rolname = 'username';

-- Check role permissions
\dp table_name
```

### Issue: Function Returns Permission Denied

```sql
-- Check function ownership and SECURITY DEFINER
\df+ function_name

-- Grant execute permission
GRANT EXECUTE ON FUNCTION function_name TO role_name;
```

### Issue: View Returns No Data

```sql
-- Check underlying table permissions
\dp underlying_table

-- Grant SELECT on underlying tables
GRANT SELECT ON underlying_table TO role_name;
```

---

## Summary

This RBAC implementation provides:

✅ **Logistics Team**: Safe access to order details and status updates  
✅ **Analytics Team**: Complete read-only access for analysis  
✅ **Sales Team**: Full control over items catalog  
✅ **Security**: Function-based rules, audit logging, view-based filtering  
✅ **Maintainability**: Easy to add users, roles, and permissions  
✅ **Compliance**: Audit trails, separation of duties, least privilege  

**Files Delivered:**
- `01_rbac_implementation.sql` - Complete RBAC setup
- `02_team_usage_examples.sql` - Example queries for each team
- `DESIGN1_DOCUMENTATION.md` - This comprehensive guide

---

**Implementation Status**: ✅ Ready for Production  
**Version**: 1.0.0  
**Last Updated**: 2026-06-27
