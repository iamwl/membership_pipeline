"""
Main pipeline orchestration for membership application processing.
"""
import logging
import sys
from pathlib import Path
from datetime import datetime
import pandas as pd
import shutil

import config
import transformer
import validator


def setup_logging():
    """Configure logging for the pipeline."""
    config.LOGS_DIR.mkdir(parents=True, exist_ok=True)

    log_file = config.LOGS_DIR / f'pipeline_{datetime.now().strftime("%Y%m%d")}.log'

    logging.basicConfig(
        level=getattr(logging, config.LOG_LEVEL),
        format=config.LOG_FORMAT,
        handlers=[
            logging.FileHandler(log_file),
            logging.StreamHandler(sys.stdout)
        ]
    )

    return logging.getLogger(__name__)


def process_application_row(row):
    """
    Process a single application row through transformation and validation.

    Args:
        row: pandas Series containing application data

    Returns:
        Processed row as Series with additional fields
    """
    try:
        first_name, last_name = transformer.split_name(row.get('name', ''))
        row['first_name'] = first_name
        row['last_name'] = last_name

        try:
            formatted_birthday = transformer.format_birthday(row.get('date_of_birth', ''))
            row['date_of_birth'] = formatted_birthday
        except ValueError as e:
            row['date_of_birth'] = ''
            row['above_18'] = False
            row['membership_id'] = ''
            validation_result = {'is_valid': False, 'failure_reasons': f'Invalid date format: {e}'}
            row['is_valid'] = validation_result['is_valid']
            row['failure_reason'] = validation_result['failure_reasons']
            return row

        row['above_18'] = transformer.calculate_age_flag(row['date_of_birth'])

        validation_result = validator.validate_application(row.to_dict())
        row['is_valid'] = validation_result['is_valid']
        row['failure_reason'] = validation_result['failure_reasons']

        if row['is_valid']:
            row['membership_id'] = transformer.generate_membership_id(
                row['last_name'],
                row['date_of_birth']
            )
        else:
            row['membership_id'] = ''

    except Exception as e:
        row['is_valid'] = False
        row['failure_reason'] = f'Processing error: {str(e)}'
        row['membership_id'] = ''

    return row


def process_pipeline():
    """Main pipeline execution function."""
    logger = setup_logging()

    logger.info('=' * 80)
    logger.info('Starting membership application pipeline')
    logger.info('=' * 80)

    config.OUTPUT_SUCCESSFUL_DIR.mkdir(parents=True, exist_ok=True)
    config.OUTPUT_UNSUCCESSFUL_DIR.mkdir(parents=True, exist_ok=True)
    config.ARCHIVE_DIR.mkdir(parents=True, exist_ok=True)

    input_files = list(config.INPUT_DIR.glob('*.csv'))

    if not input_files:
        logger.info('No CSV files found in input directory')
        return

    logger.info(f'Found {len(input_files)} CSV file(s) to process')

    all_successful = []
    all_unsuccessful = []
    total_rows = 0
    rows_no_name = 0

    for input_file in input_files:
        logger.info(f'Processing file: {input_file.name}')

        try:
            df = pd.read_csv(input_file)
            logger.info(f'  Loaded {len(df)} rows')

            if 'mobile_no' in df.columns and 'mobile' not in df.columns:
                df.rename(columns={'mobile_no': 'mobile'}, inplace=True)
                logger.info(f'  Renamed column: mobile_no -> mobile')

            total_rows += len(df)

            rows_without_name = df[df['name'].isna() | (df['name'].str.strip() == '')]
            rows_no_name += len(rows_without_name)

            if len(rows_without_name) > 0:
                logger.warning(f'  Found {len(rows_without_name)} row(s) with missing name - marked as unsuccessful')
                rows_without_name_processed = rows_without_name.copy()
                rows_without_name_processed['first_name'] = ''
                rows_without_name_processed['last_name'] = ''
                rows_without_name_processed['above_18'] = False
                rows_without_name_processed['failure_reason'] = 'Missing name'
                all_unsuccessful.append(rows_without_name_processed)

            df_with_names = df[df['name'].notna() & (df['name'].str.strip() != '')]

            logger.info(f'  Processing {len(df_with_names)} application(s) with valid names')

            processed_df = df_with_names.apply(process_application_row, axis=1)

            successful = processed_df[processed_df['is_valid'] == True]
            unsuccessful = processed_df[processed_df['is_valid'] == False]

            logger.info(f'  Successful: {len(successful)}, Unsuccessful: {len(unsuccessful)}')

            all_successful.append(successful)
            all_unsuccessful.append(unsuccessful)

            timestamp = datetime.now().strftime('%Y%m%d_%H%M%S')
            archive_file = config.ARCHIVE_DIR / f'{input_file.stem}_{timestamp}.csv'
            shutil.move(str(input_file), str(archive_file))
            logger.info(f'  Archived to: {archive_file.name}')

        except Exception as e:
            logger.error(f'  Error processing {input_file.name}: {e}')
            continue

    if all_successful:
        successful_df = pd.concat(all_successful, ignore_index=True)
        output_columns = ['first_name', 'last_name', 'date_of_birth', 'mobile', 'email', 'above_18', 'membership_id']
        successful_df = successful_df[output_columns]

        timestamp = datetime.now().strftime('%Y%m%d_%H%M')
        output_file = config.OUTPUT_SUCCESSFUL_DIR / f'successful_{timestamp}.csv'
        successful_df.to_csv(output_file, index=False)
        logger.info(f'Wrote {len(successful_df)} successful application(s) to {output_file.name}')
    else:
        logger.info('No successful applications to write')

    if all_unsuccessful:
        unsuccessful_df = pd.concat(all_unsuccessful, ignore_index=True)
        output_columns = ['first_name', 'last_name', 'date_of_birth', 'mobile', 'email', 'above_18', 'failure_reason']
        unsuccessful_df_output = unsuccessful_df[output_columns]

        timestamp = datetime.now().strftime('%Y%m%d_%H%M')
        output_file = config.OUTPUT_UNSUCCESSFUL_DIR / f'unsuccessful_{timestamp}.csv'
        unsuccessful_df_output.to_csv(output_file, index=False)
        logger.info(f'Wrote {len(unsuccessful_df)} unsuccessful application(s) to {output_file.name}')
    else:
        logger.info('No unsuccessful applications to write')

    logger.info('=' * 80)
    logger.info('Pipeline execution summary:')
    logger.info(f'  Files processed: {len(input_files)}')
    logger.info(f'  Total rows: {total_rows}')
    logger.info(f'  Rows without name: {rows_no_name}')
    logger.info(f'  Successful applications: {len(all_successful[0]) if all_successful else 0}')
    logger.info(f'  Unsuccessful applications: {len(all_unsuccessful[0]) if all_unsuccessful else 0}')
    logger.info('Pipeline completed successfully')
    logger.info('=' * 80)


if __name__ == '__main__':
    try:
        process_pipeline()
        sys.exit(0)
    except Exception as e:
        logger = logging.getLogger(__name__)
        logger.error(f'Pipeline failed with error: {e}', exc_info=True)
        sys.exit(1)
