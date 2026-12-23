# lez-position-view

A read-only app for [Logos Basecamp](https://github.com/logos-co/logos-basecamp). You enter an
owner address, and it shows that owner's stablecoin position on the Logos Execution Zone (LEZ).
It sends no transactions and signs nothing.

![A position above the minimum](docs/healthy.png)

## What it shows

- **The position**: collateral, projected debt (with the fee so far), required collateral, the
  collateral ratio, and whether the position is safe. The margin is in words: how much is to
  spare, or how much is missing.
- **The protocol**: redemption price, minimum ratio, stability fee, and whether it is frozen.
- **The time**: every figure is dated by the chain's own clock, and the page names the sequencer
  it read from.
- **Exact values**: the integers behind the rounded figures, to copy.

When something is wrong the app says what, and shows no figures: no program configured, a program
address that can't be used, wallet not open, protocol not initialized, position not found, invalid
address, failed read. A stale market price is a notice above the position, because the position
can still be read.

## Build

You need Docker and git. Nothing is installed on your machine.

```sh
scripts/build.sh
```

This runs Nix in a pinned container and writes three files to `dist/`: `stablecoin_position.lgx`
(this app), `stablecoin_module.lgx` (the module it reads through, which Basecamp's catalogue
doesn't have) and `SHA256SUMS`. `flake.lock` pins every input. The packages run on the machine
type that Docker runs: on an Apple silicon Mac that is Linux arm64, not macOS.

On a 14-core Apple silicon Mac the first build took 568 seconds and a rebuild took 60 seconds.
Builds of the same commit with two separate Nix stores gave identical files.

## Install

For Basecamp 0.4.2 on Linux:

1. Install `lez_core` 0.8.1 and a wallet app, for example `lez_wallet_ui` 1.5.0. Both are in the
   Logos catalogue. Then open Package Manager, choose **Install Local Package**, and pick
   `stablecoin_module.lgx` and after it `stablecoin_position.lgx`. These two are unsigned, so
   Basecamp asks you to confirm with **Install anyway**.
2. Close Basecamp and start it again with the program's address set:

   ```sh
   STABLECOIN_PROGRAM_ID=6nAHoNcC2DJhWKXe8zSx7uZHiM2XmavNN4jZPTE43d8X \
   TWAP_ORACLE_PROGRAM_ID=8fLumb9URzazXdU4ytRzCcgzyZD9pecB36QgxwLyMqd9 \
   ./LogosBasecamp.AppImage
   ```

   Those are the public testnet programs that lez-programs lists in its `DEPLOYMENTS.md`.
   Without `TWAP_ORACLE_PROGRAM_ID` the app can't tell whether the market price is stale, and
   says so.
3. Open a wallet in the wallet app. Reads go through it, and its network is the network you
   read. Any wallet will do, including a new empty one.
4. Open **Stablecoin Position** and enter an owner address.

## Test

```sh
scripts/nix.sh nix build path:/src#unit-tests -L   # fixed-point maths and the screen's figures
scripts/test-ui.sh                                 # the app in Basecamp, headless
```

The UI tests start Basecamp 0.4.2 from source with this app, the real `lez_core` and the real
`stablecoin_module`. Only the sequencer is replaced: a small server plays back what a local chain
answered (`tests/fixtures/local-chain.json`). They cover a healthy position, one below the
minimum, no position, no program configured, wallet not open, an invalid address, a stale price, a
frozen protocol and a failed read. The expected figures come from `e2e/read_position.py`, which
decodes the raw accounts itself and shares no code with the app.

```sh
scripts/test-ui.sh --broken
```

This breaks a copy of the screen in five ways, one at a time, and checks that the tests notice
each one.

### Against a local chain

`e2e/local-chain.sh` starts a LEZ sequencer, deploys the token, oracle and stablecoin programs,
and opens one position above the minimum and one below it. It needs `sequencer_service`, `wallet`
and `spel` built from source; its header says how. The program files are downloaded from the
public testnet and checked against the ImageIDs in lez-programs' `DEPLOYMENTS.md`. The sequencer
runs in RISC Zero's dev mode, so its proofs are fake.

```sh
python3 e2e/read_position.py --rpc <url> --program <id> --engine <id> --owner <id>
python3 e2e/record.py <out dir>/chain.json tests/fixtures/local-chain.json
```

### What was checked by hand

On 2026-12-23, with the published Basecamp 0.4.2 AppImage (Linux arm64) and an empty profile:

- It installed the packages that `scripts/build.sh` made and opened the screen
  ([dialog](docs/install.png), [log](docs/basecamp-0.4.2.log)).
- On the local chain, both positions matched `e2e/read_position.py` to the last digit
  ([screen](docs/healthy-exact-values.png), [independent read](docs/healthy-independent-read.json)).
  The [position below the minimum](docs/below-minimum.png) is shown as not safe.
- On the public testnet, the position of owner `HwtLBVZ5AZZ4EG2poVL6VjhtxEK7NvF7CEvTvbxjDR5d`
  matched too. The app also reported that the testnet's market price was 18 days old.
- The [light theme](docs/light.png) and a 620-pixel-wide window.

## Versions

| What | Version |
|---|---|
| Logos Basecamp | 0.4.2 (`12e35064e0342d8be94341efe8768a4fcddb9f19`) |
| logos-module-builder | 0.4.0 |
| stablecoin_module | 0.3.0, from lez-programs `22305f16b9db7dd29d2b17fccd73c0889e3aa5e8`, unmodified |
| lez_core | 0.8.1 (`c4a403de2e8a9eb5b02e51890090b636740956d3`) |
| LEZ sequencer and wallet, for the local chain | 0.4.1 |
| SPEL, for the local chain | 0.8.1 |
| Build image | `nixos/nix:2.31.2`, pinned by digest in `scripts/nix.sh` |

## Limits

- It reads one position at a time, and only if you know the owner's address. It keeps no history
  and doesn't refresh by itself.
- It can't open, change or close a position.
- The program address comes from an environment variable, because that is the only way
  `stablecoin_module` 0.3.0 takes it. The app can't change it.
- It can't open a wallet. You need another app for that.
- Amounts assume 18 decimals, for both tokens. The token program doesn't record decimals. The
  exact integers are always available.
- The stability fee per year is the per-millisecond rate compounded over 365 days, rounded.
- For one projection the program charges at most seven days of fees. If nobody has touched the
  protocol for longer, the debt shown is what the program would charge now, not the full time.
- Tested on Linux arm64 only. The macOS and Linux x86-64 builds have not been tried.
- The light theme was checked with `tests/light-theme.json`, because Basecamp 0.4.2 ships only a
  dark one.
- The packages are unsigned, and nobody has audited this code.

## How it is put together

`src/module_adapter.cpp` is the only file that calls other modules. `src/screen_model.cpp` turns
their replies into the text on the screen, with the integer maths in `src/fixed_point.cpp`.
Amounts stay decimal strings or big integers; no floating point is used on them. `src/qml/` draws
the page with Basecamp's own controls.

`currentGlobalState` has no minimum ratio, fee or frozen flag, so those three come from
`protocolParameters`. The stale price check comes from `redemptionRateUpdateQuote`.

No source file was copied from another project. The page layout follows lez-programs' `apps/token`,
the test for an open wallet follows its `apps/shared/wallet`, and the manifest in
`tests/wallet-opener` follows Basecamp's standalone test fixture.

## License

[MIT](LICENSE-MIT) or [Apache-2.0](LICENSE-APACHE), at your choice.
