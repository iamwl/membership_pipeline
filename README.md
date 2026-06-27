# Membership Application Processing Pipeline

## Overview

This data pipeline processes e-commerce membership applications on an hourly basis. Users must have an approved membership to purchase products from the platform. The pipeline ingests batched application datasets, validates them against business rules, generates membership IDs for successful applicants, and segregates successful/unsuccessful applications for downstream processing.

## Business Rules

An application is considered **successful** if it meets ALL of the following criteria:

1. **Mobile Number**: Exactly 8 digits
2. **Age Requirement**: Applicant must be over 18 years old as of January 1, 2022
3. **Email Validation**: Email must end with `@emailprovider.com` or `@emailprovider.net`
4. **Name Requirement**: Application must have a name field (applications without names are automatically unsuccessful)

## Data Transformations

The pipeline performs the following transformations:

1. **Name Splitting**: Splits the `name` field into `first_name` and `last_name`
   - Single word names: both first and last name are the same value
   - Multiple words: first word becomes first_name, remaining words become last_name

2. **Birthday Formatting**: Converts birthday to `YYYYMMDD` format
   - Accepts various input formats: `DD/MM/YYYY`, `YYYY-MM-DD`, etc.

3. **Age Flag**: Creates `above_18` boolean field based on age as of January 1, 2022

4. **Membership ID**: For successful applications, generates ID in format:
   ```
   <last_name>_<first5digits_of_sha256(YYYYMMDD)>
   ```
   Example: `Doe_0a69e`

## Project Structure

```
membership_pipeline/
├── pipeline.py              # Main pipeline orchestration
├── validator.py             # Validation logic (mobile, age, email)
├── transformer.py           # Data transformation functions
├── config.py               # Configuration (paths, constants)
├── requirements.txt        # Python dependencies
├── README.md               # This file
├── sample_data.csv         # Sample test data
├── run_pipeline.sh         # Shell script for cron execution
├── logs/                   # Pipeline execution logs
├── data/
│   ├── input/             # Drop hourly application batches here
│   ├── output/
│   │   ├── successful/    # Approved applications output
│   │   └── unsuccessful/  # Rejected applications output
│   └── archive/           # Processed input files moved here
└── tests/                 # Unit tests
    ├── test_validator.py
    └── test_transformer.py
```

## Setup Instructions

### 1. Prerequisites

- Python 3.8 or higher
- pip (Python package manager)

### 2. Installation

```bash
cd ~/membership_pipeline

# Create a virtual environment
python3 -m venv venv

# Activate virtual environment
source venv/bin/activate  # On macOS/Linux
# OR
venv\Scripts\activate  # On Windows

# Install dependencies
pip install -r requirements.txt
```

### 3. Configuration

Edit `config.py` if you need to customize:

- Directory paths
- Reference date for age calculation
- Valid email domains
- Mobile number length requirement
- Minimum age requirement

Default configuration uses subdirectories within the project folder and January 1, 2022 as the reference date.

## Usage

### Manual Execution

To run the pipeline manually:

```bash
cd ~/membership_pipeline
source venv/bin/activate
python pipeline.py
```

The pipeline will:
1. Process all CSV files in `data/input/`
2. Generate output files in `data/output/successful/` and `data/output/unsuccessful/`
3. Move processed files to `data/archive/`
4. Log execution details to `logs/`

### Input Data Format

CSV files should have the following columns:

```csv
name,date_of_birth,mobile,email
John Doe,15/05/1990,98765432,john@emailprovider.com
Jane Smith,01/01/2010,87654321,jane@emailprovider.net
```

### Output Data Format

**Successful Applications** (`data/output/successful/successful_YYYYMMDD_HHMM.csv`):

```csv
first_name,last_name,date_of_birth,mobile,email,above_18,membership_id
John,Doe,19900515,98765432,john@emailprovider.com,True,Doe_0a69e
```

**Unsuccessful Applications** (`data/output/unsuccessful/unsuccessful_YYYYMMDD_HHMM.csv`):

```csv
first_name,last_name,date_of_birth,mobile,email,above_18,failure_reason
Jane,Smith,20100101,87654321,jane@emailprovider.net,False,Under 18 years old
Alice,Brown,20051215,9876543,alice@wrongdomain.com,False,Invalid mobile (not 8 digits); Invalid email domain; Under 18 years old
```

## Scheduling with Cron

### Option 1: Using the Shell Script (Recommended)

1. Create the execution script:

```bash
cd ~/membership_pipeline
cat > run_pipeline.sh << 'EOF'
#!/bin/bash

# Set project directory
PROJECT_DIR="$HOME/membership_pipeline"

# Change to project directory
cd "$PROJECT_DIR" || exit 1

# Activate virtual environment
source venv/bin/activate

# Run pipeline
python pipeline.py

# Exit with the pipeline's exit code
exit $?
EOF

chmod +x run_pipeline.sh
```

2. Set up the cron job:

```bash
# Edit your crontab
crontab -e

# Add this line to run every hour at minute 0
0 * * * * /Users/yourusername/membership_pipeline/run_pipeline.sh >> /Users/yourusername/membership_pipeline/logs/cron.log 2>&1
```

**Note**: Replace `/Users/yourusername` with your actual home directory path.

### Option 2: Direct Python Execution

```bash
crontab -e

# Add this line
0 * * * * cd /Users/yourusername/membership_pipeline && /Users/yourusername/membership_pipeline/venv/bin/python pipeline.py >> logs/cron.log 2>&1
```

