import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import check_architecture as ca  # noqa: E402


def manifest(extra_edges=None):
    edges = {k: list(v) for k, v in ca.EXPECTED_EDGES.items()}
    for name, dep in extra_edges or []:
        edges[name].append(dep)
    targets = []
    for name, deps in edges.items():
        targets.append({"name": name, "type": "regular",
                        "dependencies": [{"target": [d, None]} for d in deps]})
        targets.append({"name": name + "Tests", "type": "test",
                        "dependencies": [{"target": [name, None]}]})
    return {"targets": targets}


class Tree:
    def __init__(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)

    def write(self, rel, text):
        p = self.root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text)

    def run(self, extra_edges=None):
        return ca.check(self.root, lambda _root: manifest(extra_edges))


class CheckArchitectureTests(unittest.TestCase):
    def setUp(self):
        self.t = Tree()
        self.addCleanup(self.t._tmp.cleanup)
        for name in ca.EXPECTED_EDGES:
            self.t.write(f"DocumentCore/Sources/{name}/{name}.swift", "import Foundation\n")

    def rules(self, violations):
        return [v.split(":")[0] for v in violations]

    def test_clean_tree_passes(self):
        self.assertEqual(self.t.run(), [])

    def test_detects_forbidden_edge(self):
        v = self.t.run([("ExplainClient", "Recognition")])
        self.assertEqual(self.rules(v), ["edge"])

    def test_detects_plain_import(self):
        self.t.write("DocumentCore/Sources/ExplainClient/X.swift", "import Vision\n")
        v = self.t.run()
        self.assertEqual(self.rules(v), ["import"])
        self.assertIn("X.swift", v[0])

    def test_detects_attribute_and_kind_imports(self):
        self.t.write("DocumentCore/Sources/ExplainClient/A.swift", "@preconcurrency import Vision\n")
        self.t.write("DocumentCore/Sources/ExplainClient/B.swift", "import struct Vision.VNRequest\n")
        self.t.write("DocumentCore/Sources/ExplainClient/C.swift", "@_exported import VisionKit\n")
        self.t.write("DocumentCore/Sources/ExplainClient/D.swift", "func f() {}\n    import UIKit\n")
        v = self.t.run()
        self.assertEqual(self.rules(v), ["import"] * 4)

    def test_detects_access_modified_import(self):
        self.t.write("DocumentCore/Sources/ExplainClient/A.swift", "public import Vision\n")
        self.t.write("DocumentCore/Sources/ExplainClient/B.swift", "package import Vision\n")
        self.assertEqual(self.rules(self.t.run()), ["import"] * 2)

    def test_detects_spi_import(self):
        self.t.write("DocumentCore/Sources/ExplainClient/A.swift", "@_spi(Private) import VisionKit\n")
        self.assertEqual(self.rules(self.t.run()), ["import"])

    def test_ignores_import_in_comment(self):
        self.t.write("DocumentCore/Sources/ExplainClient/X.swift", "// import Vision\n")
        self.assertEqual(self.t.run(), [])

    def test_detects_print_and_logger(self):
        self.t.write("DocumentCore/Sources/Schema/P.swift", 'func f() { print("x") }\n')
        self.t.write("DocumentCore/Sources/Schema/L.swift", 'let l = Logger(subsystem: "a", category: "b")\n')
        self.t.write("DocumentCore/Sources/Schema/O.swift", 'func g() { os_log("x") }\n')
        v = self.t.run()
        self.assertEqual(self.rules(v), ["log"] * 3)

    def test_detects_each_log_form(self):
        forms = ['debugPrint("x")', 'dump(x)', 'NSLog("x")', 'print ("x")', 'Logger.init(subsystem: "a", category: "b")']
        for i, form in enumerate(forms):
            self.t.write(f"DocumentCore/Sources/Schema/F{i}.swift", f"func f{i}() {{ {form} }}\n")
        v = self.t.run()
        self.assertEqual(self.rules(v), ["log"] * len(forms))

    def test_key_exemption_is_only_the_test_file(self):
        self.t.write("tools/tests/test_other.py", 'K = "ANTHROPIC_API_KEY"\n')
        self.t.write("tools/tests/test_check_architecture.py", 'K = "ANTHROPIC_API_KEY"\n')
        v = self.t.run()
        self.assertEqual(v, ["key: tools/tests/test_other.py: contains ANTHROPIC_API_KEY"])

    def test_detects_key_name_outside_proxy(self):
        self.t.write("App/Config.swift", 'let k = "ANTHROPIC_API_KEY"\n')
        v = self.t.run()
        self.assertEqual(self.rules(v), ["key"])

    def test_allows_key_name_in_docs(self):
        self.t.write("docs/keys.md", "ANTHROPIC_API_KEY sk-ant-\n")
        self.t.write("proxy/env.ts", "MISTRAL_API_KEY\n")
        self.assertEqual(self.t.run(), [])

    def test_detects_test_target_with_foreign_dependency(self):
        m = manifest()
        for t in m["targets"]:
            if t["name"] == "SchemaTests":
                t["dependencies"].append({"target": ["Capture", None]})
        v = ca.check(self.t.root, lambda _r: m)
        self.assertEqual(self.rules(v), ["edge"])


if __name__ == "__main__":
    unittest.main()
