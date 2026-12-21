"""Bedrock EU adapter and the approval gate (P9, P14; rulings R29–R32).

Offline only: botocore's Stubber, or a `before-send` hook that answers in place of the
network. Any socket, connection or DNS lookup fails the test (module-level guard). The AWS
credentials below are fake values that only let botocore sign a request locally.
"""
import contextlib
import io
import json
import logging
import os
import pathlib
import socket
import tempfile
import unittest
from unittest import mock

import botocore.exceptions as bx
from botocore.awsrequest import AWSResponse
from botocore.stub import Stubber

from brevhjelp_proxy import config, contract
from brevhjelp_proxy.providers import bedrock
from brevhjelp_proxy.providers.base import ProviderReply, ProviderTimeout
from brevhjelp_proxy.providers.bedrock import (Approval, BedrockConfig, BedrockProvider,
                                               NotApproved, load_approval)

CANARY = "CANARY-7Q4Z-NOT-LETTER"
MODEL = "eu.anthropic.claude-sonnet-5-5"
SYSTEM = "System prompt, verbatim.\nSecond line."
USER = "User message with letter text " + CANARY
CLEAN_PROMPT = "A system prompt with no Somali placeholders."
APPROVED = {"dpa_accepted_on": "2027-01-10", "dpa_terms_copy": "docs/legal/dpa-2027-01-10.pdf",
            "dpia_v1_v11_recorded_on": "2027-01-11", "somali_items_supplied_on": "2027-01-12",
            "somali_lists_confirmed": False}
UNFILLED = {"dpa_accepted_on": None, "dpa_terms_copy": None, "dpia_v1_v11_recorded_on": None,
            "somali_items_supplied_on": None, "somali_lists_confirmed": False}

# --- network guard -----------------------------------------------------------------------
_ATTEMPTS: list[str] = []
_PATCHES: list = []


def _refuse(kind):
    def refuse(*args, **kwargs):
        _ATTEMPTS.append(kind)
        raise AssertionError("network access attempted in an offline test: " + kind)
    return refuse


def setUpModule():
    for name in ("socket", "create_connection", "getaddrinfo"):
        p = mock.patch.object(socket, name, _refuse(name))
        p.start()
        _PATCHES.append(p)
    scratch = tempfile.mkdtemp()
    env = {k: v for k, v in os.environ.items() if not k.startswith(("AWS_", "BREVHJELP_"))}
    env.update(AWS_ACCESS_KEY_ID="AKIDOFFLINETESTONLY", AWS_SECRET_ACCESS_KEY="offline-test-only",
               AWS_EC2_METADATA_DISABLED="true",
               AWS_CONFIG_FILE=os.path.join(scratch, "no-config"),
               AWS_SHARED_CREDENTIALS_FILE=os.path.join(scratch, "no-credentials"))
    p = mock.patch.dict(os.environ, env, clear=True)
    p.start()
    _PATCHES.append(p)


def tearDownModule():
    while _PATCHES:
        _PATCHES.pop().stop()


class _Offline(unittest.TestCase):
    def setUp(self):
        _ATTEMPTS.clear()
        p = mock.patch.object(contract, "SYSTEM_PROMPT", CLEAN_PROMPT)
        p.start()
        self.addCleanup(p.stop)

    def tearDown(self):
        self.assertEqual(_ATTEMPTS, [], "a test tried to open a network connection")


def approval() -> Approval:
    with tempfile.TemporaryDirectory() as d:
        path = pathlib.Path(d) / "approval.json"
        path.write_text(json.dumps(APPROVED))
        return load_approval(path)


def cfg(region="eu-north-1") -> BedrockConfig:
    return BedrockConfig(region, MODEL)


def ok_response(*texts):
    return {"output": {"message": {"role": "assistant",
                                   "content": [{"text": t} for t in texts]}},
            "stopReason": "end_turn",
            "usage": {"inputTokens": 1, "outputTokens": 1, "totalTokens": 2},
            "metrics": {"latencyMs": 1}}


def expected_params(system=SYSTEM, user=USER, structured=False):
    params = {"modelId": MODEL,
              "system": [{"text": system}],
              "messages": [{"role": "user", "content": [{"text": user}]}],
              "inferenceConfig": {"temperature": 0, "maxTokens": 2500}}
    if structured:
        params["outputConfig"] = {"textFormat": {
            "type": "json_schema",
            "structure": {"jsonSchema": {"schema": bedrock.SCHEMA_JSON}}}}
    return params


