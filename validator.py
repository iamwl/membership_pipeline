"""
Validation functions for membership applications.
"""
import re
from datetime import date
from typing import Dict, Any
import config
import transformer


def validate_mobile(mobile: Any) -> bool:
    """
    Validate that mobile number is exactly 8 digits.

    Args:
        mobile: Mobile number (can be string or numeric)

    Returns:
        True if valid, False otherwise
    """
    if mobile is None:
        return False

    mobile_str = str(mobile).strip()

    pattern = r'^\d{8}$'
    return bool(re.match(pattern, mobile_str))


def validate_age(birthday: str, ref_date: date = None) -> bool:
    """
    Validate that applicant is over 18 years old as of reference date.

    Args:
        birthday: Birthday string in YYYYMMDD format
        ref_date: Reference date (defaults to config.REFERENCE_DATE)

    Returns:
        True if over 18, False otherwise
    """
    return transformer.calculate_age_flag(birthday, ref_date)


def validate_email(email: Any) -> bool:
    """
    Validate that email ends with allowed domains.

    Args:
        email: Email address string

    Returns:
        True if valid domain, False otherwise
    """
    if not email or not isinstance(email, str):
        return False

    email = email.strip().lower()

    pattern = r'.*@emailprovider\.(com|net)$'
    return bool(re.match(pattern, email))


def validate_application(row: Dict[str, Any]) -> Dict[str, Any]:
    """
    Validate all fields of an application.

    Args:
        row: Dictionary containing application data with keys:
             first_name, last_name, date_of_birth, mobile, email, above_18

    Returns:
        Dictionary with keys:
            - is_valid: bool
            - failure_reasons: list of strings describing validation failures
    """
    failure_reasons = []

    if not validate_mobile(row.get('mobile')):
        failure_reasons.append('Invalid mobile (not 8 digits)')

    if not row.get('above_18', False):
        failure_reasons.append('Under 18 years old')

    if not validate_email(row.get('email')):
        failure_reasons.append('Invalid email domain')

    return {
        'is_valid': len(failure_reasons) == 0,
        'failure_reasons': '; '.join(failure_reasons) if failure_reasons else ''
    }
