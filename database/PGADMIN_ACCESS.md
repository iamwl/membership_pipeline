# pgAdmin Access Guide

## Starting the Services

```bash
cd /Users/weiling.hu/membership_pipeline/database
docker-compose up -d
```

This starts both PostgreSQL and pgAdmin.

## Accessing pgAdmin

### Step 1: Open Browser
Navigate to: **http://localhost:5050**

### Step 2: Login
- **Email**: `admin@ecommerce.com`
- **Password**: `admin`

### Step 3: Add Server Connection

Once logged in, you need to register the PostgreSQL server:

1. **Right-click** on "Servers" in the left panel
2. Click **"Register" → "Server..."**

#### General Tab
- **Name**: `E-Commerce DB` (or any name you prefer)

#### Connection Tab
- **Host name/address**: `postgres` (this is the Docker service name)
- **Port**: `5432`
- **Maintenance database**: `ecommerce_db`
- **Username**: `ecommerce_user`
- **Password**: `ecommerce_pass`
- ☑️ Check **"Save password"**

3. Click **"Save"**

### Step 4: Browse the Database

Navigate in the left panel:
```
Servers
  └── E-Commerce DB
      └── Databases
          └── ecommerce_db
              └── Schemas
                  └── public
                      └── Tables
                          ├── members
                          ├── manufacturers
                          ├── items
                          ├── transactions
                          └── transaction_items
```

## Running Queries

### Method 1: Query Tool
1. Right-click on **ecommerce_db**
2. Select **"Query Tool"**
3. Type your SQL:
   ```sql
   SELECT COUNT(*) FROM members;
   SELECT * FROM members LIMIT 10;
   ```
4. Click the **▶️ Execute** button (or press F5)

### Method 2: View Data
1. Navigate to a table (e.g., `Tables → members`)
2. Right-click on the table
3. Select **"View/Edit Data" → "All Rows"**

## Useful Queries

```sql
-- Count all members
SELECT COUNT(*) FROM members;

-- View first 10 members
SELECT * FROM members LIMIT 10;

-- Members by email domain
SELECT 
    SUBSTRING(email FROM '@(.*)$') as domain,
    COUNT(*) as count
FROM members
GROUP BY domain
ORDER BY count DESC;

-- Member age distribution
SELECT 
    EXTRACT(YEAR FROM AGE(date_of_birth)) as age,
    COUNT(*) as count
FROM members
GROUP BY age
ORDER BY age;

-- Recent members
SELECT * 
FROM members 
ORDER BY created_at DESC 
LIMIT 10;
```

## Stopping pgAdmin

```bash
# Stop all services
docker-compose down

# Or stop just pgAdmin
docker stop ecommerce_pgadmin
```

## Troubleshooting

### Can't Access localhost:5050

**Check if pgAdmin is running:**
```bash
docker ps | grep pgadmin
```

**Check logs:**
```bash
docker logs ecommerce_pgadmin
```

**Restart pgAdmin:**
```bash
docker-compose restart pgadmin
```

### Can't Connect to PostgreSQL from pgAdmin

**Error**: "could not connect to server"

**Solution**: Make sure you used `postgres` as the hostname, not `localhost`
- In Docker networks, containers communicate using service names
- The PostgreSQL service is named `postgres` in docker-compose.yml

### Port 5050 Already in Use

**Solution**: Change the port in docker-compose.yml:
```yaml
ports:
  - "5051:80"  # Use 5051 instead
```

Then access at: http://localhost:5051

## Quick Reference

| Item | Value |
|------|-------|
| pgAdmin URL | http://localhost:5050 |
| pgAdmin Email | admin@ecommerce.com |
| pgAdmin Password | admin |
| Database Host | postgres |
| Database Port | 5432 |
| Database Name | ecommerce_db |
| Database User | ecommerce_user |
| Database Password | ecommerce_pass |
