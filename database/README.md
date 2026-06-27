# E-Commerce Database

## Overview

This is a PostgreSQL database designed for an e-commerce platform that handles membership management, product catalog, and sales transactions. The database is containerized using Docker for easy deployment and includes sample data for testing.

## Features

- ✅ **Normalized Schema**: Third Normal Form (3NF) design
- ✅ **Entity-Relationship Diagram**: Comprehensive ERD documentation
- ✅ **Docker Support**: Easy setup with Docker and Docker Compose
- ✅ **Sample Data**: Pre-loaded with test data
- ✅ **Analytics Queries**: Pre-written SQL for common business questions
- ✅ **Referential Integrity**: Foreign key constraints enforced
- ✅ **Performance Indexes**: Optimized for common query patterns
- ✅ **Optional pgAdmin**: Web-based database management UI

## Architecture

### Database Schema

The database consists of 5 main tables:

1. **members** - Stores approved membership applications
2. **manufacturers** - Product manufacturers
3. **items** - Product catalog
4. **transactions** - Transaction headers (orders)
5. **transaction_items** - Transaction line items (order details)

See [ERD.md](ERD.md) for detailed entity-relationship diagrams.

## Prerequisites

- Docker installed (version 20.10 or higher)
- Docker Compose installed (version 2.0 or higher)

## Quick Start

### Option 1: Using Docker Compose (Recommended)

```bash
cd ~/membership_pipeline/database

# Start the database (and optionally pgAdmin)
docker-compose up -d

# Check if containers are running
docker-compose ps

# View logs
docker-compose logs -f postgres
```

**Services:**
- PostgreSQL: `localhost:5432`
- pgAdmin (optional): `http://localhost:5050`

**Default Credentials:**
- **Database**: `ecommerce_db`
- **Username**: `ecommerce_user`
- **Password**: `ecommerce_pass`
- **pgAdmin Email**: `admin@ecommerce.com`
- **pgAdmin Password**: `admin`

### Option 2: Using Docker Build

```bash
cd ~/membership_pipeline/database

# Build the Docker image
docker build -t ecommerce-db .

# Run the container
docker run -d \
  --name ecommerce_db \
  -p 5432:5432 \
  -e POSTGRES_DB=ecommerce_db \
  -e POSTGRES_USER=ecommerce_user \
  -e POSTGRES_PASSWORD=ecommerce_pass \
  ecommerce-db

# Check if running
docker ps | grep ecommerce_db
```

### Option 3: Manual PostgreSQL Setup

If you have PostgreSQL installed locally:

```bash
# Create database
createdb ecommerce_db

# Run DDL scripts
psql -d ecommerce_db -f sql/01_create_tables.sql

# Load sample data (optional)
psql -d ecommerce_db -f sql/03_sample_data.sql
```

## Database Connection

### Connection String

```
postgresql://ecommerce_user:ecommerce_pass@localhost:5432/ecommerce_db
```

### Using psql CLI

```bash
# Connect to the database
docker exec -it ecommerce_db psql -U ecommerce_user -d ecommerce_db

# Or if using Docker Compose
docker-compose exec postgres psql -U ecommerce_user -d ecommerce_db
```

### Using Python (psycopg2)

```python
import psycopg2

conn = psycopg2.connect(
    host="localhost",
    port=5432,
    database="ecommerce_db",
    user="ecommerce_user",
    password="ecommerce_pass"
)

cursor = conn.cursor()
cursor.execute("SELECT COUNT(*) FROM members;")
print(cursor.fetchone())
```

### Using Python (SQLAlchemy)

```python
from sqlalchemy import create_engine

engine = create_engine('postgresql://ecommerce_user:ecommerce_pass@localhost:5432/ecommerce_db')

with engine.connect() as conn:
    result = conn.execute("SELECT COUNT(*) FROM members;")
    print(result.fetchone())
```

## Verify Installation

```bash
# Check if database is ready
docker exec ecommerce_db pg_isready -U ecommerce_user -d ecommerce_db

# List all tables
docker exec -it ecommerce_db psql -U ecommerce_user -d ecommerce_db -c "\dt"

# Count records in each table
docker exec -it ecommerce_db psql -U ecommerce_user -d ecommerce_db -c "
SELECT 'members' AS table_name, COUNT(*) FROM members
UNION ALL SELECT 'manufacturers', COUNT(*) FROM manufacturers
UNION ALL SELECT 'items', COUNT(*) FROM items
UNION ALL SELECT 'transactions', COUNT(*) FROM transactions
UNION ALL SELECT 'transaction_items', COUNT(*) FROM transaction_items;
"
```

