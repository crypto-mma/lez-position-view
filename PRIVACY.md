# Who learns what

This app only reads, but each read is a question to a node, and a question tells the node
something. This page says what, from the log of a real run on 2026-12-23 (UTC): Basecamp 0.4.2 on
Linux with `lez_wallet_ui` 1.5.0, `lez_core` 0.8.1, `stablecoin_module` 0.3.0 and a local chain,
through a proxy that wrote down each request. The wallet had 26 public accounts and one private one.
What it says about the chain and about private accounts comes from the source and the documentation
of the same versions.

## What the chain shows

This app leaves nothing on the chain. It sends no transaction and signs nothing, so no block says
that you opened it or what you looked at. All its calls to other modules are reads, and all of them
are in `src/module_adapter.cpp`.

A position is on the chain in public, put there by the app that opened it. Anyone can see:

- **The position itself.** It is [stored on the owner's account][position]: the collateral, and the
  debt before fees. Today's debt follows from that and from the program's own account.
- **The account that holds the collateral.** Its address
  [follows from the owner's address][actors], so anyone can work it out.
- **What else the owner's account holds.** A node returns an account as a whole. Tokens on the same
  account show up next to the position.
- **What happened before.** Each deposit, withdrawal, loan and repayment is a public transaction,
  and the program [reports it as an event][events] with the owner and the amount. Closing a position
  empties it, and the earlier transactions stay.

A read isn't a transaction, so what it leaves is at the node and not on the chain:

| | On the chain | At the node you use |
|---|---|---|
| What it shows | the position and its history | which addresses you asked about, when, and from which internet address |
| Who can see it | everyone | whoever runs the node, and whoever they pass it on to |
| How long it stays | as long as the chain exists | as long as the node keeps its logs |
| What this app adds | nothing | the requests in the next section |

## What the node learns

A node sees your internet address and the time of every request, as any server does. The log shows
what else it got:

| When you | the node is asked about |
|---|---|
| open the wallet in the wallet app | the balance of all 26 public accounts, and new blocks. Both again every 15 seconds while the wallet app is open |
| open this app | the stablecoin program's own accounts, 7 requests. No address of yours |
| press **Find my positions** | each of the first 20 public accounts once, twice if it has a position, three times if it isn't on the chain yet. For each position also the program's accounts |
| choose a position, enter an address or press **Refresh** | the address on screen as often as in the row above, and the program's accounts, 9 requests if there is a position and 7 if not |

The requests for a single address were counted again on 2026-12-29, with the same `lez_core` and
`stablecoin_module` and with the small server of the UI tests in place of a node.

The request says which account is meant, and nothing about who asks or why. But questions that
arrive together from one internet address probably come from one person.

## What listing adds

**Find my positions** asks about up to 20 public accounts within seconds. From that the node can
tell that they belong together and that their owner looks for a stablecoin position. The app does
this only when you press the button.

With `lez_wallet_ui` 1.5.0 the first part is no news to the node, because that app asks for all the
balances anyway. Another wallet app may not do that.

Listing never asks about private accounts.

## Private accounts

LEZ also has private accounts. The chain [keeps no readable copy of them][lez]. It has commitments,
nullifiers and encrypted notes instead, and only the wallet with the keys can open the notes. This
is how far each part goes today:

| Part | What it does with private accounts |
|---|---|
| `lez_core` 0.8.1 | lists them with the public ones, and can give the content of each (`get_account_private`). Both come from the wallet's own storage, without a request to the node |
| `stablecoin_module` 0.3.0 | doesn't use that call. It reads every address as a public account |
| The stablecoin program | has no positions on private accounts. Its documentation lists them as [not supported][limits] |
| This app | counts them, shows how many it left out, and reads none of them |

**Don't enter the address of a private account.** Neither this app nor `stablecoin_module` checks
for that. In a test on 2026-12-29 the app asked the node three times about such an address and then
said "Position not found". Nothing in the account became known, but the node had seen its address.

### If the module gets a private path

[RFP-013][rfp-013], the request behind the stablecoin program, describes a private path that
`stablecoin_module` 0.3.0 doesn't have. It doesn't hide the position. Each position gets a public
owner account of its own, paid for from your private account, and nothing on the chain may link the
two. That would change this page in three places:

- **On the chain** everyone would still see the collateral, the debt and the history. They wouldn't
  see that the position is yours, or that two positions have the same owner. RFP-013 notes that
  amounts and timing can still give that away.
- **At the node** the list would give away what the chain hides. If the wallet lists those owner
  accounts with its public ones, **Find my positions** asks about them together, within seconds and
  from one internet address. From that the node can tell that they have the same owner. The list
  would have to change before this app could support such positions.
- **On your computer** the module would have to know which owner accounts belong to your private
  account, and this app would learn it from there. Today it gets a list of accounts and no such link.

A position on a private account itself would be different again. Its content would come from the
wallet's storage, and the node would be asked only about the program's accounts. RFP-013 leaves such
positions out of its scope.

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

[position]: https://github.com/logos-blockchain/lez-programs/blob/22305f16b9db7dd29d2b17fccd73c0889e3aa5e8/docs/stablecoin/README.md#46-position
[actors]: https://github.com/logos-blockchain/lez-programs/blob/22305f16b9db7dd29d2b17fccd73c0889e3aa5e8/docs/stablecoin/README.md#31-actors-and-addresses
[events]: https://github.com/logos-blockchain/lez-programs/blob/22305f16b9db7dd29d2b17fccd73c0889e3aa5e8/docs/stablecoin/README.md#11-events
[limits]: https://github.com/logos-blockchain/lez-programs/blob/22305f16b9db7dd29d2b17fccd73c0889e3aa5e8/docs/stablecoin/README.md#16-known-limitations-and-follow-ups
[lez]: https://github.com/logos-blockchain/logos-execution-zone/blob/347821138182b9daf09b5a8472ef003d959f51b2/README.md#background
[rfp-013]: https://github.com/logos-co/rfp/blob/master/RFPs/RFP-013-reflexive-stablecoin-protocol.md#privacy-architecture
