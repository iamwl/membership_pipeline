"""
Data transformation functions for membership applications.
"""
import hashlib
from datetime import datetime
from dateutil import parser
from typing import Tuple
import config


def split_name(name: str) -> Tuple[str, str]:
    """
    Split a full name into first_name and last_name.

    Args:
        name: Full name string

    Returns:
        Tuple of (first_name, last_name)

    Edge cases:
        - Single word: both first and last name are the same
        - Multiple spaces: strip and split on first space only
    """
    if not name or not isinstance(name, str):
        return '', ''

    name = name.strip()
    if not name:
        return '', ''

    parts = name.split(maxsplit=1)

    if len(parts) == 1:
        return parts[0], parts[0]
    else:
        return parts[0], parts[1]


def format_birthday(birthday: str) -> str:
    """
    Convert birthday string to YYYYMMDD format.

    Args:
        birthday: Birthday string in various formats (DD/MM/YYYY, YYYY-MM-DD, etc.)

    Returns:
        Birthday in YYYYMMDD format

    Raises:
        ValueError: If birthday cannot be parsed
    """
    if not birthday or not isinstance(birthday, str):
        raise ValueError(f"Invalid birthday: {birthday}")

    try:
        parsed_date = parser.parse(birthday, dayfirst=True)
        return parsed_date.strftime('%Y%m%d')
    except Exception as e:
        raise ValueError(f"Could not parse birthday '{birthday}': {e}")


def calculate_age_flag(birthday: str, ref_date=None) -> bool:
    """
    Calculate if applicant is over 18 years old as of the reference date.

    Args:
        birthday: Birthday string in YYYYMMDD format
        ref_date: Reference date for age calculation (defaults to config.REFERENCE_DATE)

    Returns:
        True if over 18, False otherwise
    """
    if ref_date is None:
        ref_date = config.REFERENCE_DATE

    try:
        birth_date = datetime.strptime(birthday, '%Y%m%d').date()
        age = ref_date.year - birth_date.year

        if (ref_date.month, ref_date.day) < (birth_date.month, birth_date.day):
            age -= 1

        return age >= config.MINIMUM_AGE
    except Exception:
        return False


def generate_membership_id(last_name: str, birthday: str) -> str:
    """
    Generate membership ID in format: <last_name>_<first5digits_of_sha256(YYYYMMDD)>

    Args:
        last_name: Applicant's last name
        birthday: Birthday in YYYYMMDD format

    Returns:
        Membership ID string
    """
    hash_object = hashlib.sha256(birthday.encode('utf-8'))
    hash_hex = hash_object.hexdigest()
    hash_prefix = hash_hex[:5]

    return f"{last_name}_{hash_prefix}"
