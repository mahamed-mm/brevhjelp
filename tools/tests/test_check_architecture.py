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
        v = self.t.run([("PrivacyUI", "Capture")])
        self.assertEqual(self.rules(v), ["edge"])

    def material(self, users=(), deps=(), products=()):
        found = manifest()
        for target in found["targets"]:
            if target["name"] in users:
                target["dependencies"].append({"target": [ca.TEST_MATERIAL, None]})
        found["targets"].append({"name": ca.TEST_MATERIAL, "type": "regular",
                                 "dependencies": [{"target": [d, None]} for d in deps]})
        found["products"] = [{"name": name, "targets": [ca.TEST_MATERIAL]} for name in products]
        return ca.check_edges(found)

    def test_only_tests_get_the_test_material(self):
        self.assertEqual(self.material(users=["RedactionTests", "LetterPipelineTests"]), [])
        for wrong in [{"users": ["Redaction"]}, {"products": ["Letters"]}, {"deps": ["Schema"]}]:
            found = self.material(**wrong)
            self.assertEqual(len(found), 1, wrong)
            self.assertIn("TestMaterial", found[0])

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

    def test_integration_test_target_allowed(self):
        m = manifest()
        m["targets"].append({
            "name": "PipelineTests", "type": "test",
            "dependencies": [{"target": [n, None]} for n in ca.EXPECTED_EDGES]})
        self.assertEqual(ca.check(self.t.root, lambda _r: m), [])

    def test_other_test_target_still_restricted(self):
        m = manifest()
        m["targets"].append({
            "name": "PipelineTests", "type": "test",
            "dependencies": [{"target": [n, None]} for n in ca.EXPECTED_EDGES]})
        for t in m["targets"]:
            if t["name"] == "RedactionTests":
                t["dependencies"].append({"target": ["ExplainClient", None]})
        v = ca.check(self.t.root, lambda _r: m)
        self.assertEqual(
            v, ["edge: RedactionTests: test target may depend only on Redaction, found ExplainClient"])

    def test_letter_pipeline_tests_may_use_its_input_and_output_types(self):
        m = manifest()
        for t in m["targets"]:
            if t["name"] == "LetterPipelineTests":
                t["dependencies"] += [
                    {"target": [n, None]} for n in ca.EXPECTED_EDGES["LetterPipeline"]]
        self.assertEqual(ca.check(self.t.root, lambda _r: m), [])

    def test_letter_pipeline_edges_and_closure(self):
        self.assertEqual(
            ca.EXPECTED_EDGES["LetterPipeline"],
            ["DocumentText", "Redaction", "Schema", "ExplainClient", "LetterSchema"])
        v = self.t.run([("LetterPipeline", "Recognition")])
        self.assertIn("edge: LetterPipeline: unexpected dependency on Recognition", v)
        self.assertIn("closure: LetterPipeline reaches Recognition", v)

    def test_letter_pipeline_must_not_import_ui_vision_or_network(self):
        for i, mod in enumerate(("UIKit", "Vision", "VisionKit", "Network")):
            self.t.write(f"DocumentCore/Sources/LetterPipeline/M{i}.swift", f"import {mod}\n")
        self.assertEqual(self.rules(self.t.run()), ["import"] * 4)

    def test_unlisted_integration_target_rejected(self):
        m = manifest()
        m["targets"].append({
            "name": "EverythingTests", "type": "test",
            "dependencies": [{"target": ["Capture", None]}]})
        v = ca.check(self.t.root, lambda _r: m)
        self.assertEqual(v, ["edge: EverythingTests: unknown target"])

    def test_integration_target_may_not_depend_on_unknown_target(self):
        m = manifest()
        m["targets"].append({
            "name": "PipelineTests", "type": "test",
            "dependencies": [{"target": ["Rogue", None]}]})
        v = ca.check(self.t.root, lambda _r: m)
        self.assertEqual(v, ["edge: PipelineTests: unknown dependency Rogue"])

    def test_closure_rejects_vision_path(self):
        v = self.t.run([("Redaction", "Recognition")])
        self.assertIn("closure: ExplainClient reaches Recognition", v)

    def test_document_text_must_not_import_vision(self):
        self.t.write("DocumentCore/Sources/DocumentText/V.swift", "import Vision\n")
        v = self.t.run()
        self.assertEqual(self.rules(v), ["import"])
        self.assertIn("DocumentText", v[0])

    def test_schema_only_foundation(self):
        self.t.write("DocumentCore/Sources/Schema/C.swift", "import Combine\n")
        v = self.t.run()
        self.assertEqual(self.rules(v), ["import"])
        self.assertIn("Combine", v[0])

    def test_missing_edge_reported(self):
        m = manifest()
        for t in m["targets"]:
            if t["name"] == "ExplainClient":
                t["dependencies"] = [d for d in t["dependencies"] if d["target"][0] != "Schema"]
        v = ca.check(self.t.root, lambda _r: m)
        self.assertEqual(v, ["edge: ExplainClient: missing dependency on Schema"])

    def test_unknown_target_reported(self):
        m = manifest()
        m["targets"].append({"name": "Rogue", "type": "regular", "dependencies": []})
        v = ca.check(self.t.root, lambda _r: m)
        self.assertEqual(v, ["edge: Rogue: unknown target"])

    def test_comment_marker_inside_string_is_code(self):
        self.t.write("DocumentCore/Sources/Schema/U.swift", 'let u = "http://x"; print(u)\n')
        self.assertEqual(self.rules(self.t.run()), ["log"])

    def test_log_facade_file_exempt(self):
        line = 'let l = Logger(subsystem: "a", category: "b")\n'
        self.t.write("DocumentCore/Sources/DiagnosticLog/Log.swift", line)
        self.assertEqual(self.t.run(), [])
        self.t.write("DocumentCore/Sources/DiagnosticLog/Other.swift", line)
        v = self.t.run()
        self.assertEqual(self.rules(v), ["log"])
        self.assertIn("Other.swift", v[0])


if __name__ == "__main__":
    unittest.main()