# --- approval gate -----------------------------------------------------------------------
class ApprovalTests(_Offline):
    def write(self, d, data) -> pathlib.Path:
        path = pathlib.Path(d) / "approval.json"
        path.write_text(data if isinstance(data, str) else json.dumps(data))
        return path

    def reason(self, path) -> str:
        with self.assertRaises(NotApproved) as caught:
            load_approval(path)
        self.assertEqual(str(caught.exception), caught.exception.reason)
        return caught.exception.reason

    def test_unfilled_file_is_not_approved_for_the_dpa(self):
        """The committed file's shape (every field null) refuses as ``dpa``. A TEMP copy, so a
        filled proxy/config/approval.json never turns this test red (review I4)."""
        with tempfile.TemporaryDirectory() as d:
            self.assertEqual(self.reason(self.write(d, UNFILLED)), "dpa")

    def test_reasons_in_order(self):
        with tempfile.TemporaryDirectory() as d:
            cases = [({**APPROVED, "dpa_accepted_on": None}, "dpa"),
                     ({**APPROVED, "dpa_terms_copy": None}, "dpa"),
                     ({**APPROVED, "dpa_accepted_on": None, "dpia_v1_v11_recorded_on": None}, "dpa"),
                     ({**APPROVED, "dpia_v1_v11_recorded_on": None}, "dpia"),
                     ({**APPROVED, "dpia_v1_v11_recorded_on": None,
                       "somali_items_supplied_on": None}, "dpia"),
                     ({**APPROVED, "somali_items_supplied_on": None}, "somali")]
            for data, want in cases:
                with self.subTest(want=want, data=data):
                    self.assertEqual(self.reason(self.write(d, data)), want)

    def test_missing_unreadable_or_odd_files_fail_closed(self):
        with tempfile.TemporaryDirectory() as d:
            p = pathlib.Path(d)
            self.assertEqual(self.reason(p / "missing.json"), "dpa")
            for data in ("garbage", "[]", {}, {**APPROVED, "dpa_accepted_on": ""},
                         {**APPROVED, "dpa_terms_copy": 1}):
                with self.subTest(data=data):
                    self.assertEqual(self.reason(self.write(d, data)), "dpa")

    def test_full_record_is_approved(self):
        got = approval()
        self.assertIsInstance(got, Approval)
        self.assertEqual(got.dpa_accepted_on, "2027-01-10")

    def test_somali_placeholder_in_the_prompt_refuses(self):
        real = "Rules.\n  - text_so begins with [SO: founder to set the frame phrase]"
        with mock.patch.object(contract, "SYSTEM_PROMPT", real), \
                self.assertRaises(NotApproved) as caught:
            BedrockProvider(cfg(), approval())
        self.assertEqual(caught.exception.reason, "somali")

    def test_committed_prompt_refuses_while_it_has_placeholders(self):
        """Deliberate release tripwire: reads the committed system prompt. The founder's
        Somali-items commit (the one that replaces every ``[SO:`` placeholder) updates this
        test in the same commit; until then it proves the prompt still refuses."""
        committed = contract._text("system-prompt.txt")
        self.assertIn("[SO:", committed)  # today; update this line when the founder fills them
        with mock.patch.object(contract, "SYSTEM_PROMPT", committed), \
                self.assertRaises(NotApproved) as caught:
            BedrockProvider(cfg(), approval())
        self.assertEqual(caught.exception.reason, "somali")

    def test_provider_needs_a_loaded_approval(self):
        for fake in (None, APPROVED, object()):
            with self.subTest(fake=type(fake).__name__), self.assertRaises(NotApproved):
                BedrockProvider(cfg(), fake)

    def test_approval_cannot_be_built_with_gaps(self):
        with self.assertRaises(NotApproved) as caught:
            Approval(**{**APPROVED, "dpia_v1_v11_recorded_on": None})
        self.assertEqual(caught.exception.reason, "dpia")


