# Design decisions

Five choices that shape this app, why they were made, and what would change them.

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
