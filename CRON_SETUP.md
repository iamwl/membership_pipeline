# Cron Job Setup Guide

## Overview

This guide explains how to set up a cron job to run the membership application pipeline on an hourly basis.

## Prerequisites

- Pipeline installed and tested at `~/membership_pipeline`
- Virtual environment created and dependencies installed
- Sample data test completed successfully

## Step-by-Step Setup

### 1. Make the Run Script Executable

```bash
chmod +x ~/membership_pipeline/run_pipeline.sh
```

### 2. Test the Run Script

Before adding to cron, test the script manually:

```bash
cd ~/membership_pipeline
./run_pipeline.sh
```

Verify:
- Script completes successfully
- Output files are generated
- Logs are written

### 3. Add Cron Job

Open your crontab editor:

```bash
crontab -e
```

Add the following line to run the pipeline every hour at minute 0:

```cron
0 * * * * /Users/weiling.hu/membership_pipeline/run_pipeline.sh >> /Users/weiling.hu/membership_pipeline/logs/cron.log 2>&1
```

**Important**: Replace `/Users/weiling.hu` with your actual home directory path if different.

Save and exit the editor:
- For vi/vim: Press `ESC`, type `:wq`, press `ENTER`
- For nano: Press `CTRL+X`, then `Y`, then `ENTER`

### 4. Verify Cron Job is Added

List your cron jobs:

```bash
crontab -l
```

You should see the line you just added.

## Cron Schedule Syntax

The cron schedule format is:

```
* * * * * command
│ │ │ │ │
│ │ │ │ └─── Day of week (0-7, Sun=0 or 7)
│ │ │ └───── Month (1-12)
│ │ └─────── Day of month (1-31)
│ └───────── Hour (0-23)
└─────────── Minute (0-59)
```

### Common Schedule Examples

```cron
# Every hour at minute 0 (00:00, 01:00, 02:00, etc.)
0 * * * * /path/to/run_pipeline.sh >> /path/to/logs/cron.log 2>&1

# Every 30 minutes
*/30 * * * * /path/to/run_pipeline.sh >> /path/to/logs/cron.log 2>&1

# Every 2 hours
0 */2 * * * /path/to/run_pipeline.sh >> /path/to/logs/cron.log 2>&1

# Every day at 2:00 AM
0 2 * * * /path/to/run_pipeline.sh >> /path/to/logs/cron.log 2>&1

# Every Monday at 9:00 AM
0 9 * * 1 /path/to/run_pipeline.sh >> /path/to/logs/cron.log 2>&1

# Every 15 minutes during business hours (9 AM - 5 PM)
*/15 9-17 * * * /path/to/run_pipeline.sh >> /path/to/logs/cron.log 2>&1
```

## Monitoring Cron Execution

### Check Cron Logs

```bash
# View real-time cron output
tail -f ~/membership_pipeline/logs/cron.log

# View last 50 lines
tail -n 50 ~/membership_pipeline/logs/cron.log

# View full log
cat ~/membership_pipeline/logs/cron.log
```

### Check Pipeline Logs

```bash
# View today's pipeline log
tail -f ~/membership_pipeline/logs/pipeline_$(date +%Y%m%d).log

# View last 100 lines
tail -n 100 ~/membership_pipeline/logs/pipeline_$(date +%Y%m%d).log

# Search for errors
grep ERROR ~/membership_pipeline/logs/pipeline_*.log

# View pipeline summary
grep "Pipeline execution summary" ~/membership_pipeline/logs/pipeline_*.log -A 6
```

### Check if Cron is Running (macOS)

```bash
# Check if cron service is running
ps aux | grep cron

# Check system logs
log show --predicate 'eventMessage contains "cron"' --last 1h
```

### Check if Cron is Running (Linux)

```bash
# Check cron service status
sudo systemctl status cron

# View cron logs
sudo tail -f /var/log/syslog | grep CRON
```

## Troubleshooting

### Issue 1: Cron Job Not Running

**Check if cron entry exists:**
```bash
crontab -l
```