# --- configuration -----------------------------------------------------------------------
class ConfigTests(_Offline):
    def test_valid(self):
        for region in ("eu-north-1", "eu-central-1"):
            self.assertEqual(BedrockConfig(region, MODEL).region, region)

    def test_rejected_values(self):
        for region, model in (("us-east-1", MODEL), ("eu-west-1", MODEL), ("", MODEL),
                              (None, MODEL), ("eu-north-1", "anthropic.claude-sonnet-5-5"),
                              ("eu-north-1", "global.anthropic.claude-sonnet-5-5"),
                              ("eu-north-1", "us.anthropic.claude-sonnet-5-5"),
                              ("eu-north-1", "eu.anthropic.claude-fable-5-2"),
                              ("eu-north-1", "eu.anthropic.claude-FABLE-5-2"),
                              ("eu-north-1", None), ("eu-north-1", "")):
            with self.subTest(region=region, model=model):
                with self.assertRaises(ValueError) as caught:
                    BedrockConfig(region, model)
                for value in (region, model):
                    if value:
                        self.assertNotIn(value, str(caught.exception))

    def test_from_env(self):
        with mock.patch.dict(os.environ, {"BREVHJELP_REGION": "eu-central-1",
                                          "BREVHJELP_MODEL_ID": MODEL}):
            self.assertEqual(BedrockConfig.from_env(), BedrockConfig("eu-central-1", MODEL))
        with self.assertRaises(ValueError):
            BedrockConfig.from_env()

    def test_structured_output_env(self):
        self.assertFalse(config.structured_output_from_env())
        for value, want in (("on", True), ("off", False)):
            with mock.patch.dict(os.environ, {"BREVHJELP_STRUCTURED_OUTPUT": value}):
                self.assertIs(config.structured_output_from_env(), want)
        for value in ("", "true", "ON", "1"):
            with mock.patch.dict(os.environ, {"BREVHJELP_STRUCTURED_OUTPUT": value}), \
                    self.subTest(value=value), self.assertRaises(ValueError):
                config.structured_output_from_env()

    def test_provider_from_env_bedrock_refuses_without_the_dpa(self):
        env = {"BREVHJELP_PROVIDER": "bedrock", "BREVHJELP_REGION": "eu-north-1",
               "BREVHJELP_MODEL_ID": MODEL}
        with tempfile.TemporaryDirectory() as d:
            path = pathlib.Path(d) / "approval.json"
            path.write_text(json.dumps(UNFILLED))
            with mock.patch.dict(os.environ, env), mock.patch.object(config, "_APPROVAL", path), \
                    self.assertRaises(NotApproved) as caught:
                config.provider_from_env()
        self.assertEqual(caught.exception.reason, "dpa")
        with mock.patch.dict(os.environ, {"BREVHJELP_PROVIDER": "bedrock"}), \
                self.assertRaises(ValueError):
            config.provider_from_env()

    def test_provider_from_env_bedrock_builds_when_approved(self):
        env = {"BREVHJELP_PROVIDER": "bedrock", "BREVHJELP_REGION": "eu-north-1",
               "BREVHJELP_MODEL_ID": MODEL, "BREVHJELP_STRUCTURED_OUTPUT": "on"}
        with tempfile.TemporaryDirectory() as d:
            path = pathlib.Path(d) / "approval.json"
            path.write_text(json.dumps(APPROVED))
            with mock.patch.dict(os.environ, env), mock.patch.object(config, "_APPROVAL", path):
                provider = config.provider_from_env()
        self.assertIsInstance(provider, BedrockProvider)
        self.assertTrue(provider.structured_output)


