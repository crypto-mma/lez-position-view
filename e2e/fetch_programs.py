#!/usr/bin/env python3
"""Download the deployed LEZ program binaries from the public testnet.

The local chain runs the same bytes as the public testnet deployment, so nothing has to be
compiled with the RISC Zero guest toolchain (its Linux image is amd64 only). Only public reads
are made. local-chain.sh then checks each file against the ImageID that lez-programs publishes
in DEPLOYMENTS.md.

The testnet stores a program without the RISC Zero kernel that every program is packed with, so
the kernel is taken from its published crate and put back. The ImageID covers both parts.

usage: fetch_programs.py <output dir> [sequencer url]
"""
import hashlib
import io
import json
import pathlib
import sys
import tarfile
import urllib.request

# Program account ids from lez-programs DEPLOYMENTS.md, "Testnet (LEZ v0.4.1)".
PROGRAMS = {
    "token": "FWX7CEBW3fkYDYgrJUVvuhDgEP1XEk7QmnVkAjAbaK2Y",
    "twap_oracle": "8fLumb9URzazXdU4ytRzCcgzyZD9pecB36QgxwLyMqd9",
    "stablecoin": "6nAHoNcC2DJhWKXe8zSx7uZHiM2XmavNN4jZPTE43d8X",
}
# The program loader's own account. Headers and segments are its actor states.
LOADER = "JAQ5MVHbCkSYRzXunsrNuM2m1LS859PGveHfoYPAmcvZ"
KERNEL_CRATE = "https://static.crates.io/crates/risc0-zkos-v1compat/risc0-zkos-v1compat-2.2.3.crate"
KERNEL_CRATE_SHA256 = "b8b0b598ba7946354b10ca5c56e382de801e6c7fce9fccad0396ec436bc5072b"
KERNEL_PATH = "risc0-zkos-v1compat-2.2.3/elfs/v1compat.elf"
ALPHABET = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"


def base58(raw):
    number, text = int.from_bytes(raw, "big"), ""
    while number:
        number, digit = divmod(number, 58)
        text = ALPHABET[digit] + text
    return "1" * (len(raw) - len(raw.lstrip(b"\0"))) + text


def loader_state(url, account):
    body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "getAccount", "params": [account]})
    request = urllib.request.Request(
        url, body.encode(), {"content-type": "application/json", "user-agent": "curl"})
    with urllib.request.urlopen(request, timeout=60) as reply:
        return bytes(json.load(reply)["result"]["data"]["actor_states"][LOADER])


def program(url, header_account):
    header = loader_state(url, header_account)
    assert len(header) == 66 and header[0] == 0, "not a program header"
    image_id, segment, code = header[1:33].hex(), header[33:65], b""
    while segment:
        state = loader_state(url, base58(segment))
        assert state[0] == 1, "not a program segment"
        size = int.from_bytes(state[1:5], "little")
        code += state[5:5 + size]
        rest = state[5 + size:]
        segment = rest[1:33] if rest[0] == 1 else None
    return image_id, code


def kernel():
    request = urllib.request.Request(KERNEL_CRATE, headers={"user-agent": "curl"})
    with urllib.request.urlopen(request, timeout=60) as reply:
        crate = reply.read()
    assert hashlib.sha256(crate).hexdigest() == KERNEL_CRATE_SHA256, "unexpected kernel crate"
    with tarfile.open(fileobj=io.BytesIO(crate)) as archive:
        return archive.extractfile(KERNEL_PATH).read()


def with_length(data):
    return len(data).to_bytes(4, "little") + data


def packed(user_elf, kernel_elf):
    """RISC Zero's R0BF file: format 1, one header saying ABI "V1Compat 1.0.0", user, kernel."""
    abi = b"\x00\x00\x051.0.0"
    header = (1).to_bytes(4, "little") + with_length(abi)
    return b"R0BF" + (1).to_bytes(4, "little") + with_length(header) + with_length(user_elf) + kernel_elf


def main():
    out = pathlib.Path(sys.argv[1])
    url = sys.argv[2] if len(sys.argv) > 2 else "https://testnet.lez.logos.co/"
    out.mkdir(parents=True, exist_ok=True)
    kernel_elf = kernel()
    for name, account in PROGRAMS.items():
        image_id, code = program(url, account)
        (out / f"{name}.bin").write_bytes(packed(code, kernel_elf))
        (out / f"{name}.image-id").write_text(image_id + "\n")
        print(f"{name}: {len(code)} bytes, header says ImageID {image_id}")


if __name__ == "__main__":
    main()
