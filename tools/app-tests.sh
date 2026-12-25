#!/bin/sh
# Runs the tests of the app and of DocumentCore on the iPhone 17 simulator, on this Mac (CI is
# Linux only).
# Usage: tools/app-tests.sh package|unit|snapshots|ui|release|all
# Exits 1 when a suite fails, runs zero tests, has no readable result or cannot start. Each run gets its own folder under
# build/test-results/ with the .xcresult bundles and the mock-proxy logs. The three newest stay.
# Xcode's build files go to build/xcode, so they leave with the folder they were made in.
# Does not start with less than 15 GB free: a full disk breaks more than a test run.
# To save new snapshot pictures: TEST_RUNNER_RECORD_SNAPSHOTS=1 tools/app-tests.sh snapshots
# (that run always fails; look at the pictures, then run again without it).
# `redraws` in the last lines: how often a picture differed as little as the glass of a bar button
# does, and was drawn again. They do not fail the run. The result bundle names them as warnings.
# `release` builds the app that ships and looks for the debug code in it (App/Debug).
# `ui` needs ports 8787 and 8788 free and proxy/.venv; it starts and stops the mock proxy.
set -eu

case "${1:-}" in
  package) suites="DocumentCore" ;;
  unit) suites="AppTests" ;;
  snapshots) suites="SnapshotTests" ;;
  ui) suites="AppUITests" ;;
  release) suites="Release" ;;
  all) suites="DocumentCore AppTests SnapshotTests AppUITests Release" ;;
  *) echo "usage: tools/app-tests.sh package|unit|snapshots|ui|release|all" >&2; exit 2 ;;
esac

cd "$(dirname "$0")/.."
destination="platform=iOS Simulator,name=iPhone 17"
python="proxy/.venv/bin/python"
build="$PWD/build/xcode"
results="$PWD/build/test-results/$(date +%Y%m%d-%H%M%S)-$$"

free_mb="$(df -m . | awk 'NR==2 {print $4}')"
case "$free_mb" in
  "" | *[!0-9]*) echo "error: cannot tell how much of this disk is free" >&2; exit 1 ;;
esac
if [ "$free_mb" -lt 15360 ]; then
  echo "error: only $((free_mb / 1024)) GB free on this disk; a test run needs 15" >&2
  exit 1
fi

proxy_pids=""
stop_proxies() {
  for pid in $proxy_pids; do
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
  done
}
trap stop_proxies EXIT
trap 'exit 130' INT TERM HUP

listeners() {
  lsof -nP -t -iTCP:"$1" -sTCP:LISTEN 2>/dev/null || true
}

# Checked before anything runs: the tests must never talk to someone else's server.
case " $suites " in
  *" AppUITests "*)
    [ -x "$python" ] || { echo "error: $python not found (the proxy's virtual environment)" >&2; exit 1; }
    for port in 8787 8788; do
      pids="$(listeners "$port" | paste -sd, -)"
      [ -z "$pids" ] || {
        echo "error: port $port is already in use (process $pids). Stop it, then run again." >&2
        exit 1
      }
    done
    ;;
esac

# start_proxy PORT [flags]: returns once our own process answers /health.
start_proxy() {
  port=$1
  shift
  log="$results/proxy-$port.log"
  PYTHONPATH=proxy "$python" -m brevhjelp_proxy.local \
    --provider fixture --port "$port" --no-rate-limit "$@" >"$log" 2>&1 &
  pid=$!
  proxy_pids="$proxy_pids $pid"
  tries=0
  while [ "$tries" -lt 50 ] && kill -0 "$pid" 2>/dev/null; do
    if [ "$(listeners "$port")" = "$pid" ] &&
      curl -fsS --noproxy '*' --max-time 2 "http://127.0.0.1:$port/health" >/dev/null 2>&1; then
      return 0
    fi
    tries=$((tries + 1))
    sleep 0.2
  done
  echo "error: the mock proxy did not start on port $port:" >&2
  cat "$log" >&2
  return 1
}

# Two numbers: the tests that ran (skipped ones do not count), and the pictures that were drawn
# again, each a warning from SnapshotTests/Support/Snapshot.swift. Or `unreadable` when the result
# cannot be read.
read_result() {
  xcrun xcresulttool get test-results summary --path "$1" 2>/dev/null |
    python3 -c 'import json, sys
d = json.load(sys.stdin)
print(d["passedTests"] + d["failedTests"] + d["expectedFailures"],
      sum("is drawn again: " in w["message"] for w in d.get("runtimeWarnings", [])))' 2>/dev/null ||
    echo unreadable
}