# --- the request -------------------------------------------------------------------------
class RequestTests(_Offline):
    def stubbed(self, provider, client, response, params):
        with Stubber(client) as stub:
            stub.add_response("converse", response, params)
            reply = provider.complete(SYSTEM, USER, timeout_s=45)
            stub.assert_no_pending_responses()
        return reply

    def test_exact_request_and_concatenated_reply(self):
        provider = BedrockProvider(cfg(), approval())
        client = provider._client_for(45)
        reply = self.stubbed(provider, client, ok_response('{"a": ', "1}"), expected_params())
        self.assertEqual(reply, ProviderReply(200, '{"a": 1}'))

    def test_structured_output_request(self):
        provider = BedrockProvider(cfg(), approval(), structured_output=True)
        client = provider._client_for(45)
        reply = self.stubbed(provider, client, ok_response("{}"), expected_params(structured=True))
        self.assertEqual(reply, ProviderReply(200, "{}"))
        self.assertEqual(json.loads(bedrock.SCHEMA_JSON), contract.SCHEMA)

    def test_injected_client_is_used_as_is(self):
        client = BedrockProvider(cfg(), approval())._client_for(45)
        provider = BedrockProvider(cfg(), approval(), client=client)
        self.assertIs(provider._client_for(3), client)
        self.assertEqual(self.stubbed(provider, client, ok_response("x"), expected_params()),
                         ProviderReply(200, "x"))

    def test_no_text_block_is_no_text(self):
        provider = BedrockProvider(cfg(), approval())
        client = provider._client_for(45)
        response = ok_response()
        self.assertEqual(self.stubbed(provider, client, response, expected_params()),
                         ProviderReply(200, None))

    def test_client_config(self):
        provider = BedrockProvider(cfg("eu-central-1"), approval())
        for timeout_s, read, connect in ((45, 40, 5), (60, 40, 5), (44.2, 40, 5), (12.3, 8, 5),
                                         (5.5, 1, 5), (3.2, 1, 3), (0.4, 1, 1), (-2, 1, 1)):
            with self.subTest(timeout_s=timeout_s):
                client = provider._client_for(timeout_s)
                c = client.meta.config
                self.assertEqual(c.retries["total_max_attempts"], 1)
                self.assertEqual(c.read_timeout, read)
                self.assertEqual(c.connect_timeout, connect)
                self.assertEqual(client.meta.region_name, "eu-central-1")
                self.assertEqual(c.region_name, "eu-central-1")
                self.assertEqual(client.meta.service_model.service_name, "bedrock-runtime")
        self.assertIs(provider._client_for(44.2), provider._client_for(44.9))
        self.assertIsNot(provider._client_for(44), provider._client_for(30))
        self.assertIsNot(provider._client_for(3.2), provider._client_for(1.5))  # (1,3) vs (1,1)

    def test_connect_plus_read_never_exceeds_the_whole_second_budget(self):
        import math
        for tenths in range(51, 601):  # 5.1 s to 60 s
            t = tenths / 10
            read, connect = bedrock.timeouts_for(t)
            with self.subTest(t=t):
                self.assertEqual(read + connect, math.ceil(min(45, t)))
                self.assertIsInstance(read, int)
                self.assertIsInstance(connect, int)
        for tenths in range(-20, 51):  # at or under 5 s: the 1 s minimums add at most 1 s
            t = tenths / 10
            read, connect = bedrock.timeouts_for(t)
            with self.subTest(t=t):
                self.assertGreaterEqual(min(read, connect), 1)
                self.assertLessEqual(read + connect, max(1, math.ceil(t)) + 1)

    def test_wire_request_has_pinned_region_and_no_client_header(self):
        provider = BedrockProvider(cfg(), approval())
        client = provider._client_for(45)
        seen = []

        class Raw:
            def stream(self, **_):
                yield json.dumps(ok_response("done")).encode()

        def answer(request, **_):
            seen.append(request)
            return AWSResponse(request.url, 200, {"Content-Type": "application/json"}, Raw())

        client.meta.events.register("before-send", answer)
        reply = provider.complete(SYSTEM, USER, timeout_s=45)
        self.assertEqual(reply, ProviderReply(200, "done"))
        self.assertEqual(len(seen), 1)  # one attempt
        req = seen[0]
        self.assertEqual(req.method, "POST")
        self.assertTrue(req.url.startswith("https://bedrock-runtime.eu-north-1.amazonaws.com/"),
                        req.url)
        self.assertIn("/eu-north-1/bedrock/aws4_request", req.headers["Authorization"].decode()
                      if isinstance(req.headers["Authorization"], bytes)
                      else req.headers["Authorization"])
        botocore_own = {"content-type", "content-length", "user-agent", "x-amz-date",
                        "authorization", "amz-sdk-invocation-id", "amz-sdk-request",
                        "x-amz-security-token"}
        names = {k.lower() for k in req.headers.keys()}
        self.assertLessEqual(names, botocore_own, names - botocore_own)
        body = json.loads(req.body)
        want = expected_params()
        del want["modelId"]  # in the URI path
        self.assertEqual(body, want)
        self.assertIn("/model/" + MODEL + "/converse", req.url)


# --- errors ------------------------------------------------------------------------------
class _Raises:
    def __init__(self, exc):
        self.exc = exc

    def converse(self, **_):
        raise self.exc


class _Returns:
    def __init__(self, value):
        self.value = value

    def converse(self, **_):
        return self.value


