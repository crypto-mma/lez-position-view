#!/usr/bin/env python3
"""Work out a position from the raw chain bytes, without this app or stablecoin_module.

Reads the accounts over the sequencer's JSON-RPC, decodes them by hand (Borsh, field order from
lez-programs artifacts/stablecoin-idl.json) and repeats the projection that the program
documents. Used to check the numbers on the screen, so it shares no code with the app. The app
compounds rates by repeated squaring of integers; here it is logarithms with 80 digits.

usage: read_position.py --rpc URL --program ID --engine ID --owner ID [--at MS]

--at evaluates the same accounts at another chain time, for comparing with a screen that was
read a moment earlier. Prints JSON.
"""
import argparse
import json
import struct
import urllib.request
from decimal import ROUND_CEILING, Decimal, getcontext

CLOCK = "4BdcjoXkq786TMWcBGGHqcxeLYMZmn17rL4eM9ZyRWNT"
ONE = 10**27
MAXIMUM_WINDOW_MS = 604_800_000  # the program charges at most seven days per projection
DAY_MS = 86_400_000
getcontext().prec = 80


def states(url, account):
    body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "getAccount", "params": [account]})
    request = urllib.request.Request(
        url, body.encode(), {"content-type": "application/json", "user-agent": "curl"})
    with urllib.request.urlopen(request, timeout=60) as reply:
        result = json.load(reply)["result"]
    return {k: bytes(v) for k, v in result["data"]["actor_states"].items()} if result else {}


def base58(data):
    number, text = int.from_bytes(data, "big"), ""
    while number:
        number, digit = divmod(number, 58)
        text = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"[digit] + text
    return "1" * (len(data) - len(data.lstrip(b"\0"))) + text


class Borsh:
    def __init__(self, data):
        self.data, self.at = data, 0

    def take(self, size):
        self.at += size
        return self.data[self.at - size:self.at]

    def uint(self, size):
        return int.from_bytes(self.take(size), "little")


def read_engine(data):
    b = Borsh(data)
    assert b.uint(1) == 0, "not an engine"
    b.take(3 * 32)  # admin, freeze authority, token program
    engine = {"pair": b.take(2 * 32)}  # the stablecoin's and the collateral's definition
    engine["oracle"], engine["oracle_program"] = base58(b.take(32)), base58(b.take(32))
    engine["fee"] = b.uint(16)
    b.take(2 * 16)  # controller gains
    engine["minimum_ratio"] = b.uint(16)
    b.uint(8)  # milliseconds between rate updates
    engine["maximum_price_age_ms"] = b.uint(8)
    engine["frozen"] = b.uint(1) == 1
    b.take(2 * 16)  # minimum debt, debt ceiling
    engine["accumulator"], engine["accrued_at"] = b.uint(16), b.uint(8)
    b.uint(16)  # total normalized debt
    engine["price"], engine["price_rate"] = b.uint(16), b.uint(16)
    b.take(16)  # controller integral term
    engine["price_set_at"] = b.uint(8)
    return engine


def read_position(data):
    b = Borsh(data)
    assert b.uint(1) == 1, "not a position"
    b.take(2 * 32)  # token program, collateral definition
    return {"collateral": b.uint(16), "normalized_debt": b.uint(16)}


def read_market_price(data, pair):
    b = Borsh(data)
    assert b.uint(1) == 2 and b.take(2 * 32) == pair, "not the price of this stablecoin"
    return {"price": b.uint(16) * ONE >> 64, "set_at": b.uint(8)}


def yearly_change(rate):
    """What a rate per millisecond comes to in 365 days, as a fraction."""
    return ((Decimal(rate) / ONE).ln() * 365 * DAY_MS).exp() - 1


def estimate(covered, need, fee, rate, minimum_ratio):
    """The position later on, if both rates stay and every millisecond is charged."""
    pace = (Decimal(fee) / ONE).ln() + (Decimal(rate) / ONE).ln()
    out = {"ratioAfterDays": {
        days: int(Decimal(covered * minimum_ratio) / need / (pace * days * DAY_MS).exp())
        for days in (1, 7, 30, 90)}}
    if covered <= need:
        out["minimumAfterMs"] = 0
    elif pace > 0:
        wait = (Decimal(covered) / need).ln() / pace
        out["minimumAfterMs"] = int(wait.to_integral_value(ROUND_CEILING))
    return out


def project(anchor, rate, since, now):
    left = min(max(now - since, 0), MAXIMUM_WINDOW_MS)
    factor, base = ONE, rate
    while left:
        if left & 1:
            factor = factor * base // ONE
        base = base * base // ONE
        left >>= 1
    return anchor * factor // ONE


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    for name in ("rpc", "program", "engine", "owner"):
        parser.add_argument("--" + name, required=True)
    parser.add_argument("--at", type=int)
    args = parser.parse_args()

    engine = read_engine(states(args.rpc, args.engine)[args.program])
    _, clock = struct.unpack("<QQ", next(iter(states(args.rpc, CLOCK).values())))
    at = args.at or clock
    price = project(engine["price"], engine["price_rate"], engine["price_set_at"], at)
    out = {
        "chainTimeMs": at,
        "redemptionPrice": price,
        "redemptionRatePerMillisecond": engine["price_rate"],
        "redemptionRateYearly": f"{yearly_change(engine['price_rate']):.12f}",
        "minimumRatio": engine["minimum_ratio"],
        "feePerMillisecond": engine["fee"],
        "feeYearly": f"{yearly_change(engine['fee']):.12f}",
        "frozen": engine["frozen"],
        "position": None,
    }

    oracle = states(args.rpc, engine["oracle"]).get(engine["oracle_program"])
    if oracle:
        market = read_market_price(oracle, engine["pair"])
        out["marketPrice"], out["marketPriceAgeMs"] = market["price"], at - market["set_at"]

    owner = states(args.rpc, args.owner).get(args.program)
    if owner:
        position = read_position(owner)
        accumulator = project(engine["accumulator"], engine["fee"], engine["accrued_at"], at)
        need = position["normalized_debt"] * accumulator * price * engine["minimum_ratio"]
        covered = position["collateral"] * ONE**3
        required = -(-need // ONE**3)
        out["position"] = {
            "collateral": position["collateral"],
            "debt": position["normalized_debt"] * accumulator // ONE,
            "required": required,
            "margin": abs(position["collateral"] - required),
            "atOrAboveMinimum": covered >= need,
        }
        if need:
            out["estimate"] = estimate(
                covered, need, engine["fee"], engine["price_rate"], engine["minimum_ratio"])
    # Integers as strings: they are larger than a JSON number holds safely.
    print(json.dumps(json.loads(json.dumps(out), parse_int=str), indent=1))


if __name__ == "__main__":
    main()
