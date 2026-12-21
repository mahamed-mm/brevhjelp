"""Static checks of proxy/template.json (stdlib only). Nothing is deployed."""
import json
import re
import unittest
from pathlib import Path

PROXY = Path(__file__).resolve().parent.parent
T = json.loads((PROXY / "template.json").read_text())
R = T["Resources"]
FUNCS = ("ExplainFunction", "CanaryFaultFunction")
FORBIDDEN = ("DynamoDB", "SQS", "SNS", "ElastiCache", "S3::", "EFS", "ApiGateway", "CloudFront", "WAF", "Layer", "Api")


def props(name):
    return R[name]["Properties"]


class TemplateTests(unittest.TestCase):
    def test_two_functions_and_settings(self):
        fns = [k for k, v in R.items() if v["Type"] == "AWS::Serverless::Function"]
        self.assertCountEqual(fns, FUNCS)
        for f in FUNCS:
            p = props(f)
            self.assertEqual(p["Runtime"], "python3.12")
            self.assertEqual(p["Architectures"], ["arm64"])
            self.assertEqual(p["Timeout"], 55)
            self.assertEqual(p["MemorySize"], 512)
            self.assertEqual(p["Handler"], "brevhjelp_proxy.handler.lambda_handler")
            self.assertNotIn("Tracing", p)
            self.assertEqual(p["FunctionUrlConfig"], {"AuthType": "NONE"})
            self.assertEqual(R[f]["Metadata"], {"BuildMethod": "makefile"})
            self.assertEqual(p["CodeUri"], ".")

    def test_providers_stage_concurrency(self):
        e = props("ExplainFunction")["Environment"]["Variables"]
        self.assertEqual(e["BREVHJELP_PROVIDER"], "bedrock")
        self.assertEqual(e["BREVHJELP_STAGE"], {"Ref": "Stage"})
        self.assertEqual(e["BREVHJELP_REGION"], {"Ref": "AWS::Region"})
        self.assertEqual(e["BREVHJELP_MODEL_ID"], {"Ref": "ModelId"})
        self.assertEqual(e["BREVHJELP_STRUCTURED_OUTPUT"], "off")
        self.assertEqual(props("ExplainFunction")["ReservedConcurrentExecutions"], 10)
        c = props("CanaryFaultFunction")
        self.assertEqual(c["Environment"]["Variables"]["BREVHJELP_PROVIDER"], "fault")
        self.assertEqual(c["Environment"]["Variables"]["BREVHJELP_STAGE"], "staging")
        self.assertNotIn("BREVHJELP_MODEL_ID", c["Environment"]["Variables"])
        self.assertEqual(c["ReservedConcurrentExecutions"], 1)

    def test_stage_condition(self):
        self.assertEqual(T["Parameters"]["Stage"]["AllowedValues"], ["staging", "production"])
        self.assertEqual(T["Conditions"]["IsStaging"], {"Fn::Equals": [{"Ref": "Stage"}, "staging"]})
        for k in ("CanaryFaultFunction", "CanaryFaultRole", "CanaryFaultLogGroup"):
            self.assertEqual(R[k]["Condition"], "IsStaging")
        for k in ("ExplainFunction", "ExplainRole", "ExplainLogGroup"):
            self.assertNotIn("Condition", R[k])

    def test_logging(self):
        for f, lg in (("ExplainFunction", "ExplainLogGroup"), ("CanaryFaultFunction", "CanaryFaultLogGroup")):
            lc = props(f)["LoggingConfig"]
            self.assertEqual(lc["LogFormat"], "JSON")
            self.assertEqual(lc["SystemLogLevel"], "WARN")
            self.assertEqual(lc["ApplicationLogLevel"], "INFO")
            self.assertEqual(lc["LogGroup"], {"Ref": lg})
            self.assertEqual(R[lg]["Type"], "AWS::Logs::LogGroup")
            self.assertEqual(props(lg)["RetentionInDays"], 7)
            fname = props(f)["FunctionName"]["Fn::Sub"]
            self.assertEqual(props(lg)["LogGroupName"]["Fn::Sub"], "/aws/lambda/" + fname)

    def test_no_edge_no_state(self):
        for name, res in R.items():
            for bad in FORBIDDEN:
                self.assertNotIn(bad, res["Type"], name)
        for f in FUNCS:
            self.assertNotIn("Layers", props(f))
            self.assertNotIn("Events", props(f))
            self.assertNotIn("Cors", props(f)["FunctionUrlConfig"])
        self.assertNotIn("LAMBDA_EXTENSIONS", json.dumps(T))
        self.assertNotIn("Tracing", json.dumps(T))

    def test_statelessTemplate(self):
        types = {v["Type"] for v in R.values()}
        self.assertEqual(types, {"AWS::Serverless::Function", "AWS::IAM::Role", "AWS::Logs::LogGroup"})

    def test_region_rule(self):
        self.assertNotIn("Region", T["Parameters"])
        a = T["Rules"]["EuRegionOnly"]["Assertions"][0]["Assert"]
        self.assertEqual(a, {"Fn::Contains": [["eu-north-1", "eu-central-1"], {"Ref": "AWS::Region"}]})

    def test_model_id_parameter(self):
        self.assertEqual(T["Parameters"]["ModelId"]["AllowedPattern"], "^eu\\..+")
        self.assertIsNotNone(re.match(T["Parameters"]["ModelId"]["AllowedPattern"], "eu.x.y"))
        self.assertIsNone(re.match(T["Parameters"]["ModelId"]["AllowedPattern"], "us.x"))

    def test_roles_explicit_and_least_privilege(self):
        for f, r in (("ExplainFunction", "ExplainRole"), ("CanaryFaultFunction", "CanaryFaultRole")):
            self.assertEqual(props(f)["Role"], {"Fn::GetAtt": [r, "Arn"]})
            self.assertNotIn("ManagedPolicyArns", props(r))
            self.assertEqual(len(props(r)["Policies"]), 1)
        self.assertNotIn("Policies", props("ExplainFunction"))

    def _stmts(self, role):
        return props(role)["Policies"][0]["PolicyDocument"]["Statement"]

    def test_log_permissions_own_group_only(self):
        for role, n in (("ExplainRole", "explain"), ("CanaryFaultRole", "canary-fault")):
            s = self._stmts(role)[0]
            self.assertEqual(s["Action"], ["logs:CreateLogStream", "logs:PutLogEvents"])
            self.assertEqual(len(s["Resource"]), 2)
            for res in s["Resource"]:
                self.assertIn("log-group:/aws/lambda/${AWS::StackName}-%s" % n, res["Fn::Sub"])
            self.assertTrue(s["Resource"][1]["Fn::Sub"].endswith(":*"))
            self.assertFalse(s["Resource"][0]["Fn::Sub"].endswith("*"))

    def test_bedrock_permissions(self):
        actions = [a for s in self._stmts("ExplainRole") for a in s["Action"] if a.startswith("bedrock:")]
        self.assertEqual(set(actions), {"bedrock:InvokeModel"})
        res = [s["Resource"] for s in self._stmts("ExplainRole")[1:]]
        self.assertEqual(res, [[{"Ref": "InferenceProfileArn"}], {"Ref": "FoundationModelArns"}])
        self.assertNotIn("*", json.dumps(self._stmts("ExplainRole")[1:]))
        self.assertEqual(len(self._stmts("CanaryFaultRole")), 1)
        self.assertNotIn("bedrock", json.dumps(props("CanaryFaultRole")))
        self.assertNotIn("CreateLogGroup", json.dumps(T))

    def test_outputs_do_not_expose_model(self):
        self.assertEqual(set(T["Outputs"]), {"ExplainUrl", "CanaryFaultUrl"})
        self.assertEqual(T["Outputs"]["CanaryFaultUrl"]["Condition"], "IsStaging")
        self.assertNotIn("Model", json.dumps(T["Outputs"]))
        self.assertNotIn("Stage", json.dumps(T["Outputs"]))

    def test_makefile(self):
        m = (PROXY / "Makefile").read_text()
        for tgt in ("build-ExplainFunction:", "build-CanaryFaultFunction:"):
            self.assertIn(tgt, m)
            self.assertIn(tgt + "\n\t$(call build)\n", m)
        recipe = m.split("define build\n", 1)[1].split("endef", 1)[0].splitlines()
        self.assertEqual(recipe[0], '\ttest -n "$(ARTIFACTS_DIR)"')  # the guard comes first
        self.assertIn('\tmkdir -p "$(ARTIFACTS_DIR)/config" "$(ARTIFACTS_DIR)/brevhjelp_proxy"', recipe)
        self.assertIn('\tcp -R brevhjelp_proxy/. "$(ARTIFACTS_DIR)/brevhjelp_proxy/"', recipe)
        self.assertIn('\tfind "$(ARTIFACTS_DIR)/brevhjelp_proxy" -name __pycache__ -prune '
                      '-exec rm -rf {} +', recipe)
        self.assertIn('\tcp config/approval.json "$(ARTIFACTS_DIR)/config/approval.json"', recipe)
        self.assertIn('\tpython3 -m pip install --require-hashes --no-deps -r requirements.txt '
                      '-t "$(ARTIFACTS_DIR)"', recipe)
        for line in recipe:
            if "$(ARTIFACTS_DIR)" in line:  # every use is quoted
                self.assertNotRegex(line, r'(?<!")\$\(ARTIFACTS_DIR\)')
            if "rm " in line:  # rm only on paths inside the guarded artifacts dir
                self.assertIn('find "$(ARTIFACTS_DIR)/', line)
        for bad in ("tests", ".venv", ".aws-sam", "cp -R .", "cp -r ."):
            self.assertNotIn(bad, m)

    def test_samconfig_example(self):
        s = (PROXY / "samconfig.example.toml").read_text()
        self.assertIn('capabilities = "CAPABILITY_IAM"', s)
        self.assertIn("Stage=staging", s)
        self.assertIsNone(re.search(r"\b\d{12}\b", s))


if __name__ == "__main__":
    unittest.main()