Expected output:
```
    table_name      | count
--------------------+-------
 members            |    10
 manufacturers      |    10
 items              |    20
 transactions       |    15
 transaction_items  |    44
```

## Analytics Queries

The database includes pre-written analytics queries in `sql/02_analytics_queries.sql`.

### Query 1: Top 10 Members by Spending

```bash
docker exec -it ecommerce_db psql -U ecommerce_user -d ecommerce_db -c "
SELECT
    m.membership_id,
    m.first_name || ' ' || m.last_name AS full_name,
    COUNT(DISTINCT t.transaction_id) AS total_transactions,
    SUM(t.total_amount) AS total_spending
FROM
    members m
    INNER JOIN transactions t ON m.membership_id = t.membership_id
WHERE
    t.status = 'completed'
GROUP BY
    m.membership_id, m.first_name, m.last_name
ORDER BY
    total_spending DESC
LIMIT 10;
"
```

### Query 2: Top 3 Most Frequently Bought Items

```bash
docker exec -it ecommerce_db psql -U ecommerce_user -d ecommerce_db -c "
SELECT
    i.item_name,
    m.manufacturer_name,
    COUNT(DISTINCT ti.transaction_id) AS times_purchased,
    SUM(ti.quantity) AS total_quantity_sold
FROM
    items i
    INNER JOIN transaction_items ti ON i.item_id = ti.item_id
    INNER JOIN transactions t ON ti.transaction_id = t.transaction_id
    INNER JOIN manufacturers m ON i.manufacturer_id = m.manufacturer_id
WHERE
    t.status = 'completed'
GROUP BY
    i.item_id, i.item_name, m.manufacturer_name
ORDER BY
    times_purchased DESC
LIMIT 3;
"
```

### Run All Analytics Queries

```bash
docker exec -it ecommerce_db psql -U ecommerce_user -d ecommerce_db -f /sql/02_analytics_queries.sql
```

## Database Schema

### Table: members

Stores approved membership applications from Section 1.

| Column | Type | Description |
|--------|------|-------------|
| membership_id | VARCHAR(100) | Primary key, format: `<lastname>_<hash>` |
| first_name | VARCHAR(100) | Member's first name |
| last_name | VARCHAR(100) | Member's last name |
| email | VARCHAR(255) | Unique email address |
| mobile | VARCHAR(20) | Contact number (8 digits) |
| date_of_birth | DATE | Birth date |
| created_at | TIMESTAMP | Account creation timestamp |
| updated_at | TIMESTAMP | Last update timestamp |

### Table: manufacturers

Stores manufacturer information.

| Column | Type | Description |
|--------|------|-------------|
| manufacturer_id | SERIAL | Primary key (auto-increment) |
| manufacturer_name | VARCHAR(255) | Unique manufacturer name |
| created_at | TIMESTAMP | Record creation timestamp |

### Table: items

Stores items available for sale.

| Column | Type | Description |
|--------|------|-------------|
| item_id | SERIAL | Primary key (auto-increment) |
| item_name | VARCHAR(255) | Product name |
| manufacturer_id | INTEGER | Foreign key to manufacturers |
| cost | DECIMAL(10,2) | Current item price |
| weight_kg | DECIMAL(10,3) | Item weight in kilograms |
| is_active | BOOLEAN | Whether item is currently available |
| created_at | TIMESTAMP | Record creation timestamp |
| updated_at | TIMESTAMP | Last update timestamp |

### Table: transactions

Stores transaction headers (order summaries).

| Column | Type | Description |
|--------|------|-------------|
| transaction_id | SERIAL | Primary key (auto-increment) |
| membership_id | VARCHAR(100) | Foreign key to members |
| transaction_date | TIMESTAMP | Purchase timestamp |
| total_amount | DECIMAL(12,2) | Total transaction amount |
| total_weight_kg | DECIMAL(12,3) | Total weight of all items |
| total_items | INTEGER | Number of items purchased |
| status | VARCHAR(20) | Transaction status |
| created_at | TIMESTAMP | Record creation timestamp |
| updated_at | TIMESTAMP | Last update timestamp |

**Status values**: `pending`, `completed`, `cancelled`, `refunded`

### Table: transaction_items

Stores individual items within transactions (line items).

| Column | Type | Description |
|--------|------|-------------|
| transaction_item_id | SERIAL | Primary key (auto-increment) |
| transaction_id | INTEGER | Foreign key to transactions |
| item_id | INTEGER | Foreign key to items |
| quantity | INTEGER | Quantity purchased |
| unit_price | DECIMAL(10,2) | Price per unit at time of purchase |
| total_price | DECIMAL(12,2) | quantity × unit_price |
| total_weight_kg | DECIMAL(12,3) | quantity × item weight |
| created_at | TIMESTAMP | Record creation timestamp |

