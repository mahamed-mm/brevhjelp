"""Letter loader for the eval harness (evals/README.md 2.3).

Run from the repository root:
    PYTHONPATH=proxy python3 -m unittest discover -s evals/tools
"""
import unittest

from brevhjelp_proxy.providers.mock import FixtureProvider
from brevhjelp_proxy.schema_check import validate

from letters import LETTER_IDS, LETTERS_DIR, Letter, letter_file, load_letter


class LetterIds(unittest.TestCase):
    def test_twenty_ids_in_order(self):
        self.assertEqual(LETTER_IDS, tuple(f"L{n:02d}" for n in range(1, 21)))

    def test_unknown_ids_are_refused(self):
        for bad in ("L00", "L21", "l01", "L1", "../L01", "L01-nav-vedtak", "", "L01 "):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                load_letter(bad)
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                letter_file(bad)


class LoadLetter(unittest.TestCase):
    def test_every_letter_loads(self):
        for letter_id in LETTER_IDS:
            with self.subTest(letter_id):
                letter = load_letter(letter_id)
                self.assertIsInstance(letter, Letter)
                self.assertEqual(letter.id, letter_id)
                self.assertEqual(letter_file(letter_id).parent, LETTERS_DIR)
                self.assertTrue(letter_file(letter_id).name.startswith(letter_id + "-"))
                self.assertEqual(letter.text, letter.text.strip())
                self.assertTrue(letter.text)
                self.assertNotIn("## ", letter.text)
                self.assertNotIn("```", letter.text)
                self.assertEqual(validate(letter.expected), [])
                self.assertTrue(letter.notes)
                self.assertEqual(letter.notes, letter.notes.strip())
                self.assertNotIn("## Notes for scorer", letter.notes)
                self.assertTrue(letter.notes.startswith("- "))

    def test_page_count_is_markers_plus_one(self):
        for letter_id in LETTER_IDS:
            with self.subTest(letter_id):
                letter = load_letter(letter_id)
                markers = letter.text.count("\n— Page ")
                self.assertEqual(letter.page_count, markers + 1)
        self.assertEqual(load_letter("L05").page_count, 2)
        self.assertEqual(load_letter("L01").page_count, 1)

    def test_text_is_what_the_fixture_provider_matches(self):
        provider = FixtureProvider(LETTERS_DIR)
        for letter_id in LETTER_IDS:
            with self.subTest(letter_id):
                letter = load_letter(letter_id)
                user = f"<<<LETTER_TEXT>>>\n{letter.text}\n<<<END_LETTER_TEXT>>>"
                reply = provider.complete("", user, timeout_s=1.0)
                self.assertNotEqual(reply.text, "{}")

    def test_repr_does_not_hold_the_text(self):
        letter = load_letter("L01")
        self.assertNotIn(letter.text[:20], repr(letter))
        self.assertIn("L01", repr(letter))


if __name__ == "__main__":
    unittest.main()
