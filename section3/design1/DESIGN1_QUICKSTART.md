# Design 1 - Quick Start Guide

## What Was Implemented

A role-based access control (RBAC) system with three roles:

1. **logistics_role** - View sales/weight data + update transaction status
2. **analytics_role** - Read-only access for analysis
3. **sales_role** - Manage product catalog (add/update/delete items)

## Quick Deploy

### Step 1: Navigate to database directory
```bash
cd /Users/weiling.hu/Documents/Siteswitching/test/DE2TechAssessment/database
```

### Step 2: Rebuild database from scratch
```bash
docker-compose down -v
docker-compose up -d --build
```

**Important**: The `-v` flag removes the existing database volume, forcing a fresh initialization with all new roles and permissions.

### Step 3: Wait for database to be ready (takes ~10-15 seconds)
```bash
docker-compose logs -f postgres
```
Look for: `database system is ready to accept connections`

Press `Ctrl+C` to exit logs.

## Quick Test

### Verify roles were created
```bash
docker-compose exec postgres psql -U user -d ecommerce_db -c "\du"
```

**Expected output**: Should list 6 users/roles:
- user (admin)
- logistics_role
- analytics_role
- sales_role
- logistics_user
- analytics_user
- sales_user

### Test Logistics Permissions
```bash
# Read weight data (should work)
docker-compose exec postgres psql -U logistics_user -d ecommerce_db \
  -c "SELECT transaction_id, total_weight_kg, status FROM transactions LIMIT 3;"

# Update status (should work)
docker-compose exec postgres psql -U logistics_user -d ecommerce_db \
  -c "UPDATE transactions SET status='completed' WHERE transaction_id=1;"

# Try to update amount (should FAIL - permission denied)
docker-compose exec postgres psql -U logistics_user -d ecommerce_db \
  -c "UPDATE transactions SET total_amount=0.01 WHERE transaction_id=1;"
```

### Test Analytics Permissions
```bash
# Read data (should work)
docker-compose exec postgres psql -U analytics_user -d ecommerce_db \
  -c "SELECT COUNT(*) FROM members;"

# Try to update (should FAIL - permission denied)
docker-compose exec postgres psql -U analytics_user -d ecommerce_db \
  -c "UPDATE members SET email='test@test.com' WHERE membership_id='M001';"
```

### Test Sales Permissions
```bash
# Add new item (should work)
docker-compose exec postgres psql -U sales_user -d ecommerce_db \
  -c "INSERT INTO items (item_name, manufacturer_id, cost, weight_kg) VALUES ('Test Item', 1, 9.99, 0.1);"

# Soft delete item (should work)
docker-compose exec postgres psql -U sales_user -d ecommerce_db \
  -c "UPDATE items SET is_active=false WHERE item_name='Test Item';"

# Try to modify transactions (should FAIL - permission denied)
docker-compose exec postgres psql -U sales_user -d ecommerce_db \
  -c "UPDATE transactions SET total_amount=0.01 WHERE transaction_id=1;"
```

### Run Full Automated Test Suite
```bash
docker-compose exec postgres psql -U user -d ecommerce_db \
  -f /docker-entrypoint-initdb.d/06_test_permissions.sql
```

This runs 18 tests across all three roles and clearly shows which operations succeed (✓) and which fail as expected (✗).

## Connection Information

| Team | Username | Password | Connection String |
|------|----------|----------|-------------------|
| Logistics | `logistics_user` | `logistics_pass_2026` | `postgresql://logistics_user:logistics_pass_2026@localhost:5432/ecommerce_db` |
| Analytics | `analytics_user` | `analytics_pass_2026` | `postgresql://analytics_user:analytics_pass_2026@localhost:5432/ecommerce_db` |
| Sales | `sales_user` | `sales_pass_2026` | `postgresql://sales_user:sales_pass_2026@localhost:5432/ecommerce_db` |

## Files Created

```
database/
├── sql/
│   ├── 04_create_roles.sql          ← Creates 3 roles with permissions
│   ├── 05_create_users.sql          ← Creates 3 user accounts
│   └── 06_test_permissions.sql      ← Automated test script
├── dockerfile                        ← Updated to include new SQL files
├── DESIGN1_RBAC_STRATEGY.md         ← Full documentation
├── DESIGN1_ACCESS_DIAGRAM.txt       ← Visual access diagram
└── DESIGN1_QUICKSTART.md            ← This file
```

## Troubleshooting

### Problem: "role does not exist"
**Solution**: Database wasn't rebuilt. Run `docker-compose down -v` then `docker-compose up -d --build`

### Problem: "permission denied for table"
**Expected behavior** if you're testing with the wrong user or trying an unauthorized operation. Check the permission matrix in DESIGN1_ACCESS_DIAGRAM.txt.

### Problem: "relation does not exist"
**Solution**: Tables weren't created. Check if all SQL files 01-06 are present and the database initialized properly. Look at logs: `docker-compose logs postgres`

### Problem: Members table is empty
**Solution**: This is the original issue - `03_load_members.sql` didn't run. The `-v` flag in `docker-compose down -v` is critical to force re-initialization.

## What Each Team Can Do

### Logistics Team ✅
- View all transaction details including weights
- View customer information
- View item catalog
- **Update** transaction status (mark as completed/pending/etc)

### Logistics Team ❌
- Cannot modify prices, amounts, or weights
- Cannot delete any records
- Cannot add new transactions

### Analytics Team ✅
- View ALL data across all tables
- Run complex queries and joins
- Generate reports and statistics

### Analytics Team ❌
- Cannot insert, update, or delete ANY data
- Completely read-only

### Sales Team ✅
- View all product and manufacturer data
- **Add** new items and manufacturers
- **Update** item details (price, weight, name)
- **Soft delete** items (set is_active=false)
- **Hard delete** items (if not referenced in transactions)

### Sales Team ❌
- Cannot modify customer data (members table)
- Cannot modify transaction data
- Cannot change transaction line items

## Next Steps

1. **Test in application code**: Use the connection strings to connect from your app
2. **Review logs**: Check `docker-compose logs postgres` for any permission errors
3. **Customize passwords**: Update `05_create_users.sql` with stronger passwords
4. **Add more users**: Create additional users per team as needed
5. **Monitor access**: Consider adding audit logging for sensitive operations

## Support Documentation

- **Full Strategy**: See `DESIGN1_RBAC_STRATEGY.md`
- **Visual Diagram**: See `DESIGN1_ACCESS_DIAGRAM.txt`
- **SQL Scripts**: See `sql/04_create_roles.sql`, `sql/05_create_users.sql`, `sql/06_test_permissions.sql`

---

**For questions or issues**: Review the full documentation in DESIGN1_RBAC_STRATEGY.md
