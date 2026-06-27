# Database Quick Start Guide

## Step-by-Step Setup

### 1. Generate Member SQL from CSV

**IMPORTANT**: Run this first, before starting Docker!

```bash
cd /Users/weiling.hu/membership_pipeline/database/sql
python load_members_from_csv.py
```

Expected output:
```
Found input file: .../successful_20260627_2014.csv
✓ Successfully generated .../03_load_members.sql
✓ Processed 599 members
```

This creates `03_load_members.sql` with 599 member INSERT statements.

### 2. Start the Database

```bash
cd /Users/weiling.hu/membership_pipeline/database
docker-compose up -d --build
```

### 3. Verify Data Loaded

```bash
docker exec -it ecommerce_db psql -U ecommerce_user -d ecommerce_db
```

In psql:
```sql
SELECT COUNT(*) FROM members;        -- Should return: 599
SELECT COUNT(*) FROM manufacturers;  -- Should return: 10
SELECT COUNT(*) FROM items;          -- Should return: 20
```

Type `\q` to exit psql.

## Files Required for Docker

The Docker build needs these SQL files:
- ✓ `sql/01_create_tables.sql` (tables schema)
- ✓ `sql/02_load_reference_data.sql` (manufacturers, items)
- ✓ `sql/03_load_members.sql` ← **MUST RUN load_members_from_csv.py FIRST**

## Updating Member Data

When you have new successful applications:

```bash
# Step 1: Regenerate SQL
cd database/sql
python load_members_from_csv.py

# Step 2: Rebuild database
cd ..
docker-compose down -v
docker-compose up -d --build
```

## Troubleshooting

### Error: "COPY sql/03_load_members.sql: no such file or directory"

**Solution**: You forgot to run the Python script first!
```bash
cd database/sql
python load_members_from_csv.py
```

### No CSV File Found

**Error**: `No successful_*.csv files found`

**Solution**: Run the membership pipeline first:
```bash
cd /Users/weiling.hu/membership_pipeline
python pipeline.py
```

This creates the CSV file in `data/output/successful/`.

## Complete Workflow

```
1. Run membership pipeline
   → Generates successful_*.csv

2. Run load_members_from_csv.py
   → Generates 03_load_members.sql

3. Run docker-compose up
   → Database initialized with 599 members
```
