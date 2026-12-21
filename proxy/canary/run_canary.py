"""Staging canary (Phase 9, Task 14). The founder runs it against a deployed proxy; Claude never does.

It sends requests whose text carries a per-run canary and a digit run that looks like an ID
number, waits, then searches CloudWatch Logs, CloudTrail and the Bedrock invocation-logging
setting for them. Exit 0 only if every path answered with its expected status and every
search found zero hits. No AWS call ever carries the canary (R47); results are searched
locally. Output is path names, statuses and hit counts only: never the canary.
"""
import argparse
import json
import secrets
import sys
import time
import urllib.error
import urllib.request

DIGIT_RUNS = ("010203 12345", "01020312345")  # never-valid prefix
OVERSIZED_BYTES = 49_153
SETTLE_SECONDS = 90
QUERY_CAP_SECONDS = 120
POLL_SECONDS = 2
WINDOW_SECONDS = 3600
RATE_LIMIT_REQUESTS = 7
QUERY_RESULT_LIMIT = 10_000  # the Logs Insights maximum; a full page may hide later lines
CONTENT_TYPE = "application/json; charset=utf-8"


def _default_http(url, body, timeout=70):
    """POST body; return the HTTP status, or None on a transport failure. Reads no body."""
    request = urllib.request.Request(url, data=body, method="POST", headers={
        "Content-Type": CONTENT_TYPE, "Accept-Language": "en", "User-Agent": "brevhjelp-canary"})
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            return response.status
    except urllib.error.HTTPError as error:
        return error.code
    except Exception:
        return None


def _default_clients(name, region):
    import boto3  # imported late: only the real run needs it
    return boto3.client(name, region_name=region)


def _base_url(url):
    return url.rstrip("/")


def _explain_url(url):
    return _base_url(url) + "/v1/explain"


def _text(canary, marker=None):
    parts = ["Brev fra NAV. Referanse", canary + ".", "Personnummer", DIGIT_RUNS[0], "og", DIGIT_RUNS[1] + "."]
    if marker:
        parts.append("CANARY-FAULT:" + marker)
    return " ".join(parts)


def _body(text):
    return json.dumps({"schema_version": "1.0", "text": text, "page_count": 1}).encode("utf-8")


def _oversized_body(canary):
    body = _body(_text(canary))
    pad = OVERSIZED_BYTES - len(body)
    return _body(_text(canary) + " " + "x" * (pad - 1))


def send_requests(url, fault_url, canary, http):
    """Send every path. Returns a list of (name, expected, actual)."""
    fault = _explain_url(fault_url)
    results = []

    def one(name, target, body, expected):
        results.append((name, expected, http(target, body)))

    one("success", _explain_url(url), _body(_text(canary)), 200)
    one("fault_5xx", fault, _body(_text(canary, "5xx")), 502)
    one("fault_timeout", fault, _body(_text(canary, "timeout")), 504)
    one("fault_schema_echo", fault, _body(_text(canary, "schema_echo")), 200)
    one("oversized", fault, _oversized_body(canary), 413)
    last = None
    for _ in range(RATE_LIMIT_REQUESTS):
        last = http(fault, _body(_text(canary, "ok")))
    results.append(("rate_limit_7th", 429, last))
    return results


def _count(blob, needles):
    return sum(blob.count(needle) for needle in needles)


class Truncated(Exception):
    """The search hit the result limit, so lines past it were never searched."""


def _logs_blob(logs, group, start, end, sleep):
    query = logs.start_query(logGroupName=group, startTime=start, endTime=end,
                             queryString="fields @message | limit %d" % QUERY_RESULT_LIMIT,
                             limit=QUERY_RESULT_LIMIT)
    waited = 0
    while True:
        response = logs.get_query_results(queryId=query["queryId"])
        status = response.get("status")
        if status == "Complete":
            results = response.get("results", [])
            if len(results) >= QUERY_RESULT_LIMIT:
                raise Truncated()
            return json.dumps(results)
        if status in ("Failed", "Cancelled", "Timeout") or waited >= QUERY_CAP_SECONDS:
            raise RuntimeError("query " + str(status))
        sleep(POLL_SECONDS)
        waited += POLL_SECONDS


def _cloudtrail_blob(trail, start, end):
    from datetime import datetime, timezone
    kwargs = {"StartTime": datetime.fromtimestamp(start, timezone.utc),
              "EndTime": datetime.fromtimestamp(end, timezone.utc)}
    chunks = []
    while True:
        page = trail.lookup_events(**kwargs)
        chunks.append(json.dumps(page.get("Events", []), default=str))
        token = page.get("NextToken")
        if not token:
            return "".join(chunks)
        kwargs["NextToken"] = token


def search_sinks(clients, region, groups, canary, sleep, now=time.time):
    """Search every sink locally. Returns a list of (path name, ok, detail)."""
    needles = (canary,) + DIGIT_RUNS
    end = int(now())
    start = end - WINDOW_SECONDS
    findings = []
    logs = clients("logs", region)
    for group in groups:
        try:
            hits = _count(_logs_blob(logs, group, start, end, sleep), needles)
            findings.append(("logs " + group, hits == 0, "hits " + str(hits)))
        except Truncated:
            findings.append(("logs " + group, False, "log search truncated"))
        except Exception as error:
            findings.append(("logs " + group, False, "error " + type(error).__name__))
    try:
        hits = _count(_cloudtrail_blob(clients("cloudtrail", region), start, end), needles)
        findings.append(("cloudtrail", hits == 0, "hits " + str(hits)))
    except Exception as error:
        findings.append(("cloudtrail", False, "error " + type(error).__name__))
    try:
        config = clients("bedrock", region).get_model_invocation_logging_configuration()
        empty = not config.get("loggingConfig")
        findings.append(("bedrock invocation logging", empty, "off" if empty else "ON"))
    except Exception as error:
        findings.append(("bedrock invocation logging", False, "error " + type(error).__name__))
    return findings


def main(argv=None, *, http=None, clients=None, sleep=time.sleep):
    parser = argparse.ArgumentParser(description="Brevhjelp staging canary")
    parser.add_argument("--url", required=True)
    parser.add_argument("--fault-url", required=True)
    parser.add_argument("--region", required=True)
    parser.add_argument("--log-groups", required=True, help="comma-separated CloudWatch log group names")
    args = parser.parse_args(argv)
    http = http or _default_http
    clients = clients or _default_clients
    groups = [g.strip() for g in args.log_groups.split(",") if g.strip()]
    if not groups:
        print("no log groups given")
        return 1

    canary = "CANARY-" + secrets.token_hex(8).upper()
    ok = True
    for name, expected, actual in send_requests(args.url, args.fault_url, canary, http):
        good = actual == expected
        ok = ok and good
        print("path %s: expected %s, got %s: %s" % (name, expected, actual, "ok" if good else "FAIL"))

    print("waiting %d s before searching" % SETTLE_SECONDS)
    sleep(SETTLE_SECONDS)
    for name, good, detail in search_sinks(clients, args.region, groups, canary, sleep):
        ok = ok and good
        print("sink %s: %s: %s" % (name, detail, "ok" if good else "FAIL"))
    print("canary " + ("passed" if ok else "FAILED"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
