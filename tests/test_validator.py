"""
Unit tests for validator module.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent.parent))

import pytest
from datetime import date
import validator


class TestValidateMobile:
    def test_valid_8_digits(self):
        assert validator.validate_mobile('98765432') is True
        assert validator.validate_mobile(98765432) is True

    def test_7_digits(self):
        assert validator.validate_mobile('9876543') is False

    def test_9_digits(self):
        assert validator.validate_mobile('987654321') is False

    def test_contains_letters(self):
        assert validator.validate_mobile('9876543a') is False
        assert validator.validate_mobile('abcdefgh') is False

    def test_with_spaces(self):
        assert validator.validate_mobile('9876 5432') is False

    def test_empty_string(self):
        assert validator.validate_mobile('') is False

    def test_none(self):
        assert validator.validate_mobile(None) is False


class TestValidateAge:
    def test_over_18(self):
        assert validator.validate_age('19900515', date(2022, 1, 1)) is True

    def test_exactly_18(self):
        assert validator.validate_age('20040101', date(2022, 1, 1)) is True

    def test_under_18(self):
        assert validator.validate_age('20100101', date(2022, 1, 1)) is False

    def test_17_years_old(self):
        assert validator.validate_age('20041231', date(2022, 1, 1)) is False


class TestValidateEmail:
    def test_valid_com_domain(self):
        assert validator.validate_email('john@emailprovider.com') is True

    def test_valid_net_domain(self):
        assert validator.validate_email('jane@emailprovider.net') is True

    def test_invalid_domain(self):
        assert validator.validate_email('john@wrongdomain.com') is False
        assert validator.validate_email('john@emailprovider.org') is False

    def test_no_at_symbol(self):
        assert validator.validate_email('johnemailprovider.com') is False

    def test_multiple_at_symbols(self):
        assert validator.validate_email('john@@emailprovider.com') is True

    def test_empty_string(self):
        assert validator.validate_email('') is False

    def test_none(self):
        assert validator.validate_email(None) is False

    def test_case_insensitive(self):
        assert validator.validate_email('JOHN@EMAILPROVIDER.COM') is True


class TestValidateApplication:
    def test_all_valid(self):
        row = {
            'first_name': 'John',
            'last_name': 'Doe',
            'mobile': '98765432',
            'email': 'john@emailprovider.com',
            'above_18': True
        }
        result = validator.validate_application(row)
        assert result['is_valid'] is True
        assert result['failure_reasons'] == ''

    def test_invalid_mobile(self):
        row = {
            'first_name': 'John',
            'last_name': 'Doe',
            'mobile': '123',
            'email': 'john@emailprovider.com',
            'above_18': True
        }
        result = validator.validate_application(row)
        assert result['is_valid'] is False
        assert 'Invalid mobile' in result['failure_reasons']

    def test_under_18(self):
        row = {
            'first_name': 'Jane',
            'last_name': 'Smith',
            'mobile': '98765432',
            'email': 'jane@emailprovider.com',
            'above_18': False
        }
        result = validator.validate_application(row)
        assert result['is_valid'] is False
        assert 'Under 18' in result['failure_reasons']

    def test_invalid_email(self):
        row = {
            'first_name': 'Bob',
            'last_name': 'Jones',
            'mobile': '98765432',
            'email': 'bob@wrongdomain.com',
            'above_18': True
        }
        result = validator.validate_application(row)
        assert result['is_valid'] is False
        assert 'Invalid email' in result['failure_reasons']

    def test_multiple_failures(self):
        row = {
            'first_name': 'Alice',
            'last_name': 'Brown',
            'mobile': '123',
            'email': 'alice@wrongdomain.com',
            'above_18': False
        }
        result = validator.validate_application(row)
        assert result['is_valid'] is False
        assert 'Invalid mobile' in result['failure_reasons']
        assert 'Under 18' in result['failure_reasons']
        assert 'Invalid email' in result['failure_reasons']
