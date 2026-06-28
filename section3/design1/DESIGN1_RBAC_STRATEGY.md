# Design 1: Database Access Strategy - Role-Based Access Control

## Overview

This document describes the role-based access control (RBAC) strategy implemented for the ecommerce database to support three different teams with distinct permission requirements.

## Team Requirements

### Logistics Team
- **Needs**: View sales details (especially weight of items) and update transaction completion status
- **Access Level**: Read-only on most tables, limited update on transactions

### Analytics Team
- **Needs**: Perform analysis on sales and membership data
- **Access Level**: Read-only access to all tables (no updates allowed)

### Sales Team
- **Needs**: Add new items and remove old items from the product catalog
- **Access Level**: Full CRUD on items and manufacturers tables

## Database Schema

The database consists of 5 tables:

1. **members** - Customer information (599 records)
2. **manufacturers** - Product manufacturers
3. **items** - Product catalog (with `weight_kg` and `is_active` fields)
4. **transactions** - Order records (with `status` and `total_weight_kg` fields)
5. **transaction_items** - Line items (with `total_weight_kg` per item)

## Implemented Solution

### Three PostgreSQL Roles

#### 1. `logistics_role`
**Purpose**: View sales/weight data and mark transactions as completed

**Permissions**:
- `SELECT` on: `members`, `items`, `transactions`, `transaction_items`
- `UPDATE (status, updated_at)` on: `transactions` (column-level grant)

**Use Cases**:
- Query total weight of orders: `SELECT transaction_id, total_weight_kg FROM transactions;`
- View item weights: `SELECT item_name, weight_kg FROM items;`
- Mark transaction as completed: `UPDATE transactions SET status='completed' WHERE transaction_id=123;`

#### 2. `analytics_role`
**Purpose**: Read-only access for analysis and reporting

**Permissions**:
- `SELECT` on: `members`, `manufacturers`, `items`, `transactions`, `transaction_items`
- **NO** `INSERT`, `UPDATE`, or `DELETE` permissions

**Use Cases**:
- Member analysis: `SELECT COUNT(*) FROM members;`
- Sales analysis: `SELECT SUM(total_amount) FROM transactions;`
- Product analysis: `SELECT manufacturer_name, COUNT(*) FROM items GROUP BY manufacturer_name;`

#### 3. `sales_role`
**Purpose**: Manage product catalog

**Permissions**:
- `SELECT` on: ALL tables (to view relationships)
- `INSERT` on: `items`, `manufacturers`
- `UPDATE` on: `items`
- `DELETE` on: `items`
- `USAGE, SELECT` on: sequences for auto-increment IDs

**Use Cases**:
- Add new product: `INSERT INTO items (...) VALUES (...);`
- Soft delete product: `UPDATE items SET is_active=false WHERE item_id=123;`
- Hard delete product: `DELETE FROM items WHERE item_id=123;`
- Add manufacturer: `INSERT INTO manufacturers (manufacturer_name) VALUES ('New Brand');`

### User Accounts

Three example users are created, one per role:

| User | Password | Role | Connection String |
|------|----------|------|-------------------|
| `logistics_user` | `logistics_pass_2026` | logistics_role | `postgresql://logistics_user:logistics_pass_2026@localhost:5432/ecommerce_db` |
| `analytics_user` | `analytics_pass_2026` | analytics_role | `postgresql://analytics_user:analytics_pass_2026@localhost:5432/ecommerce_db` |
| `sales_user` | `sales_pass_2026` | sales_role | `postgresql://sales_user:sales_pass_2026@localhost:5432/ecommerce_db` |

**Note**: In production, use stronger passwords and consider external authentication (LDAP, OAuth).

## Implementation Files

| File | Purpose |
|------|---------|
| `sql/04_create_roles.sql` | Creates three roles and grants permissions |
| `sql/05_create_users.sql` | Creates user accounts and assigns roles |
| `sql/06_test_permissions.sql` | Automated test script to verify permissions |
| `dockerfile` | Updated to copy all SQL files for initialization |

## Security Best Practices

1. **Principle of Least Privilege**: Each role has only the minimum permissions needed
2. **Column-Level Grants**: Logistics can only update `status` column, not financial data
3. **No Superuser Rights**: All roles have `NOSUPERUSER NOCREATEDB NOCREATEROLE`
4. **Sequence Permissions**: Sales role granted access to ID sequences for inserts
5. **Soft Delete Pattern**: `items.is_active` flag preserves referential integrity
6. **Separation of Duties**: No role can modify both product catalog AND transaction history

## Testing & Verification

### Setup
```bash
cd database
docker-compose down -v
docker-compose up -d --build
```

### Verify Roles Created
```bash
docker-compose exec postgres psql -U user -d ecommerce_db -c "\du"
```

Expected output should show:
- logistics_role
- analytics_role  
- sales_role
- logistics_user
- analytics_user
- sales_user