class ErrorTests(_Offline):
    def provider(self, client):
        return BedrockProvider(cfg(), approval(), client=client)

    def assertClean(self, reply):
        self.assertIsInstance(reply, ProviderReply)
        self.assertIsNone(reply.text)
        for part in (repr(reply), str(reply), repr(vars(reply))):
            self.assertNotIn(CANARY, part)

    def client_error_reply(self, code, status):
        provider = BedrockProvider(cfg(), approval())
        client = provider._client_for(45)
        with Stubber(client) as stub:
            stub.add_client_error("converse", service_error_code=code,
                                  service_message="boto says " + CANARY, http_status_code=status)
            return provider.complete(SYSTEM, USER, timeout_s=45)

    def test_client_error_codes(self):
        for code, status, want in (("ThrottlingException", 429, 429),
                                   ("ServiceQuotaExceededException", 400, 429),
                                   ("ServiceUnavailableException", 503, 503),
                                   ("InternalServerException", 500, 503),
                                   ("ModelNotReadyException", 429, 503),
                                   ("ValidationException", 400, 400),
                                   ("AccessDeniedException", 403, 403),
                                   ("ModelErrorException", 424, 424),
                                   ("ResourceNotFoundException", 404, 404)):
            with self.subTest(code=code):
                reply = self.client_error_reply(code, status)
                self.assertEqual(reply.status, want)
                self.assertClean(reply)

    def test_client_error_without_status_is_502(self):
        err = bx.ClientError({"Error": {"Code": "Odd", "Message": CANARY}}, "Converse")
        reply = self.provider(_Raises(err)).complete(SYSTEM, USER, timeout_s=45)
        self.assertEqual(reply.status, 502)
        self.assertClean(reply)

    def test_timeouts_raise_provider_timeout_without_boto_text(self):
        model_timeout = bx.ClientError({"Error": {"Code": "ModelTimeoutException",
                                                  "Message": CANARY},
                                        "ResponseMetadata": {"HTTPStatusCode": 408}}, "Converse")
        for exc in (bx.ReadTimeoutError(endpoint_url="https://x/" + CANARY),
                    bx.ConnectTimeoutError(endpoint_url="https://x/" + CANARY), model_timeout):
            with self.subTest(exc=type(exc).__name__):
                with self.assertRaises(ProviderTimeout) as caught:
                    self.provider(_Raises(exc)).complete(SYSTEM, USER, timeout_s=45)
                got = caught.exception
                self.assertEqual(got.args, ())
                self.assertIsNone(got.__cause__)
                self.assertIsNone(got.__context__)
                self.assertNotIn(CANARY, repr(got) + str(got))

    def test_stubbed_model_timeout(self):
        provider = BedrockProvider(cfg(), approval())
        with Stubber(provider._client_for(45)) as stub:
            stub.add_client_error("converse", service_error_code="ModelTimeoutException",
                                  service_message=CANARY, http_status_code=408)
            with self.assertRaises(ProviderTimeout):
                provider.complete(SYSTEM, USER, timeout_s=45)

    def test_transport_and_other_errors(self):
        for exc, want in ((bx.EndpointConnectionError(endpoint_url="https://x/" + CANARY), 503),
                          (bx.ConnectionClosedError(endpoint_url="https://x/" + CANARY), 503),
                          (bx.NoCredentialsError(), 503),
                          (bx.ParamValidationError(report=CANARY), 503),
                          (RuntimeError(CANARY), 502), (KeyError(CANARY), 502)):
            with self.subTest(exc=type(exc).__name__):
                reply = self.provider(_Raises(exc)).complete(SYSTEM, USER, timeout_s=45)
                self.assertEqual(reply.status, want)
                self.assertClean(reply)

    def test_malformed_response_is_502(self):
        for value in ({}, {"output": {}}, {"output": {"message": {"content": "x"}}}, None):
            with self.subTest(value=value):
                reply = self.provider(_Returns(value)).complete(SYSTEM, USER, timeout_s=45)
                self.assertEqual(reply, ProviderReply(502, None))


# --- silence (P2, R28) -------------------------------------------------------------------
class _Collect(logging.Handler):
    def __init__(self):
        super().__init__(logging.DEBUG)
        self.records = []

    def emit(self, record):
        self.records.append(record)


class SilenceTests(_Offline):
    def test_nothing_on_stdout_stderr_or_warning_logs(self):
        collect = _Collect()
        root = logging.getLogger()
        root.addHandler(collect)
        self.addCleanup(root.removeHandler, collect)
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            provider = BedrockProvider(cfg(), approval())
            client = provider._client_for(45)
            with Stubber(client) as stub:
                stub.add_response("converse", ok_response("x"), expected_params())
                stub.add_client_error("converse", service_error_code="ThrottlingException",
                                      service_message=CANARY, http_status_code=429)
                provider.complete(SYSTEM, USER, timeout_s=45)
                provider.complete(SYSTEM, USER, timeout_s=45)
            self.provider_errors()
        self.assertEqual(out.getvalue(), "")
        self.assertEqual(err.getvalue(), "")
        loud = [r for r in collect.records if r.levelno >= logging.WARNING]
        self.assertEqual(loud, [])
        for r in collect.records:
            self.assertNotIn(CANARY, r.getMessage())
            self.assertNotIn(USER, r.getMessage())

    def provider_errors(self):
        for exc in (bx.ReadTimeoutError(endpoint_url="https://x"), RuntimeError(CANARY)):
            try:
                BedrockProvider(cfg(), approval(), client=_Raises(exc)).complete(
                    SYSTEM, USER, timeout_s=45)
            except ProviderTimeout:
                pass


if __name__ == "__main__":
    unittest.main()