### Cron Schedule Examples

```bash
# Every hour at minute 0 (00:00, 01:00, 02:00, ...)
0 * * * * /path/to/run_pipeline.sh

# Every 30 minutes
*/30 * * * * /path/to/run_pipeline.sh

# Every day at 2:00 AM
0 2 * * * /path/to/run_pipeline.sh

# Every 2 hours
0 */2 * * * /path/to/run_pipeline.sh
```

### Verify Cron is Running

```bash
# List your cron jobs
crontab -l

# Check cron logs
tail -f ~/membership_pipeline/logs/cron.log

# Check pipeline logs
tail -f ~/membership_pipeline/logs/pipeline_YYYYMMDD.log
```

## Testing

### Run Unit Tests

```bash
cd ~/membership_pipeline
source venv/bin/activate
pytest tests/ -v
```

### Test with Sample Data

```bash
# Copy sample data to input folder
cp sample_data.csv data/input/

# Run pipeline
python pipeline.py

# Check outputs
ls -la data/output/successful/
ls -la data/output/unsuccessful/

# View results
cat data/output/successful/successful_*.csv
cat data/output/unsuccessful/unsuccessful_*.csv
```

## Monitoring and Maintenance

### Log Files

Pipeline execution is logged to:
- `logs/pipeline_YYYYMMDD.log` - Daily pipeline logs
- `logs/cron.log` - Cron execution logs (if using cron)

Log entries include:
- Files processed
- Row counts (total, successful, unsuccessful)
- Validation failures
- Errors and exceptions

### Check Pipeline Status

```bash
# View recent logs
tail -n 50 logs/pipeline_$(date +%Y%m%d).log

# Monitor in real-time
tail -f logs/pipeline_$(date +%Y%m%d).log

# Check for errors
grep ERROR logs/pipeline_*.log

# View summary statistics
grep "Pipeline execution summary" logs/pipeline_*.log
```

### Archive Management

Processed input files are moved to `data/archive/` with timestamps. Periodically clean up old archived files:

```bash
# Remove archives older than 30 days
find data/archive/ -name "*.csv" -mtime +30 -delete
```

## Troubleshooting

### Issue: No output files generated

**Possible causes:**
- No CSV files in `data/input/` directory
- Input files have incorrect format or missing columns
- Permission issues writing to output directories

**Solution:**
```bash
# Check input directory
ls -la data/input/

# Check permissions
ls -la data/output/

# Review logs for errors
tail -n 100 logs/pipeline_$(date +%Y%m%d).log | grep ERROR
```

### Issue: Cron job not running

**Possible causes:**
- Cron service not running
- Incorrect paths in crontab
- Permission issues

**Solution:**
```bash
# Check if cron is running (macOS)
sudo launchctl list | grep cron

# Verify crontab entry
crontab -l

# Test script manually
cd ~/membership_pipeline
./run_pipeline.sh

# Check system cron logs (location varies by OS)
# macOS: /var/log/system.log
# Linux: /var/log/syslog or /var/log/cron
```

### Issue: Date parsing errors

**Possible causes:**
- Input dates in unexpected format
- Inconsistent date formats within same file

**Solution:**
- Standardize input date format to `DD/MM/YYYY` or `YYYY-MM-DD`
- Check logs for specific parsing errors
- The pipeline uses `python-dateutil` which handles many formats, but consistency is best

### Issue: Memory errors with large files

**Possible causes:**
- Processing very large CSV files (millions of rows)

**Solution:**
- Consider processing files in chunks using pandas `chunksize` parameter
- Increase system memory allocation
- Split large files into smaller batches before processing

## Performance Considerations

- **Small datasets** (< 10,000 rows): Processes in seconds
- **Medium datasets** (10,000 - 100,000 rows): Processes in under a minute
- **Large datasets** (> 100,000 rows): May take several minutes

For very large datasets, consider:
1. Using Apache Spark for distributed processing
2. Implementing batch processing with chunking
3. Optimizing validator/transformer functions

## Security Notes

- Email validation is basic pattern matching; does not verify email deliverability
- SHA256 hash is truncated to 5 digits; collision risk exists for very large datasets (> 1 million unique birthdays)
- Input data should be sanitized by upstream systems before reaching this pipeline
- Ensure proper file permissions on data directories (especially output folders)

## Future Enhancements

Potential improvements for production deployment:

1. **Monitoring & Alerts**
   - Email notifications on pipeline failures
   - Metrics dashboard (records processed, success rate)
   - Integration with monitoring tools (Datadog, Prometheus)

2. **Data Quality**
   - Add data quality checks (duplicate detection, anomaly detection)
   - Validation reports with detailed statistics
   - Quarantine folder for malformed files

3. **Scalability**
   - Migrate to Apache Airflow for better orchestration
   - Implement parallel processing for multiple files
   - Add support for streaming data (Kafka, etc.)

4. **Reliability**
   - Add retry logic for transient failures
   - Implement idempotency checks (avoid reprocessing same data)
   - Database backend for tracking processed files

## Support

For issues or questions:
1. Check the logs in `logs/` directory
2. Review this README for troubleshooting steps
3. Run unit tests to verify system integrity
4. Contact the data engineering team

## License

Internal use only - E-commerce Company Data Engineering Team

---

**Last Updated**: 2026-06-27
**Version**: 1.0.0
**Maintainer**: Data Engineering Team
