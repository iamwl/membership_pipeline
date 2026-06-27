#!/usr/bin/env python3
"""
Script to generate SQL INSERT statements for members from successful applications CSV.
Reads from: ../../data/output/successful/successful_*.csv
Outputs to: 03_load_members.sql
"""

import csv
import os
from datetime import datetime
from pathlib import Path

def escape_sql_string(value):
    """Escape single quotes for SQL safety"""
    if value is None:
        return 'NULL'
    return str(value).replace("'", "''")

def format_date(date_str):
    """Convert YYYYMMDD format to YYYY-MM-DD"""
    if not date_str or len(date_str) != 8:
        raise ValueError(f"Invalid date format: {date_str}")
    return f"{date_str[:4]}-{date_str[4:6]}-{date_str[6:]}"

def find_successful_csv():
    """Find the most recent successful applications CSV file"""
    successful_dir = Path(__file__).parent.parent.parent / 'data' / 'output' / 'successful'
    csv_files = list(successful_dir.glob('successful_*.csv'))

    if not csv_files:
        raise FileNotFoundError(f"No successful_*.csv files found in {successful_dir}")

    # Return the most recent file
    return max(csv_files, key=lambda p: p.stat().st_mtime)

def generate_sql_inserts(csv_path, output_path, batch_size=25):
    """Generate SQL INSERT statements from CSV file"""

    members = []

    # Read CSV file
    with open(csv_path, 'r', encoding='utf-8') as f:
        reader = csv.DictReader(f)

        for row in reader:
            # Validate required fields
            required_fields = ['first_name', 'last_name', 'date_of_birth', 'mobile_no', 'email', 'membership_id']
            for field in required_fields:
                if not row.get(field):
                    print(f"Warning: Skipping row with missing {field}: {row}")
                    continue

            try:
                # Parse and format date
                date_formatted = format_date(row['date_of_birth'])

                # Build member tuple
                member = {
                    'membership_id': escape_sql_string(row['membership_id']),
                    'first_name': escape_sql_string(row['first_name']),
                    'last_name': escape_sql_string(row['last_name']),
                    'email': escape_sql_string(row['email']),
                    'mobile': escape_sql_string(row['mobile_no']),
                    'date_of_birth': date_formatted
                }
                members.append(member)

            except Exception as e:
                print(f"Warning: Error processing row {row}: {e}")
                continue

    # Generate SQL file
    with open(output_path, 'w', encoding='utf-8') as f:
        # Write header
        f.write("-- ============================================================================\n")
        f.write("-- Member Data loaded from Successful Applications\n")
        f.write("-- ============================================================================\n")
        f.write(f"-- Auto-generated from: {csv_path.name}\n")
        f.write(f"-- Generated on: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}\n")
        f.write(f"-- Total members: {len(members)}\n")
        f.write("-- ============================================================================\n\n")

        # Write INSERT statements in batches
        for i in range(0, len(members), batch_size):
            batch = members[i:i + batch_size]

            f.write("INSERT INTO members (membership_id, first_name, last_name, email, mobile, date_of_birth) VALUES\n")

            for idx, member in enumerate(batch):
                values = (
                    f"('{member['membership_id']}', "
                    f"'{member['first_name']}', "
                    f"'{member['last_name']}', "
                    f"'{member['email']}', "
                    f"'{member['mobile']}', "
                    f"'{member['date_of_birth']}')"
                )

                # Add comma for all but the last item in batch
                if idx < len(batch) - 1:
                    f.write(f"{values},\n")
                else:
                    f.write(f"{values};\n\n")

    return len(members)

def main():
    try:
        # Find input CSV file
        csv_path = find_successful_csv()
        print(f"Found input file: {csv_path}")

        # Set output path
        output_path = Path(__file__).parent / '03_load_members.sql'

        # Generate SQL
        count = generate_sql_inserts(csv_path, output_path)

        print(f"✓ Successfully generated {output_path}")
        print(f"✓ Processed {count} members")

    except Exception as e:
        print(f"✗ Error: {e}")
        raise

if __name__ == '__main__':
    main()
