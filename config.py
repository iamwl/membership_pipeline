"""
Configuration settings for the membership application pipeline.
"""
from pathlib import Path
from datetime import date

BASE_DIR = Path(__file__).parent.resolve()

INPUT_DIR = BASE_DIR / 'data' / 'input'
OUTPUT_SUCCESSFUL_DIR = BASE_DIR / 'data' / 'output' / 'successful'
OUTPUT_UNSUCCESSFUL_DIR = BASE_DIR / 'data' / 'output' / 'unsuccessful'
ARCHIVE_DIR = BASE_DIR / 'data' / 'archive'
LOGS_DIR = BASE_DIR / 'logs'

REFERENCE_DATE = date(2022, 1, 1)

VALID_EMAIL_DOMAINS = ['emailprovider.com', 'emailprovider.net']

MOBILE_NUMBER_LENGTH = 8

MINIMUM_AGE = 18

LOG_FORMAT = '%(asctime)s - %(name)s - %(levelname)s - %(message)s'
LOG_LEVEL = 'INFO'