### Test Logistics Permissions
```bash
# Should succeed: Read weight data
docker-compose exec postgres psql -U logistics_user -d ecommerce_db \
  -c "SELECT transaction_id, total_weight_kg FROM transactions LIMIT 5;"

# Should succeed: Update transaction status
docker-compose exec postgres psql -U logistics_user -d ecommerce_db \
  -c "UPDATE transactions SET status='completed' WHERE transaction_id=1;"

# Should FAIL: Cannot update amounts
docker-compose exec postgres psql -U logistics_user -d ecommerce_db \
  -c "UPDATE transactions SET total_amount=0.01 WHERE transaction_id=1;"
```

### Test Analytics Permissions
```bash
# Should succeed: Read any table
docker-compose exec postgres psql -U analytics_user -d ecommerce_db \
  -c "SELECT COUNT(*) FROM members;"

# Should FAIL: Cannot update
docker-compose exec postgres psql -U analytics_user -d ecommerce_db \
  -c "UPDATE members SET email='test@example.com' WHERE membership_id='M001';"
```

### Test Sales Permissions
```bash
# Should succeed: Insert new item
docker-compose exec postgres psql -U sales_user -d ecommerce_db \
  -c "INSERT INTO items (item_name, manufacturer_id, cost, weight_kg) VALUES ('New Product', 1, 19.99, 0.3);"

# Should succeed: Soft delete item
docker-compose exec postgres psql -U sales_user -d ecommerce_db \
  -c "UPDATE items SET is_active=false WHERE item_name='New Product';"

# Should FAIL: Cannot modify transactions
docker-compose exec postgres psql -U sales_user -d ecommerce_db \
  -c "UPDATE transactions SET total_amount=0.01 WHERE transaction_id=1;"
```

### Run Automated Test Suite
```bash
docker-compose exec postgres psql -U user -d ecommerce_db \
  -f /docker-entrypoint-initdb.d/06_test_permissions.sql
```

This will run all permission tests and clearly indicate which operations should succeed (✓) and which should fail (✗).

## Application Integration Examples

### Python Example
```python
import psycopg2

# Logistics team connection
logistics_conn = psycopg2.connect(
    host="localhost",
    port=5432,
    database="ecommerce_db",
    user="logistics_user",
    password="logistics_pass_2026"
)

# Query weight data
with logistics_conn.cursor() as cur:
    cur.execute("SELECT transaction_id, total_weight_kg FROM transactions WHERE status='pending'")
    pending_orders = cur.fetchall()

# Update transaction status
with logistics_conn.cursor() as cur:
    cur.execute("UPDATE transactions SET status='completed' WHERE transaction_id=%s", (123,))
    logistics_conn.commit()
```

### Node.js Example
```javascript
const { Pool } = require('pg');

// Analytics team connection
const analyticsPool = new Pool({
  host: 'localhost',
  port: 5432,
  database: 'ecommerce_db',
  user: 'analytics_user',
  password: 'analytics_pass_2026'
});

// Run sales analysis
const result = await analyticsPool.query(`
  SELECT 
    DATE_TRUNC('month', transaction_date) as month,
    SUM(total_amount) as monthly_revenue
  FROM transactions
  GROUP BY month
  ORDER BY month DESC
`);
```

## Permission Matrix

| Table | Logistics | Analytics | Sales |
|-------|-----------|-----------|-------|
| **members** | SELECT | SELECT | - |
| **manufacturers** | - | SELECT | SELECT, INSERT |
| **items** | SELECT | SELECT | SELECT, INSERT, UPDATE, DELETE |
| **transactions** | SELECT, UPDATE(status) | SELECT | SELECT |
| **transaction_items** | SELECT | SELECT | SELECT |

## Troubleshooting

### Issue: "permission denied for table X"
**Solution**: Verify the user is connecting with correct credentials and the role has been granted proper permissions.

### Issue: Roles not created after docker-compose up
**Solution**: The database was already initialized. Run `docker-compose down -v` to remove the volume, then `docker-compose up -d --build`.

### Issue: Cannot update certain columns as logistics_user
**Expected**: Logistics can only update `status` and `updated_at` columns on transactions table. Other columns are protected.

### Issue: Sales user cannot delete item due to foreign key constraint
**Solution**: Use soft delete instead: `UPDATE items SET is_active=false WHERE item_id=X;` This preserves transaction history.

## Future Enhancements

1. **Row-Level Security (RLS)**: Implement if teams need to see only specific regions or departments
2. **Audit Logging**: Add triggers to track all UPDATE/DELETE operations
3. **Read Replicas**: Point analytics team to read replica to reduce load on primary database
4. **Connection Pooling**: Use PgBouncer with per-role connection pools
5. **External Auth**: Integrate with LDAP/Active Directory instead of database passwords
6. **IP Whitelisting**: Restrict connections by IP address per role
7. **Connection Limits**: Add `CONNECTION LIMIT` per role to prevent resource exhaustion

## Compliance & Security Notes

- All roles follow the **principle of least privilege**
- **Column-level grants** prevent unauthorized financial data modification
- **Soft delete pattern** maintains data lineage for audit purposes
- **No cascading admin rights** - roles cannot create other roles or databases
- Passwords shown are examples only - use strong passwords in production
- Consider **encrypting passwords** in connection strings using environment variables
- Implement **connection encryption** (SSL/TLS) for production deployments

---

**Author**: Database Access Strategy - Section 3 Design 1  
**Date**: June 2026  
**Version**: 1.0
