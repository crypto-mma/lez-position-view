# Design decisions

Five choices that shape this app, why they were made, and what would change them.
[Alternatives considered](#alternatives-considered) then sets five choices against another way to
do the same.

## 1. It only reads

**Choice:** the app sends no transaction, although `stablecoin_module` can.
**Reason:** a mistake here shows a wrong figure. A mistake in a transaction costs someone money.
Before each transaction a person should see what it will do, and the module has no call that works
that out.
**What would change it:** a preview call in `stablecoin_module`.

## 2. One file talks to other modules

**Choice:** `src/module_adapter.cpp` makes every call to `stablecoin_module` and `lez_core`.
**Reason:** both are young and their calls may change. Then there is one file to correct, and one
file to read to know what the app can ask for.
**What would change it:** nothing so far.

## 3. Figures round against the owner

**Choice:** the required collateral and the debt round up. The collateral, the ratio and the margin
round down.
**Reason:** a position should never look better than it is because of rounding. One exception keeps
the words true: just above the minimum, the requirement rounds down where rounding up would show it
above the collateral.
**What would change it:** nothing so far. The exact integers are on the screen for anyone who needs
them.

## 4. The only line is the program's minimum

**Choice:** the app says above, exactly at, or below the minimum. It never says "safe" and has no
warning level of its own.
**Reason:** the minimum is the only limit the program knows. Any other line would be this app's
opinion, shown as if it were a fact.
**What would change it:** a warning level that each person sets for themselves.

## 5. The app's own work is labelled as its own

**Choice:** the list of positions is a loop in this app, and the yearly rates and the figures for
later days are its own estimates. The screen says so beside each one.
**Reason:** these belong in the module that all apps share, so that they all show the same. The
module doesn't have them yet, and a reader should know which figures it didn't give.
**What would change it:** calls in `stablecoin_module` that list and project positions. They would
replace the loop in `src/qml/WalletPositions.qml` and `estimate()` in `src/screen_model.cpp`.

## Alternatives considered

[RFP-033](https://github.com/logos-co/rfp/blob/master/RFPs/RFP-033-stablecoin-ui.md) asks for a log
with the options considered, the one chosen, and the trade-offs. Here they are for five choices. C
and D look again at sections 2 and 5. Only the alternative in A has been built, as a test tool. The
others were compared without trying them.

### A. Read through `stablecoin_module`, or read the sequencer directly

- **Choice:** the app asks `stablecoin_module` 0.3.0. That module reads the accounts through the
  wallet module and decodes them in its own Rust library.
- **Alternative:** ask the sequencer over JSON-RPC and decode the accounts here.
  `e2e/read_position.py` does that to check this app.
- **For the alternative:** it needs 4 requests for a position, where the app makes 11. There would
  be one package less to install, and no waiting for a module to add a figure.
- **Against it:** this app would keep its own copy of the program's data layout and arithmetic. The
  program has already moved from three global accounts to one, and a copy has to follow each such
  change. It would also need its own connection, where the module uses the wallet's. RFP-033 wants
  the UI to build on a core module and not to repeat its work.
- **What the choice costs:** the app can show only what 0.3.0 gives. It has no list and no
  projection, and gives the market price's age only once the price is too old.
- **What would change it:** `stablecoin_module` falling behind the program on the testnet.

### B. Read the wallet's accounts on a button, or in the background

- **Choice:** nothing is read until someone presses **Find my positions**. Then the app reads the
  first 20 public accounts once, one after the other. The limit is `MAXIMUM_LISTED` in
  `src/stablecoin_position_backend.cpp`.
- **Alternative:** read them when the app opens, and again at an interval.
- **For the alternative:** the list would stay current, and the app could notice a position that
  nears the minimum.
- **Against it:** each round tells the node again which accounts belong together, and that Basecamp
  is open. Someone who came to look at one address would give away the wallet's accounts without
  asking for a list. An account costs one to four requests per round.
- **What the choice costs:** the list is as old as the last press, and nothing warns the owner. From
  the 21st public account on, positions aren't found, and the screen says how many accounts there
  are. RFP-033 wants all positions listed, so the limit doesn't meet it.
- **What would change it:** a call in `stablecoin_module` that lists positions would remove the loop
  and the limit. Reading at an interval could then be a setting, off at first, for people who run
  their own node.

### C. One file for all calls, or calls where they are needed

- **Choice:** all ten calls to other modules are in `src/module_adapter.cpp`, as section 2 says.
- **Alternative:** let the backend, or the QML itself, call the modules where it needs them.
  Basecamp allows calls from QML: `tests/wallet-opener` makes them.
- **For the alternative:** less code, and a new call needs no function of its own.
- **Against it:** the modules report errors in their own form, and each place would have to handle
  that. To check that the app only reads, a person would have to go through every file instead of
  one.
- **What the choice costs:** an extra layer of about 120 lines. It has no unit test of its own. The
  UI tests cover it, because they run the real modules.
- **What would change it:** a promise from both modules to keep their calls stable. Then the layer
  would have little left to do.

### D. Estimate the ratio here, or show only what the module gives

- **Choice:** the app works out the ratio after 1, 7, 30 and 90 days, and when it reaches the
  minimum. `estimate()` in `src/screen_model.cpp` does it with integers.
- **Alternative:** show only the figures of `stablecoin_module` 0.3.0.
- **For the alternative:** every app on that module would show the same figures. It is also the rule
  in RFP-033, which wants projections to come from a core module and not from the UI.
- **Against it:** 0.3.0 projects nothing, so the screen would show one ratio, as of now. RFP-033
  names that as the problem, because the ratio moves even when the owner does nothing.
- **What the choice costs:** the app breaks that rule until the module has a projection. The
  estimate also takes both rates as fixed, and the redemption rate will change. The screen says that
  the estimate is the app's own and what it assumes.
- **Why integers:** floating point would do for a percentage with two decimals. But a double holds
  about 16 digits, and the debt of the testnet position has 21. With integers each rounding also
  goes against the owner.
- **What would change it:** a call in `stablecoin_module` that projects a position, as section 5
  says.

### E. A module in Basecamp, or a web dashboard

- **Choice:** the app is a QML module with a C++ backend, and it runs inside Basecamp.
- **Alternative:** a web page that anyone can open.
- **For the alternative:** nothing to install, on any system. This app needs Basecamp, two unsigned
  packages and a program address set at start, and it was checked by hand only on Linux arm64.
- **Against it:** the wallet module and `stablecoin_module` run inside Basecamp, and a web page
  can't call them. The page would have to decode the chain itself, as in A, and people would have to
  paste their addresses. Whoever hosts it learns who visits. RFP-033 wants no user data sent beyond
  the configured sequencer and node, and it asks for a module that loads in Basecamp.
- **What the choice costs:** people without Basecamp can't use it at all.
- **What would change it:** a way for web pages to use the wallet, and people who ask for one. The
  page would then come next to this module, not in its place.
