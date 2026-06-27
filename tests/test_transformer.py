"""
Unit tests for transformer module.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent.parent))

import pytest
from datetime import date
import transformer


class TestSplitName:
    def test_normal_name(self):
        first, last = transformer.split_name('John Doe')
        assert first == 'John'
        assert last == 'Doe'

    def test_single_name(self):
        first, last = transformer.split_name('Madonna')
        assert first == 'Madonna'
        assert last == 'Madonna'

    def test_multiple_spaces(self):
        first, last = transformer.split_name('John   Doe')
        assert first == 'John'
        assert last == 'Doe'

    def test_three_part_name(self):
        first, last = transformer.split_name('John Paul Jones')
        assert first == 'John'
        assert last == 'Paul Jones'

    def test_empty_string(self):
        first, last = transformer.split_name('')
        assert first == ''
        assert last == ''

    def test_whitespace_only(self):
        first, last = transformer.split_name('   ')
        assert first == ''
        assert last == ''


class TestFormatBirthday:
    def test_ddmmyyyy_format(self):
        result = transformer.format_birthday('15/05/1990')
        assert result == '19900515'

    def test_yyyymmdd_format(self):
        result = transformer.format_birthday('1990-05-15')
        assert result == '19900515'

    def test_various_formats(self):
        result = transformer.format_birthday('15-05-1990')
        assert result == '19900515'

    def test_invalid_date(self):
        with pytest.raises(ValueError):
            transformer.format_birthday('invalid')

    def test_empty_string(self):
        with pytest.raises(ValueError):
            transformer.format_birthday('')


class TestCalculateAgeFlag:
    def test_over_18(self):
        result = transformer.calculate_age_flag('19900515', date(2022, 1, 1))
        assert result is True

    def test_exactly_18(self):
        result = transformer.calculate_age_flag('20040101', date(2022, 1, 1))
        assert result is True

    def test_under_18(self):
        result = transformer.calculate_age_flag('20100101', date(2022, 1, 1))
        assert result is False

    def test_birthday_cutoff(self):
        result = transformer.calculate_age_flag('20040102', date(2022, 1, 1))
        assert result is False

    def test_invalid_date(self):
        result = transformer.calculate_age_flag('invalid', date(2022, 1, 1))
        assert result is False


class TestGenerateMembershipId:
    def test_membership_id_format(self):
        result = transformer.generate_membership_id('Doe', '19900515')
        assert result.startswith('Doe_')
        assert len(result) == len('Doe_') + 5

    def test_membership_id_deterministic(self):
        result1 = transformer.generate_membership_id('Doe', '19900515')
        result2 = transformer.generate_membership_id('Doe', '19900515')
        assert result1 == result2

    def test_different_birthdays_different_ids(self):
        result1 = transformer.generate_membership_id('Doe', '19900515')
        result2 = transformer.generate_membership_id('Doe', '19900516')
        assert result1 != result2

    def test_specific_hash_value(self):
        result = transformer.generate_membership_id('Doe', '19900515')
        assert result == 'Doe_53058'
