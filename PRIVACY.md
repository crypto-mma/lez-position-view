# Who learns what

This app only reads, but each read is a question to a node, and a question tells the node
something. This page says what, from the log of a real run on 2026-12-23 (UTC): Basecamp 0.4.2 on
Linux with `lez_wallet_ui` 1.5.0, `lez_core` 0.8.1, `stablecoin_module` 0.3.0 and a local chain,
through a proxy that wrote down each request. The wallet had 26 public accounts and one private one.

## What the node learns

A node sees your internet address and the time of every request, as any server does. The log shows
what else it got:

| When you | the node is asked about |
|---|---|
| open the wallet in the wallet app | the balance of all 26 public accounts, and new blocks. Both again every 15 seconds while the wallet app is open |
| open this app | the stablecoin program's own accounts, 7 requests. No address of yours |
| press **Find my positions** | each of the first 20 public accounts once, and a second time if it has a position or isn't on the chain yet. For each position also the program's accounts |
| choose a position, enter an address or press **Refresh** | the address on screen twice, and the program's accounts, 9 requests |

The request says which account is meant, and nothing about who asks or why. But questions that
arrive together from one internet address probably come from one person.

## What listing adds

**Find my positions** asks about up to 20 public accounts within seconds. From that the node can
tell that they belong together and that their owner looks for a stablecoin position. The app does
this only when you press the button.

With `lez_wallet_ui` 1.5.0 the first part is no news to the node, because that app asks for all the
balances anyway. Another wallet app may not do that.

Private accounts are never asked about.

## What stays on your computer

- **The wallet module** (`lez_core`) passes on every question, so it knows which addresses this app
  reads. The wallet app isn't involved.
- **`stablecoin_module`** knows them too. When the wallet module finds no account, it asks the node
  once more itself.
- **This app** gets the identifiers of all accounts from the wallet module, private ones as well. It
  counts the private ones and does nothing else with them. It never gets a key or a password, writes
  no file and makes no connection of its own. What it read is gone when you close it.

After the run, the addresses with a position weren't in Basecamp's log or in its profile folder, in
base58 or in hex.

## What you can do

- **Use your own node.** The wallet app lets you choose the sequencer when you set up a wallet. If
  you run it yourself, the questions stay with you. This was checked with a local test chain, not
  with a node of the public network. If you set `STABLECOIN_SEQUENCER_RPC_URL`, point it to the same
  node.
- **Don't press the button.** Enter one address instead, and the node gets a question about that one.
- **Know what is public anyway.** Positions in public accounts are on the chain for everyone to see,
  with collateral and debt. Reading them doesn't reveal the position. It reveals who is interested.

These are observations about these versions, not promises. The app can't control what a node or
another module keeps.
