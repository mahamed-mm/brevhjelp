import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import check_links  # noqa: E402


class CheckLinksTests(unittest.TestCase):
    def dead(self, **files):
        with tempfile.TemporaryDirectory() as tmp:
            for name, text in {"CLAUDE.md": "", "docs/a.md": "", **files}.items():
                path = Path(tmp) / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(text, encoding="utf-8")
            return check_links.check(tmp)

    def test_a_dead_link_is_found_with_its_line(self):
        dead, count = self.dead(**{"design/b.md": "See `docs/a.md`.\nAnd docs/gone.md, 4."})
        self.assertEqual((dead, count), (["design/b.md:2: docs/gone.md"], 2))

    def test_plans_and_the_archive_may_name_anything(self):
        gone = "docs/gone.md"
        self.assertEqual(self.dead(**{"docs/plans/p.md": gone, "docs/archive/o.md": gone}), ([], 0))

    def test_a_pattern_or_another_folder_is_no_link(self):
        text = "docs/review-*.md research/mobbin-<topic>.md old/docs/gone.md"
        self.assertEqual(self.dead(**{"docs/b.md": text}), ([], 0))

    def test_the_documents_of_this_repository(self):
        dead, count = check_links.check(Path(__file__).resolve().parents[2])
        self.assertEqual(dead, [])
        self.assertGreater(count, 100)


if __name__ == "__main__":
    unittest.main()
