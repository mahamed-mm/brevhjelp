import unittest

from brevhjelp_proxy.contract import ALLOWLIST, SCHEMA, SYSTEM_PROMPT, USER_TEMPLATE, AllowEntry


class ContractTests(unittest.TestCase):
    def test_allowlist_entries(self):
        self.assertEqual(ALLOWLIST["nav.no"].url, "https://www.nav.no/")
        self.assertEqual(ALLOWLIST["altinn.no"].senders, frozenset({"skatteetaten"}))
        self.assertIsNone(ALLOWLIST["kommune"].url)
        self.assertEqual(ALLOWLIST["regjeringen.no"].senders, frozenset())
        self.assertIsInstance(ALLOWLIST["nav.no"], AllowEntry)
        self.assertEqual(len(ALLOWLIST), 14)

    def test_template_and_schema(self):
        self.assertIn("<<<LETTER_TEXT>>>", USER_TEMPLATE)
        self.assertIn("{text}", USER_TEMPLATE)
        self.assertIs(SCHEMA["additionalProperties"], False)
        self.assertTrue(SYSTEM_PROMPT.startswith(SYSTEM_PROMPT.lstrip()))
        self.assertFalse(SYSTEM_PROMPT.endswith("\n"))


if __name__ == "__main__":
    unittest.main()