## Data Management

### Backup Database

```bash
# Backup all data
docker exec ecommerce_db pg_dump -U ecommerce_user ecommerce_db > backup.sql

# Backup schema only
docker exec ecommerce_db pg_dump -U ecommerce_user -s ecommerce_db > schema.sql
```

### Restore Database

```bash
# Restore from backup
docker exec -i ecommerce_db psql -U ecommerce_user -d ecommerce_db < backup.sql
```

### Reset Database

```bash
# Stop containers
docker-compose down -v

# Restart (will reinitialize database)
docker-compose up -d
```

## Integration with Membership Pipeline

### Loading Successful Applications

To load successful membership applications from Section 1 into the database:

```python
import psycopg2
import pandas as pd

# Read successful applications
df = pd.read_csv('data/output/successful/successful_YYYYMMDD_HHMM.csv')

# Connect to database
conn = psycopg2.connect(
    host="localhost",
    database="ecommerce_db",
    user="ecommerce_user",
    password="ecommerce_pass"
)

cursor = conn.cursor()

# Insert each member
for _, row in df.iterrows():
    cursor.execute("""
        INSERT INTO members (membership_id, first_name, last_name, email, mobile, date_of_birth)
        VALUES (%s, %s, %s, %s, %s, TO_DATE(%s, 'YYYYMMDD'))
        ON CONFLICT (membership_id) DO NOTHING;
    """, (row['membership_id'], row['first_name'], row['last_name'],
          row['email'], row['mobile'], row['date_of_birth']))

conn.commit()
cursor.close()
conn.close()
```

## Monitoring and Maintenance

### View Active Connections

```sql
SELECT * FROM pg_stat_activity WHERE datname = 'ecommerce_db';
```

### Database Size

```sql
SELECT pg_size_pretty(pg_database_size('ecommerce_db'));
```

### Table Sizes

```sql
SELECT
    tablename,
    pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) AS size
FROM pg_tables
WHERE schemaname = 'public'
ORDER BY pg_total_relation_size(schemaname||'.'||tablename) DESC;
```

### Query Performance

```sql
-- Enable query timing
\timing on

-- Analyze query plan
EXPLAIN ANALYZE
SELECT * FROM transactions WHERE membership_id = 'Doe_53058';
```

## Troubleshooting

### Container won't start

```bash
# Check logs
docker-compose logs postgres

# Check if port 5432 is already in use
lsof -i :5432

# Kill existing process or change port in docker-compose.yml
```

### Can't connect to database

```bash
# Check if container is running
docker ps | grep ecommerce_db

# Check database is ready
docker exec ecommerce_db pg_isready

# Test connection
docker exec -it ecommerce_db psql -U ecommerce_user -d ecommerce_db -c "SELECT 1;"
```

### Permission denied errors

```bash
# Check volume permissions
docker-compose down -v
docker volume rm database_postgres_data
docker-compose up -d
```

## Using pgAdmin (Web UI)

1. Open browser: `http://localhost:5050`
2. Login with:
   - Email: `admin@ecommerce.com`
   - Password: `admin`
3. Add server:
   - Name: `E-Commerce DB`
   - Host: `postgres` (container name)
   - Port: `5432`
   - Username: `ecommerce_user`
   - Password: `ecommerce_pass`

## Production Considerations

### Security

- ✅ Change default passwords
- ✅ Use environment variables or secrets management
- ✅ Enable SSL/TLS connections
- ✅ Restrict network access
- ✅ Regular security patches

### Performance

- ✅ Add appropriate indexes
- ✅ Partition large tables (e.g., transactions by date)
- ✅ Use connection pooling
- ✅ Set up read replicas
- ✅ Monitor slow queries

### Backup Strategy

- Daily full backups
- Continuous WAL archiving
- Point-in-time recovery capability
- Offsite backup storage

## File Structure

```
database/
├── Dockerfile                  # Docker image definition
├── docker-compose.yml          # Docker Compose configuration
├── README.md                   # This file
├── ERD.md                      # Entity-Relationship Diagrams
└── sql/
    ├── 01_create_tables.sql    # DDL statements
    ├── 02_analytics_queries.sql # Business queries
    └── 03_sample_data.sql      # Sample data (optional)
```

## Support

For issues or questions:
1. Check the logs: `docker-compose logs`
2. Review ERD.md for schema details
3. Check PostgreSQL documentation
4. Contact the data engineering team

---

**Database**: PostgreSQL 16  
**Last Updated**: 2026-06-27  
**Version**: 1.0.0