# Sets `verdict`. With the code of App/Debug in it, the app would take a letter from outside.
#
# The names of its types are looked for as well as its BH_ keys: the compiler makes a text of up to
# 15 characters part of the instructions, where nobody finds it.
check_release() {
  binary="$build/Build/Products/Release-iphoneos/Brevhjelp.app/Brevhjelp"
  status=0
  xcodebuild build -quiet -project Brevhjelp.xcodeproj -scheme Brevhjelp -configuration Release \
    -destination "generic/platform=iOS" -derivedDataPath "$build" \
    CODE_SIGNING_ALLOWED=NO || status=$?
  names="$(cat App/Debug/*.swift |
    grep -oE 'BH_[A-Z_]+|(struct|class|enum|actor) Debug[A-Za-z]+' | sed 's/.* //' | sort -u)" || true
  if [ "$status" -ne 0 ]; then
    verdict="FAILED (xcodebuild exit $status)"
  elif [ -z "$names" ]; then
    verdict="FAILED (no names in App/Debug)"
  # A text that has to be there: this is our app, and `strings` can read it.
  elif [ "$(strings -a "$binary" | grep -cF BHExplainEndpoint)" -eq 0 ]; then
    verdict="FAILED (cannot read the app)"
  else
    found="$(strings -a "$binary" | grep -oF "$names" | sort -u | paste -sd, - | sed 's/,/, /g')"
    if [ -n "$found" ]; then
      verdict="FAILED (debug code in the app: $found)"
    else
      verdict="none of $(echo "$names" | wc -l | tr -d ' ') debug names in the app, passed"
      return 0
    fi
  fi
  return 1
}

# Leaves this run and the two newest others. Looks only at folders with the name of a run.
remove_old_results() {
  for run in "${results%/*}"/[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]-*; do
    [ "$run" = "$results" ] || printf '%s\n' "$run"
  done | sort -r | tail -n +3 | while IFS= read -r run; do rm -rf "$run"; done
}

mkdir -p "$results"
summary=""
failed=0
for suite in $suites; do
  # A proxy that does not start fails its suite; the summary of the others is still printed.
  if [ "$suite" = AppUITests ] &&
    ! { start_proxy 8787 && start_proxy 8788 --delay-s 6; }; then
    failed=1
    summary="$summary
$suite: FAILED (not run: the mock proxy did not start)"
    continue
  fi
  echo "== $suite"
  if [ "$suite" = Release ]; then
    check_release || failed=1
    summary="$summary
$suite: $verdict"
    continue
  fi
  result="$results/$suite.xcresult"
  case "$suite" in
    DocumentCore) set -- -scheme DocumentCore-Package; folder="DocumentCore" ;;
    *) set -- -project Brevhjelp.xcodeproj -scheme "$suite"; folder="." ;;
  esac
  # No diagnostics after a failure: they are about 2000 files with the logs of the whole simulator,
  # and nobody can look through all of them for an ID number.
  status=0
  (cd "$folder" && xcodebuild test -quiet "$@" -destination "$destination" \
    -derivedDataPath "$build" -parallel-testing-enabled NO -collect-test-diagnostics never \
    -resultBundlePath "$result") || status=$?
  numbers="$(read_result "$result")"
  count="${numbers% *}"
  verdict=passed
  if [ "$count" = unreadable ]; then
    verdict="FAILED (result unreadable)"
    [ "$status" -eq 0 ] || verdict="FAILED (xcodebuild exit $status; result unreadable)"
    failed=1
  elif [ "$status" -ne 0 ]; then
    verdict="$count tests, FAILED (xcodebuild exit $status)"
    failed=1
  elif [ "$count" -eq 0 ]; then
    verdict="$count tests, FAILED (zero tests ran)"
    failed=1
  else
    verdict="$count tests, passed"
  fi
  if [ "$suite" = SnapshotTests ] && [ "$count" != unreadable ]; then
    verdict="$verdict; ${numbers#* } redraws"
  fi
  summary="$summary
$suite: $verdict
  $result"
done
remove_old_results

echo
echo "Suites run:$summary"
exit "$failed"
