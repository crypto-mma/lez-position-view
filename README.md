# lez-position-view

A read-only app for [Logos Basecamp](https://github.com/logos-co/logos-basecamp). It finds the
stablecoin positions of your open wallet on the Logos Execution Zone (LEZ), or shows the position
at an address that you enter. It sends no transactions and signs nothing.

![A position on the public testnet, above the minimum, with a warning about the market price](docs/testnet.png)

This is a real read of the public testnet on 2026-12-23, in the published Basecamp 0.4.2. The
market price there was 19 days old, and the app says so.

A position is collateral that someone locked in the stablecoin program to borrow stablecoins
against it. The program sets a minimum ratio of collateral to debt. The debt grows with a fee, so
a position can fall below the minimum although its owner does nothing.

## What this covers

Logos publishes requests for software it would like to see built. One of them,
[RFP-033](https://github.com/logos-co/rfp/blob/master/RFPs/RFP-033-stablecoin-ui.md), asks for a
complete app to manage these positions. This repository is a small, read-only part of that. It is
an independent project: Logos hasn't commissioned or approved it.

It covers parts of four of the request's eleven technical points:

- **Listing positions (point 3)**: the positions of the open wallet's public accounts, each with its
  state and ratio. Opening one shows its collateral, debt with the fee, and margin. It reads no
  private accounts and at most 20 public ones.
- **The protocol's state (point 5)**: market price, redemption price, redemption rate and stability
  fee per year, minimum ratio, and whether the protocol is frozen. The market price's age is shown
  once the price is too old, because the module gives it only then. There are no actions here to
  turn off.
- **The ratio over time (point 7)**: for the position on screen, the ratio after 1, 7, 30 or 90 days
  at the present redemption rate and fee, and when it reaches the minimum if that is within 90 days.
- **The risk of a position (point 8)**: its ratio, the minimum and the margin between them. There
  is no warning level of your own to set.

The request wants listing and projections to come from a module that every app shares.
`stablecoin_module` 0.3.0 has neither, so here they are [this app's own](#what-this-app-works-out-itself).

It does **not** cover the rest. Among other things, it lacks:

- opening a position, adding or withdrawing collateral, borrowing, repaying and closing
- turning off the actions that the program would reject, a trial run of a transaction before it is
  sent, and a report when one fails
- recovering positions from the wallet's seed
- a preview before an action
- what happened to a liquidated position
- private accounts, which the request wants as the default
- a module catalogue to install from, and designs

[DECISIONS.md](DECISIONS.md) gives the reasons for the main choices, and [PRIVACY.md](PRIVACY.md)
says who learns what from each read.

## What it shows

- **Your positions**: press **Find my positions**, and the app asks about the public accounts of the
  open wallet, one by one. It asks about none of them before that, because the node can tell from
  the questions which accounts belong together. A failed read is listed as failed, not as an account
  without a position. Choosing one opens it.
- **The owner**: whose position it is, above the figures. The figures disappear as soon as the
  address in the field is a different one, until you press **Show position**.
- **The position**: collateral, projected debt (with the stability fee), required collateral, the
  collateral ratio, and whether the position is above, exactly at or below the minimum. The margin
  is in words: how much is to spare, or how much is missing. The minimum is the only line the
  protocol draws, so the app doesn't call a position safe.
- **An estimate**: the ratio after 1, 7, 30 or 90 days if nothing changes, and when the position
  would reach the minimum.
- **The protocol**: redemption price, redemption rate, market price, minimum ratio, stability fee,
  and whether it is frozen.
- **The time**: every figure is dated by the chain's own clock. The page warns when that clock is
  more than 10 minutes from your computer's, and names the wallet's sequencer.
- **Exact values**: the integers behind the rounded figures, to copy.

When something is wrong the app says what, and shows no position figures: no program configured, a
program address that can't be used, wallet not open, protocol not initialized, position not found,
invalid address, failed read. A stale market price is a notice above the position, because the
position can still be read.

### What this app works out itself

A position's own figures come from `stablecoin_module`, as they are or after one division or
subtraction. These three don't, and the screen says so beside each one:

| What | How | What would replace it |
|---|---|---|
| The list of positions | `lez_core.list_accounts`, then `positionAccount` for each public account, and `positionHealth` where there is a position | a call in `stablecoin_module` that lists positions; 0.3.0 has none |
| The two yearly rates | The module gives rates per millisecond, as integers where 10^27 is 1. The app compounds them over 365 days and cuts the result to two decimals | a yearly rate from `redemptionPriceState` and `protocolParameters`; 0.3.0 gives none |
| The estimate | Each millisecond multiplies the required collateral by the stability fee and by the redemption rate. The app uses integers and rounds against the owner | a call in `stablecoin_module` that projects a position; 0.3.0 has none |

The estimate assumes that both rates stay as they are and that someone updates the protocol at
least every 7 days. The rate will change, because the program sets a new one when it is updated with
a market price. The 7 days matter because the program counts at most 7 days per update. If nobody
updates it for 30 days, its figures stop after the seventh, and the next update charges 7 days, not
30. The estimate counts every day.

## Build

You need Docker and git. Clone the repository: in a ZIP download the scripts can't list its files.

```sh
git clone https://github.com/crypto-mma/lez-position-view
cd lez-position-view
```

Then build the packages. Nothing is installed on your machine itself. The build and the tests
leave a Docker volume of about 10 GB, which `docker volume rm logosview-nix` removes.

```sh
scripts/build.sh
```

This runs Nix in a pinned container and writes three files to `dist/`: `stablecoin_position.lgx`
(this app), `stablecoin_module.lgx` (the module it reads through, which Basecamp's catalogue
doesn't have) and `SHA256SUMS`. `flake.lock` pins every input. The packages run on the machine
type that Docker runs: on an Apple silicon Mac that is Linux arm64, not macOS. They contain other
people's code without its notices, so read [THIRD_PARTY.md](THIRD_PARTY.md) before you pass them on.

On a 14-core Apple silicon Mac the first build took 568 seconds and a rebuild took 60 seconds.
Builds of the same commit with two separate Nix stores gave identical files.

### Platforms

| Platform | State |
|---|---|
| Linux arm64 | built, tested, and checked by hand |
| Linux x86-64 | not checked by hand; the Tests workflow says whether the tests pass |
| macOS arm64 | nobody has opened the app there; the Tests workflow says whether the packages build |

The Tests workflow (`.github/workflows/tests.yml`) runs the unit and UI tests on Linux arm64 and
x86-64 for each pull request and each push to `main`. On macOS arm64 it builds the packages and runs
the unit tests, but no UI tests. It uploads nothing. The repository's Actions tab has the results.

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
   ./LogosBasecamp-Desktop-v0.4.2-12e350-aarch64.AppImage
   ```

   On x86-64 the file name ends in `x86_64.AppImage`. The two addresses are the public testnet
   programs that lez-programs lists in its `DEPLOYMENTS.md`. Without `TWAP_ORACLE_PROGRAM_ID` the
   app can't tell whether the market price is stale, and says so.
3. Open a wallet in the wallet app. Reads go through it, and its network is the network you
   read. Any wallet will do, including a new empty one.
4. Open **Stablecoin Position**. Press **Find my positions**, or enter an owner address.

## Test

```sh
scripts/nix.sh nix build path:/src#unit-tests -L   # fixed-point maths and the screen's figures
scripts/test-ui.sh                                 # the app in Basecamp, headless
```

The UI tests start Basecamp 0.4.2 from source with this app, the real `lez_core` and the real
`stablecoin_module`. Only the sequencer is replaced: a small server plays back what a local chain
answered (`tests/fixtures/local-chain.json`). They cover a position above the minimum, one below it
and one exactly at it, another address typed over a position on screen, no position, no program
configured, wallet not open, an invalid address, a stale price, a rising and a falling redemption
price, a chain clock in the future, a frozen protocol and a failed read. For the estimate they cover
all four periods and a position that reaches the minimum. For the list they cover no accounts (with a
reply put in place by hand), no positions, two positions, a failed read, more accounts than it reads,
and that no account is read before the button is pressed.

The expected figures come from `e2e/read_position.py`, which decodes the raw accounts itself and
shares no code with the app. It works out the yearly rates and the estimate with logarithms, where
the app multiplies integers.

```sh
scripts/test-ui.sh --broken
```

This breaks a copy of the screen in fifteen ways, one at a time, and checks that the tests notice
each one.

### Against a local chain

`e2e/local-chain.sh` starts a LEZ sequencer, deploys the token, oracle and stablecoin programs,
and opens three positions: well above the minimum, just above it and below it. The market price is
about 0.9375 and the redemption price 1, so the program itself sets a redemption rate.

The script needs `sequencer_service`, `wallet` and [`spel`](https://github.com/logos-co/spel) built
from source; its header says how. The program files are downloaded from the public testnet and
checked against the ImageIDs in lez-programs' `DEPLOYMENTS.md`. The sequencer runs in RISC Zero's
dev mode, so its proofs are fake.

`python3 e2e/record.py <out dir>/chain.json tests/fixtures/local-chain.json` records its answers
for the UI tests.

### Against the public testnet

This reads the position in the screenshot at the top without the app or `stablecoin_module`. It
needs only Python 3:

```sh
python3 e2e/read_position.py --rpc https://testnet.lez.logos.co/ \
  --program 6nAHoNcC2DJhWKXe8zSx7uZHiM2XmavNN4jZPTE43d8X \
  --engine HumR7fcrcb9K8g4GrvDxARkiFJhL8QtvSfJSFUhoe5N3 \
  --owner HwtLBVZ5AZZ4EG2poVL6VjhtxEK7NvF7CEvTvbxjDR5d
```

### What was checked by hand

On 2026-12-23 (UTC), with the published Basecamp 0.4.2 AppImage (Linux arm64):

- It installed the packages that `scripts/build.sh` made into an empty profile and opened the screen
  ([dialog](docs/install.png), [excerpt of the log](docs/basecamp-0.4.2.log)).
- On the public testnet, the position in the screenshot at the top matched `e2e/read_position.py`
  to the last digit, and so did the estimate and the yearly rates as shown
  ([screen](docs/testnet-exact-values.png), [independent read](docs/testnet-independent-read.json)).
- On the local chain, a position just above the minimum matched in the same way
  ([screen](docs/estimate.png), [independent read](docs/estimate-independent-read.json)).
- The list there read 20 of the wallet's 26 public accounts and said so ([list](docs/list.png),
  [a chosen position](docs/position.png)). With one account made unreadable, it said that too
  ([failed read](docs/failed-read.png)).
- [The protocol's state](docs/protocol.png), a position [below the minimum](docs/below-minimum.png),
  the [light theme](docs/light.png) and a 620-pixel-wide window.

## Versions

| What | Version |
|---|---|
| Logos Basecamp | 0.4.2 (`12e35064e0342d8be94341efe8768a4fcddb9f19`) |
| logos-module-builder | 0.4.0 |
| stablecoin_module | 0.3.0, from lez-programs `22305f16b9db7dd29d2b17fccd73c0889e3aa5e8`, unmodified |
| lez_core | 0.8.1 (`c4a403de2e8a9eb5b02e51890090b636740956d3`) |
| LEZ sequencer and wallet, for the local chain | 0.4.1 |
| [SPEL](https://github.com/logos-co/spel), for the local chain | 0.8.1 |
| Build image | `nixos/nix:2.31.2`, pinned by digest in `scripts/nix.sh` |

## Limits

- The list reads the first 20 public accounts that the wallet gives, one after the other. It keeps no
  history and doesn't refresh by itself.
- When `lez_core` can't list the wallet's accounts, it gives an empty list. The app can't tell that
  from a wallet without accounts, and says so.
- It can't open, change or close a position.
- Public accounts only. `stablecoin_module` 0.3.0 reads no private accounts, and the program has no
  private positions yet.
- The program address comes from an environment variable, because that is the only way
  `stablecoin_module` 0.3.0 takes it. The app can't change it.
- It can't open a wallet. You need another app for that.
- Amounts assume 18 decimals, for both tokens. The token program doesn't record decimals. The
  exact integers are always available.
- The estimate goes no further than 90 days. It is what the present rates come to, not a forecast.
- For one projection the program counts at most seven days, for the fee and for the redemption
  price. If nobody has updated the protocol for longer, the figures are what the program would use
  now, not the full time.
- A sequencer that accepts the connection and never answers keeps the page waiting for about 40
  seconds. You can't cancel that.
- The page names the sequencer in the wallet's settings. If a wallet app runs `lez_core`'s built-in
  sequencer instead, the reads come from that one and the name is wrong. This is from reading the
  source, not from a test.
- Checked by hand on Linux arm64 only.
- The light theme was checked with `tests/light-theme.json`, because Basecamp 0.4.2 ships only a
  dark one.
- The packages are unsigned, and nobody has audited this code.

## How it is put together

`src/module_adapter.cpp` is the only file that calls other modules. `src/screen_model.cpp` turns
their replies into the text on the screen, with the integer maths in `src/fixed_point.cpp`.
Amounts stay decimal strings or big integers; no floating point is used on them. `src/qml/` draws
the page with Basecamp's own controls, and `WalletPositions.qml` there holds the loop over the
wallet's accounts.

`currentGlobalState` has no minimum ratio, fee or frozen flag, so those three come from
`protocolParameters`. The redemption rate comes from `redemptionPriceState`, and the market price
and its stale check from `redemptionRateUpdateQuote`.

`CMakeLists.txt`, `metadata.json`, `flake.nix`, the class header
`src/stablecoin_position_backend.h` and the frame of `Main.qml` (ready check, scroll view and page
header) start from logos-module-builder's `ui-qml-backend` template. The two JSON files in
`tests/wallet-opener` start from Basecamp's standalone test fixture. Both sources are under MIT or
Apache-2.0. Nothing else was copied. The page layout follows lez-programs' `apps/token`, and the
test for an open wallet follows its `apps/shared/wallet`.

## License

[MIT](LICENSE-MIT) or [Apache-2.0](LICENSE-APACHE), at your choice. [THIRD_PARTY.md](THIRD_PARTY.md) lists the
code of others, here and in the built packages.