**Check system cron logs:**
- macOS: `/var/log/system.log`
- Linux: `/var/log/syslog` or `/var/log/cron`

**Common causes:**
- Incorrect file paths (use absolute paths, not ~)
- Cron service not running
- Insufficient permissions

### Issue 2: Script Runs in Terminal but Not in Cron

**Cause**: Cron has a minimal environment with limited PATH

**Solution**: Use absolute paths in `run_pipeline.sh`:

```bash
#!/bin/bash
PROJECT_DIR="/Users/weiling.hu/membership_pipeline"
cd "$PROJECT_DIR" || exit 1
source venv/bin/activate
python pipeline.py
exit $?
```

### Issue 3: Permission Denied

**Check permissions:**
```bash
ls -la ~/membership_pipeline/run_pipeline.sh
```

**Fix permissions:**
```bash
chmod +x ~/membership_pipeline/run_pipeline.sh
chmod -R 755 ~/membership_pipeline/data
```

### Issue 4: Virtual Environment Not Found

**Verify virtual environment exists:**
```bash
ls -la ~/membership_pipeline/venv/bin/activate
```

**Recreate if missing:**
```bash
cd ~/membership_pipeline
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

### Issue 5: Email Notifications (Optional)

To receive email notifications from cron:

```cron
MAILTO=your.email@example.com
0 * * * * /path/to/run_pipeline.sh
```

**Note**: Requires mail server configuration on the system.

## Testing Cron Schedule

Instead of waiting for the hourly run, test with a near-future time:

1. Add a test cron job that runs in 2 minutes:

```bash
# If current time is 10:28, set cron for 10:30
30 10 * * * /Users/weiling.hu/membership_pipeline/run_pipeline.sh >> /Users/weiling.hu/membership_pipeline/logs/cron.log 2>&1
```

2. Monitor the logs:

```bash
tail -f ~/membership_pipeline/logs/cron.log
```

3. After verification, update to the hourly schedule:

```bash
crontab -e
# Change to: 0 * * * * ...
```

## Disabling the Cron Job

### Temporary Disable (Comment Out)

```bash
crontab -e
# Add # at the beginning of the line:
# 0 * * * * /path/to/run_pipeline.sh >> /path/to/logs/cron.log 2>&1
```

### Permanent Removal

```bash
crontab -e
# Delete the entire line
```

Or remove all cron jobs:

```bash
crontab -r
```

## Production Best Practices

1. **Log Rotation**: Set up log rotation to prevent disk space issues

```bash
# Create logrotate config: /etc/logrotate.d/membership-pipeline
/Users/weiling.hu/membership_pipeline/logs/*.log {
    daily
    rotate 30
    compress
    delaycompress
    missingok
    notifempty
}
```

2. **Monitoring**: Set up alerting for pipeline failures

3. **Archive Cleanup**: Add a weekly cron job to clean old archives

```cron
# Clean archives older than 30 days every Sunday at 3 AM
0 3 * * 0 find /Users/weiling.hu/membership_pipeline/data/archive/ -name "*.csv" -mtime +30 -delete
```

4. **Health Checks**: Add a daily summary report

```cron
# Send daily summary at 11 PM
0 23 * * * grep "Pipeline execution summary" /Users/weiling.hu/membership_pipeline/logs/pipeline_$(date +\%Y\%m\%d).log | mail -s "Pipeline Daily Summary" admin@example.com
```

## Alternative: Using Anacron

If your system isn't always on (e.g., laptop), consider using `anacron` instead of `cron`. Anacron ensures jobs run even if the system was off at the scheduled time.

## Summary Checklist

- [ ] Virtual environment created and dependencies installed
- [ ] `run_pipeline.sh` is executable
- [ ] Script tested manually and works
- [ ] Cron job added with correct schedule
- [ ] Cron job verified with `crontab -l`
- [ ] Logs directory exists and is writable
- [ ] Monitored first execution successfully
- [ ] Set up log rotation (optional)
- [ ] Set up alerting (optional)

---

**Last Updated**: 2026-06-27
**Version**: 1.0.0
