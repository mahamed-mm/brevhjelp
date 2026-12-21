"""Norwegian dates and periods (docs/ai-pipeline.md 7.2); mirrors NorwegianDatesTests.swift."""
import unittest
from datetime import date

from brevhjelp_proxy.dates import add_period, parse_dates, parse_iso, parse_period

MONTHS = [
    "januar", "februar", "mars", "april", "mai", "juni", "juli", "august", "september",
    "oktober", "november", "desember",
]


class ParseDatesTests(unittest.TestCase):
    def test_numeric_dates(self):
        self.assertEqual(parse_dates("Frist 10.12.2026."), [date(2026, 12, 10)])
        self.assertEqual(parse_dates("Frist 10.12.26."), [date(2026, 12, 10)])

    def test_impossible_dates_rejected(self):
        self.assertEqual(parse_dates("31.02.2026"), [])
        self.assertEqual(parse_dates("110.12.2026"), [])

    def test_month_names_any_case(self):
        # Nynorsk month names are spelled the same as bokmål.
        self.assertEqual(parse_dates("innen 10. desember 2026"), [date(2026, 12, 10)])
        self.assertEqual(parse_dates("15. januar 2027"), [date(2027, 1, 15)])
        for i, name in enumerate(MONTHS):
            with self.subTest(name=name):
                self.assertEqual(parse_dates(f"5. {name} 2027"), [date(2027, i + 1, 5)])
                self.assertEqual(parse_dates(f"5. {name.upper()} 2027"), [date(2027, i + 1, 5)])
                self.assertEqual(parse_dates(f"5. {name.capitalize()} 2027"), [date(2027, i + 1, 5)])

    def test_order_of_appearance(self):
        self.assertEqual(
            parse_dates("Fra 3. mars 2027 til 01.02.2027"), [date(2027, 3, 3), date(2027, 2, 1)]
        )

    def test_non_ascii_digits_are_not_dates(self):
        # Arabic-Indic digits: Swift's Int() rejects them, so the proxy must too.
        self.assertEqual(parse_dates("\u0661\u0660.\u0661\u0662.\u0662\u0660\u0662\u0666"), [])

    def test_normalised_before_parsing(self):
        # NBSP and a soft hyphen inside the sentence do not hide the date.
        self.assertEqual(parse_dates("innen 10.\u00a0desem\u00adber 2026"), [date(2026, 12, 10)])


class ParsePeriodTests(unittest.TestCase):
    START = date(2026, 12, 10)

    def days(self, quote):
        period = parse_period(quote)
        self.assertIsNotNone(period)
        return (add_period(self.START, *period) - self.START).days

    def test_period_regex(self):
        self.assertEqual(parse_period("Fristen er 6 uker"), (6, "uker"))
        self.assertEqual(self.days("Fristen er 6 uker"), 42)
        self.assertEqual(self.days("innen tre veker"), 21)
        self.assertEqual(self.days("innen fjorten dagar"), 14)
        self.assertEqual(parse_period("innen 1 måned"), (1, "måned"))
        self.assertEqual(parse_period("innen to månader"), (2, "månader"))
        self.assertEqual(self.days("innen tretti dager"), 30)
        self.assertIsNone(parse_period("ingen frist"))

    def test_number_word_inside_a_word_is_not_a_period(self):
        # "en" in "innen" does not count: a letter or digit before the number blocks it.
        self.assertIsNone(parse_period("innendager"))
        self.assertEqual(parse_period("Innen 2 uker"), (2, "uker"))

    def test_first_period_wins(self):
        self.assertEqual(parse_period("innen 3 uker, senest 2 måneder"), (3, "uker"))


class AddPeriodTests(unittest.TestCase):
    def test_month_clamps_to_last_day(self):
        self.assertEqual(add_period(date(2027, 1, 31), 1, "måned"), date(2027, 2, 28))
        self.assertEqual(add_period(date(2028, 1, 31), 1, "måned"), date(2028, 2, 29))
        self.assertEqual(add_period(date(2026, 11, 30), 3, "månader"), date(2027, 2, 28))

    def test_adds_days_and_weeks(self):
        self.assertEqual(add_period(date(2026, 12, 10), 42, "dager"), date(2027, 1, 21))
        self.assertEqual(add_period(date(2026, 12, 10), 6, "uker"), date(2027, 1, 21))
        self.assertEqual(add_period(date(2026, 12, 10), 1, "veke"), date(2026, 12, 17))

    def test_unknown_unit_rejected(self):
        with self.assertRaises(ValueError):
            add_period(date(2026, 12, 10), 1, "år")

    def test_overflow_raises(self):
        with self.assertRaises((OverflowError, ValueError)):
            add_period(date(9999, 12, 1), 1, "måned")
        with self.assertRaises((OverflowError, ValueError)):
            add_period(date(9999, 12, 31), 1, "dag")


class ParseIsoTests(unittest.TestCase):
    def test_iso(self):
        self.assertEqual(parse_iso("2027-01-21"), date(2027, 1, 21))
        self.assertIsNone(parse_iso("2027-02-30"))
        self.assertIsNone(parse_iso("2027-1-21"))
        self.assertIsNone(parse_iso(None))


if __name__ == "__main__":
    unittest.main()
