# Docker Database Setup with Member Data

## Overview
This Docker setup automatically creates the database schema and loads member data from the successful applications.

## Architecture

### Initialization Sequence
When the container starts for the first time, SQL scripts in `/docker-entrypoint-initdb.d/` run in alphabetical order:

1. **01_create_tables.sql** - Creates all database tables (members, manufacturers, items, transactions, etc.)
2. **02_load_reference_data.sql** - Loads manufacturers and items
3. **03_load_members.sql** - Loads 599 members from successful applications (generated from CSV)

### Volume Mounts
- `postgres_data` - Persistent database storage
- `./sql:/sql` - SQL scripts accessible inside container

## Usage

### First Time Setup

#### Step 1: Generate Member SQL from CSV
```bash
cd /Users/weiling.hu/membership_pipeline/database/sql
python load_members_from_csv.py
```

This reads `../../data/output/successful/successful_*.csv` and generates `03_load_members.sql` with 599 member INSERT statements.

#### Step 2: Start the Database
```bash
cd /Users/weiling.hu/membership_pipeline/database
docker-compose up -d --build
```

### Check Initialization Logs
```bash
docker logs ecommerce_db
```

You should see the initialization complete successfully.

### Connect to Database
```bash
# Using psql
docker exec -it ecommerce_db psql -U ecommerce_user -d ecommerce_db

# Verify data loaded
SELECT COUNT(*) FROM members;      -- Should return 599
SELECT COUNT(*) FROM manufacturers; -- Should return 10
SELECT COUNT(*) FROM items;        -- Should return 20
```

### Access pgAdmin
Open browser to: http://localhost:5050
- Email: admin@ecommerce.com
- Password: admin

## Updating Member Data

When you have new successful applications:

### Step 1: Regenerate SQL
```bash
cd /Users/weiling.hu/membership_pipeline/database/sql
python load_members_from_csv.py
```

The script automatically:
- Finds the most recent `successful_*.csv` file
- Converts dates from YYYYMMDD to YYYY-MM-DD format
- Generates batched INSERT statements (25 members per batch)
- Outputs to `03_load_members.sql`

### Step 2: Rebuild Database
```bash
cd /Users/weiling.hu/membership_pipeline/database
docker-compose down -v  # Remove old data
docker-compose up -d --build
```

## CSV Format

The `load_members_from_csv.py` script expects CSV files with this structure:

```csv
first_name,last_name,date_of_birth,mobile_no,email,above_18,membership_id
Patty,Smith,19750827,59428759,Patty_Smith@ross.com,True,Smith_c7677
```

**Key transformations**:
- `mobile_no` → `mobile`
- `date_of_birth` (YYYYMMDD) → DATE format (YYYY-MM-DD)
- Single quotes escaped for SQL safety

## File Structure
```
database/
├── docker-compose.yml          # Container orchestration
├── Dockerfile                   # Database image definition
├── DOCKER_SETUP.md             # This file
├── sql/
│   ├── 01_create_tables.sql           # Schema creation (DDL)
│   ├── 02_load_reference_data.sql     # Manufacturers & items
│   ├── 03_load_members.sql            # Member INSERT statements (generated)
│   ├── load_members_from_csv.py       # CSV → SQL generator
│   └── 02_analytics_queries.sql       # Sample queries
└── ../data/output/successful/
    └── successful_*.csv               # Source CSV data
```

## Rebuilding the Database

### Complete Rebuild
```bash
# Stop and remove containers, volumes
docker-compose down -v

# Rebuild and start
docker-compose up -d --build
```

### Schema Changes Only
If you only modified table definitions:
```bash
docker-compose restart
```

## Troubleshooting

### No Member Data Loaded
**Symptom**: `SELECT COUNT(*) FROM members;` returns 0

**Solution**:
1. Check if `03_load_members.sql` exists and has content:
   ```bash
   ls -lh sql/03_load_members.sql
   head -20 sql/03_load_members.sql
   ```

2. Regenerate if missing:
   ```bash
   cd sql && python load_members_from_csv.py
   ```

3. Rebuild container:
   ```bash
   docker-compose down -v && docker-compose up -d --build
   ```

### CSV File Not Found
**Symptom**: `load_members_from_csv.py` reports "No successful_*.csv files found"

**Solution**:
- Verify CSV exists: `ls -la ../data/output/successful/`
- Check the path in `load_members_from_csv.py` (line 26)
- Run the membership pipeline first to generate successful applications

### Database Already Initialized
**Symptom**: Changes to SQL files don't take effect

**Cause**: Initialization scripts only run on first startup with empty volume.

**Solution**:
```bash
docker-compose down -v  # This removes the volume
docker-compose up -d --build
```

### Python Script Errors
**Symptom**: `load_members_from_csv.py` fails

**Common issues**:
- Invalid date format in CSV (must be YYYYMMDD)
- Missing required columns
- File encoding issues

**Debug**:
```bash
cd sql
python load_members_from_csv.py
# Check output for specific error messages
```

## Environment Variables
Defined in `docker-compose.yml`:
- `POSTGRES_DB=ecommerce_db`
- `POSTGRES_USER=ecommerce_user`
- `POSTGRES_PASSWORD=ecommerce_pass`

## Ports
- PostgreSQL: 5432
- pgAdmin: 5050

## Workflow Summary

```
Membership Pipeline
        ↓
successful_*.csv
        ↓
load_members_from_csv.py
        ↓
03_load_members.sql (599 INSERT statements)
        ↓
Docker Container Init
        ↓
Database with 599 members
```
