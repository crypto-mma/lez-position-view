#!/usr/bin/env python3
"""Record what a sequencer answers about one stablecoin deployment, for the UI tests.

usage: record.py <chain.json> <output.json>

chain.json is what local-chain.sh writes. The recording holds the raw replies, and under
"expected" the numbers that read_position.py works out from the same chain at the recorded
chain time. Nothing in it comes from this app.
"""
import json
import pathlib
import subprocess
import sys
import urllib.request

import read_position

METHODS = ["getLastBlockId", "getProgramIds", "getChannelId", "getZoneId", "checkHealth"]


def call(url, method, params=()):
    body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": method, "params": list(params)})
    request = urllib.request.Request(
        url, body.encode(), {"content-type": "application/json", "user-agent": "curl"})
    with urllib.request.urlopen(request, timeout=60) as reply:
        return json.load(reply).get("result")


def main():
    chain = json.loads(pathlib.Path(sys.argv[1]).read_text())
    accounts = [read_position.CLOCK, chain["engine"], chain["oracle"], *chain["owners"].values()]
    recording = {
        "about": "Raw sequencer replies from the local chain that e2e/local-chain.sh sets up.",
        "stablecoinProgram": chain["stablecoinProgram"],
        "twapOracleProgram": chain["twapOracleProgram"],
        "engine": chain["engine"],
        "clock": read_position.CLOCK,
        "owners": chain["owners"],
        "replies": {method: call(chain["rpc"], method) for method in METHODS},
        "accounts": {account: call(chain["rpc"], "getAccount", [account]) for account in accounts},
        "expected": {},
    }
    clock = next(iter(recording["accounts"][read_position.CLOCK]["data"]["actor_states"].values()))
    at = str(int.from_bytes(bytes(clock[8:16]), "little"))
    for name, owner in chain["owners"].items():
        recording["expected"][name] = json.loads(subprocess.check_output([
            sys.executable, read_position.__file__, "--rpc", chain["rpc"], "--at", at,
            "--program", chain["stablecoinProgram"], "--engine", chain["engine"], "--owner", owner]))
    pathlib.Path(sys.argv[2]).write_text(json.dumps(recording) + "\n")


if __name__ == "__main__":
    main()
