#!/bin/sh
# Prints an xcodebuild destination for the first available iPhone simulator on iOS 17+.
set -eu
xcrun simctl list devices available -j | /usr/bin/python3 -c '
import json, sys
data = json.load(sys.stdin)
for runtime, devices in sorted(data["devices"].items()):
    if "iOS" not in runtime:
        continue
    ver = runtime.rsplit("iOS-", 1)[-1].split("-")
    if int(ver[0]) < 17:
        continue
    for d in devices:
        if d["name"].startswith("iPhone") and d.get("isAvailable", True):
            print("platform=iOS Simulator,id=" + d["udid"])
            sys.exit(0)
sys.exit("no available iPhone simulator with iOS >= 17")
'
