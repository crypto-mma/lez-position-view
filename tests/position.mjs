// Drives the screen in Basecamp with the real lez_core and the real stablecoin_module. Only
// the sequencer is replaced: a small server here plays back what a local chain answered
// (tests/fixtures/local-chain.json, made by e2e/record.py). The expected numbers in that file
// come from e2e/read_position.py, not from this app.
//
// Run every UI test with scripts/test-ui.sh.
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { createServer } from "node:http";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";

const recording = JSON.parse(readFileSync(
  process.env.POSITION_RECORDING || resolve("tests/fixtures/local-chain.json"), "utf8"));
const pristine = JSON.stringify(recording.accounts);

// ---- the sequencer ---------------------------------------------------------------------

let accounts = JSON.parse(pristine);
let down = false;
let unreadable = "";  // an account whose reads fail
const asked = new Set();
const unanswered = new Set();

const sequencer = createServer((request, response) => {
  let body = "";
  request.on("data", (chunk) => { body += chunk; });
  request.on("end", () => {
    if (down) return void request.socket.destroy();
    const { id, method, params } = JSON.parse(body);
    if (method.startsWith("getAccount")) asked.add(params[0]);
    if (unreadable && params?.[0] === unreadable) return void request.socket.destroy();
    const reply = { jsonrpc: "2.0", id };
    if (method === "getAccount") reply.result = accounts[params[0]] ?? null;
    else if (method === "getAccountBalance") reply.result = 0;
    else if (method in recording.replies) reply.result = recording.replies[method];
    else {
      unanswered.add(method);
      reply.error = { code: -32601, message: "not recorded" };
    }
    response.setHeader("content-type", "application/json");
    response.end(JSON.stringify(reply));
  });
});
await new Promise((ready) => sequencer.listen(0, "127.0.0.1", ready));
const url = `http://127.0.0.1:${sequencer.address().port}/`;

// ---- the app's environment -------------------------------------------------------------

const wallet = mkdtempSync(join(tmpdir(), "position-wallet-"));
process.on("exit", () => rmSync(wallet, { recursive: true, force: true }));
writeFileSync(join(wallet, "wallet_config.json"), JSON.stringify({
  sequencer: { sequencer_addr: url },
  seq_poll_timeout: "1s", seq_tx_poll_max_blocks: 1, seq_poll_max_retries: 1,
  seq_block_poll_max_amount: 100,
}));
Object.assign(process.env, {
  LEE_WALLET_HOME_DIR: wallet,
  STABLECOIN_PROGRAM_ID: recording.stablecoinProgram,
  TWAP_ORACLE_PROGRAM_ID: recording.twapOracleProgram,
  STABLECOIN_SEQUENCER_RPC_URL: url,
});

const { test, run } = await import(resolve(process.env.LOGOS_QT_MCP, "test-framework/framework.mjs"));

// ---- helpers ---------------------------------------------------------------------------

// Evaluated on the object with that objectName, so its properties and ids resolve.
async function on(app, name, expression) {
  const found = (await app.findByProperty("objectName", name)).matches ?? [];
  if (found.length === 0) throw new Error(`no object named ${name}`);
  const reply = await app.inspector.send("evaluate", { objectId: found[0].id, expression });
  if (reply.error) throw new Error(`${name}: ${reply.error}`);
  return reply.result;
}

async function expectThat(app, name, expression, expected) {
  let actual;
  await app.waitFor(async () => {
    actual = await on(app, name, expression);
    if (actual !== expected)
      throw new Error(`${name} ${expression}: expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`);
  }, { timeout: 20000, interval: 250 });
}

// What a person can read on the card.
const card = `visible ? valueItem.text : "(hidden)"`;

async function expectCards(app, cards) {
  for (const [name, value] of Object.entries(cards)) await expectThat(app, name, card, value);
}

async function show(app, owner) {
  await on(app, "ownerField", `text = ${JSON.stringify(owner)}`);
  await on(app, "showButton", "clicked()");
}

// 18 decimals cut to 6, rounded against the position: BigInt here, C++ in the app.
function amount(raw, up) {
  const step = 10n ** 12n;
  const digits = String((BigInt(raw) + (up ? step - 1n : 0n)) / step).padStart(7, "0");
  const fraction = digits.slice(-6).replace(/0+$/, "");
  return digits.slice(0, -6) + (fraction ? "." + fraction : "");
}

function percent(numerator, denominator) {
  const hundredths = String(numerator * 10000n / denominator).padStart(3, "0");
  const fraction = hundredths.slice(-2).replace(/0+$/, "");
  return hundredths.slice(0, -2) + (fraction ? "." + fraction : "") + "%";
}

// Prices have 27 decimals and show at least two.
function price(raw) {
  const [whole, fraction = ""] = amount(BigInt(raw) / 10n ** 9n, false).split(".");
  return `${whole}.${fraction.padEnd(2, "0")}`;
}

function cardsFor(name) {
  const { position, minimumRatio } = recording.expected[name];
  return {
    collateralCard: amount(position.collateral, false),
    debtCard: amount(position.debt, true),
    requiredCard: amount(position.required, true),
    ratioCard: percent(BigInt(position.collateral) * BigInt(minimumRatio), BigInt(position.required) * 10n ** 27n),
  };
}

// A yearly change, given as "0.065103523924", the way the cards show it.
function yearly(change) {
  return percent(BigInt(change.replace(/\D/g, "")), 10n ** 12n);
}

async function addAccounts(app, count) {
  await on(app, "walletOpener", `addAccounts(${count})`);
  await expectThat(app, "walletOpener", "added", count);
}

// Presses the button and gives the addresses that were asked about, once all were.
async function list(app) {
  await expectThat(app, "listButton", "enabled", true);
  await on(app, "listButton", "clicked()");
  await expectThat(app, "walletPositions", `accounts.state === "ok" && !listing`, true);
  return JSON.parse(await on(app, "walletPositions", "JSON.stringify(accounts.owners)"));
}

const listed = `JSON.stringify(found.map(position => [position.ownerId, position.ratio.text]))`;

const title = `visible ? title : "(hidden)"`;
const line = `visible ? text : "(hidden)"`;
const HIDDEN = "(hidden)";
const NO_FIGURES = {
  collateralCard: HIDDEN, debtCard: HIDDEN, requiredCard: HIDDEN, ratioCard: HIDDEN,
};

// Changes a recorded account's bytes: `edit` gets the state that `program` holds there.
function editState(account, program, edit) {
  edit(accounts[account].data.actor_states[program]);
}

function moveClock(days) {
  const [program] = Object.keys(accounts[recording.clock].data.actor_states);
  editState(recording.clock, program, (bytes) => {
    const view = new DataView(new ArrayBuffer(8));
    bytes.slice(8, 16).forEach((byte, i) => view.setUint8(i, byte));
    view.setBigUint64(0, view.getBigUint64(0, true) + BigInt(days) * 86400000n, true);
    for (let i = 0; i < 8; i++) bytes[8 + i] = view.getUint8(i);
  });
}

// ---- tests -----------------------------------------------------------------------------

test("wallet not open: says so and shows no figures", async (app) => {
  await expectThat(app, "protocolProblem", title, "Your wallet isn't open");
  await expectCards(app, { ...NO_FIGURES, redemptionPriceCard: HIDDEN });
});

test("open wallet: shows the protocol state", async (app) => {
  // Another app opens the wallet, as in real use. scripts/test-ui.sh loads that one too.
  await on(app, "walletOpener", `create(${JSON.stringify(wallet)})`);
  await expectThat(app, "walletOpener", "outcome", "created");
  await on(app, "retryButton", "clicked()");
  await expectThat(app, "stablecoinPosition", "protocol.state", "ok");

  const { redemptionPrice, minimumRatio, chainTimeMs, marketPrice, redemptionRateYearly, feeYearly }
    = recording.expected.healthy;
  await expectCards(app, {
    redemptionPriceCard: price(redemptionPrice),
    redemptionRateCard: yearly(redemptionRateYearly),
    marketPriceCard: price(marketPrice),
    minimumRatioCard: percent(BigInt(minimumRatio), 10n ** 27n),
    feeCard: yearly(feeYearly),
    statusCard: "Active",
  });
  await expectThat(app, "redemptionRateCard", "caption", "Rise per year, estimated");
  // The module gives no age for a price it accepts, only the limit it is within.
  await expectThat(app, "marketPriceCard", "caption", "At most 24 hours old");
  const utc = new Date(Number(chainTimeMs)).toISOString().slice(0, 19).replace("T", " ");
  const time = await on(app, "protocolTime", "text");
  if (!time.includes(`As of ${utc} UTC`)) throw new Error(`wrong time: ${time}`);
  if (!time.includes(url)) throw new Error(`the source isn't named: ${time}`);
  await expectCards(app, NO_FIGURES);
  await expectThat(app, "positionState", "title", "Enter an owner address");
});

test("healthy position: owner, figures, verdict and margin", async (app) => {
  await show(app, recording.owners.healthy);
  await expectCards(app, cardsFor("healthy"));
  await expectThat(app, "positionOwner", line, recording.owners.healthy);
  await expectThat(app, "verdictHeadline", line, "This position is above the minimum.");
  const margin = amount(recording.expected.healthy.position.margin, false);
  const words = await on(app, "verdictExplanation", "text");
  if (!words.includes(`That leaves ${margin} to spare.`)) throw new Error(`margin ${margin} not in: ${words}`);
});

test("exact values: the integers, unchanged", async (app) => {
  const { collateral, debt, required } = recording.expected.healthy.position;
  await on(app, "positionExactToggle", "clicked()");
  const rows = JSON.parse(await on(app, "positionExact", "JSON.stringify(rows.map(row => row.value))"));
  for (const raw of [collateral, debt, required, recording.expected.healthy.chainTimeMs])
    if (!rows.includes(raw)) throw new Error(`${raw} not in ${rows}`);
});

test("another address typed: no figures until it is read", async (app) => {
  await on(app, "ownerField", `text = ${JSON.stringify(recording.owners.belowMinimum)}`);
  await expectCards(app, NO_FIGURES);
  await expectThat(app, "verdictHeadline", line, HIDDEN);
  await expectThat(app, "positionState", title, "This address hasn't been read yet");
  // The first address again: these are its figures, so they may come back.
  await on(app, "ownerField", `text = ${JSON.stringify(recording.owners.healthy)}`);
  await expectCards(app, cardsFor("healthy"));
  await expectThat(app, "positionOwner", line, recording.owners.healthy);
});

test("the next owner: never the last owner's figures", async (app) => {
  // show() runs in one go, so this sees each state the page could have drawn.
  const states = await on(app, "stablecoinPosition", `(() => {
    const seen = [];
    const see = () => seen.push(shownPosition.state);
    shownPositionChanged.connect(see);
    ownerField.text = ${JSON.stringify(recording.owners.belowMinimum)};
    show(ownerField.text);
    shownPositionChanged.disconnect(see);
    return seen.join(" ");
  })()`);
  if (!states.endsWith("loading") || states.includes("ok")) throw new Error(`states: ${states}`);
  await expectCards(app, cardsFor("belowMinimum"));
});

test("position not found: names the owner and shows no figures", async (app) => {
  await show(app, recording.owners.none);
  await expectThat(app, "positionState", title, "Position not found");
  await expectThat(app, "positionState", `message.includes(${JSON.stringify(recording.owners.none)})`, true);
  await expectCards(app, NO_FIGURES);
});

test("position below the minimum: figures, verdict and shortfall", async (app) => {
  await show(app, recording.owners.belowMinimum);
  await expectCards(app, cardsFor("belowMinimum"));
  await expectThat(app, "positionOwner", line, recording.owners.belowMinimum);
  await expectThat(app, "verdictHeadline", line, "This position is below the minimum.");
  const margin = amount(recording.expected.belowMinimum.position.margin, true);
  const words = await on(app, "verdictExplanation", "text");
  if (!words.includes(`It is short by ${margin}.`)) throw new Error(`shortfall ${margin} not in: ${words}`);
});

test("position exactly at the minimum: neither above nor below", async (app) => {
  // The healthy position with its collateral, a u128 after 65 bytes, cut to what its debt needs.
  const { position: { required }, minimumRatio } = recording.expected.healthy;
  editState(recording.owners.healthy, recording.stablecoinProgram, (bytes) => {
    for (let i = 0; i < 16; i++) bytes[65 + i] = Number((BigInt(required) >> BigInt(8 * i)) & 0xffn);
  });
  await show(app, recording.owners.healthy);
  await expectCards(app, {
    collateralCard: amount(required, false),
    requiredCard: amount(required, false),
    ratioCard: percent(BigInt(minimumRatio), 10n ** 27n),
  });
  await expectThat(app, "verdictHeadline", line, "This position is exactly at the minimum.");
  await expectThat(app, "verdictExplanation", `text.endsWith("There is nothing to spare.")`, true);
  accounts = JSON.parse(pristine);
});

test("estimate: the ratio later on and when it reaches the minimum", async (app) => {
  const { minimumRatio, estimate } = recording.expected.nearMinimum;
  const reached = Math.floor(estimate.minimumAfterMs / 86400000);
  if (reached < 31 || reached > 89) throw new Error(`the recording reaches the minimum after ${reached} days`);
  await show(app, recording.owners.nearMinimum);
  await expectCards(app, cardsFor("nearMinimum"));
  await expectThat(app, "estimateSection", "String(estimate.minimumAfterMs)", estimate.minimumAfterMs);
  for (const [index, days] of [1, 7, 30, 90].entries()) {
    await on(app, "horizonChoice", `activated(${index})`);
    const ratio = percent(BigInt(estimate.ratioAfterDays[days]), 10n ** 27n);
    await expectThat(app, "estimateOutcome", line,
      `After ${days === 1 ? "1 day" : `${days} days`} its ratio would be ${ratio}. `
      + `The minimum is ${percent(BigInt(minimumRatio), 10n ** 27n)}. `
      + (days === 90 ? `It would reach the minimum after ${reached} days.` : "It wouldn't reach the minimum in that time."));
  }
  await show(app, recording.owners.belowMinimum);
  await expectThat(app, "estimateOutcome", `text.endsWith("It is at or below the minimum now.")`, true);
});

test("list: reads nothing until asked, then says there is nothing", async (app) => {
  const before = new Set(asked);
  await addAccounts(app, 3);  // a new wallet starts with one public and one private account
  const owners = await list(app);
  if (owners.length !== 4) throw new Error(`accounts: ${owners}`);
  for (const owner of owners) {
    if (before.has(owner)) throw new Error(`${owner} was read before anyone asked`);
    if (!asked.has(owner)) throw new Error(`${owner} was never read`);
  }
  await expectThat(app, "listSummary", line,
    "No positions. Public accounts read: 4. Private accounts left out: 1. This app doesn't support them.");
});

test("list: a wallet that lists no accounts", async (app) => {
  // lez_core always has an account in a new wallet, so this puts the reply in place by hand.
  await on(app, "walletPositions", `accounts = { state: "ok", owners: [], publicCount: 0, privateCount: 0 }`);
  await expectThat(app, "listSummary", line,
    "The wallet lists no public accounts. It answers the same when it can't read them.");
});

test("list: state and ratio of each position, and choosing one opens it", async (app) => {
  const owners = await list(app);
  accounts[owners[0]] = accounts[recording.owners.belowMinimum];
  accounts[owners[2]] = accounts[recording.owners.healthy];
  await list(app);
  await expectThat(app, "walletPositions", listed, JSON.stringify([
    [owners[0], cardsFor("belowMinimum").ratioCard], [owners[2], cardsFor("healthy").ratioCard]]));
  await expectThat(app, "listedPosition", "subtitle", "Below the minimum");
  await expectThat(app, "listSummary", `text.startsWith("Positions found: 2. Public accounts read: 4.")`, true);
  await on(app, "listedPosition", "clicked()");
  await expectCards(app, cardsFor("belowMinimum"));
  await expectThat(app, "positionOwner", line, owners[0]);
  await expectThat(app, "ownerField", "text", owners[0]);
  await expectThat(app, "walletPositions", "found.length", 2);
});

test("list: a failed read is never an account without a position", async (app) => {
  accounts = JSON.parse(pristine);
  const owners = await list(app);
  unreadable = owners[1];
  await list(app);
  await expectThat(app, "listSummary", `text.startsWith("Reads that failed: 1. Those accounts may have a position.")`, true);
  await expectThat(app, "unreadAccount", `title + ": " + subtitle`, `${owners[1]}: Couldn't be read. It may have a position.`);
  accounts[owners[0]] = accounts[recording.owners.healthy];
  await list(app);
  await expectThat(app, "listSummary",
    `text.startsWith("Positions found: 1. Public accounts read: 3. Reads that failed: 1.")`, true);
  accounts = JSON.parse(pristine);
  unreadable = "";
});

test("list: many accounts, and says where it stops", async (app) => {
  await addAccounts(app, 20);
  const owners = await list(app);
  if (owners.length !== 20) throw new Error(`accounts read: ${owners.length}`);
  await expectThat(app, "listSummary", `text.includes("The wallet has 24 public accounts, and only the first 20 are read.")`, true);
  await on(app, "refreshButton", "clicked()");
  await expectThat(app, "listSummary", line, HIDDEN);
});

test("invalid address: an error on the field and no figures", async (app) => {
  await show(app, "not-an-address");
  await expectThat(app, "stablecoinPosition", "position.state", "invalid_owner");
  await expectCards(app, NO_FIGURES);
});

test("stale price: says how old and what the limit is", async (app) => {
  await expectThat(app, "priceNotice", "visible", false);
  moveClock(3);
  await on(app, "refreshButton", "clicked()");
  await expectThat(app, "priceNotice", title, "Stale market price");
  await expectThat(app, "priceNotice", `message.startsWith("The last market price is 3 days old. The protocol accepts prices up to 24 hours old.")`, true);
  await expectThat(app, "marketPriceCard", "caption", "3 days old");
});

test("falling redemption price: the yearly rate says so", async (app) => {
  // 2e-12 a millisecond downwards. The rate follows the price, after the engine's parameters
  // and fee state. read_position.py's yearly_change() gives -0.0611.
  const rate = 10n ** 27n - 2n * 10n ** 15n;
  editState(recording.engine, recording.stablecoinProgram, (bytes) => {
    for (let i = 0; i < 16; i++) bytes[1 + 7 * 32 + 4 * 16 + 2 * 8 + 1 + 2 * 16 + 40 + 16 + i] = Number((rate >> BigInt(8 * i)) & 0xffn);
  });
  await on(app, "refreshButton", "clicked()");
  await expectCards(app, { redemptionRateCard: "6.11%" });
  await expectThat(app, "redemptionRateCard", "caption", "Fall per year, estimated");
});

test("chain clock far ahead of this computer: says so", async (app) => {
  moveClock(100 * 365);
  await on(app, "refreshButton", "clicked()");
  await expectThat(app, "protocolTime", `text.includes("ahead of this computer")`, true);
});

test("frozen protocol: says so", async (app) => {
  // is_frozen, after eight fixed-size groups of parameters.
  editState(recording.engine, recording.stablecoinProgram, (bytes) => { bytes[1 + 7 * 32 + 4 * 16 + 2 * 8] = 1; });
  await on(app, "refreshButton", "clicked()");
  await expectCards(app, { statusCard: "Frozen" });
  await expectThat(app, "frozenNotice", "visible", true);
});

test("failed read: the old figures go away", async (app) => {
  accounts = JSON.parse(pristine);
  await show(app, recording.owners.healthy);
  await expectCards(app, cardsFor("healthy"));
  down = true;
  await on(app, "refreshButton", "clicked()");
  await expectThat(app, "protocolProblem", title, "Couldn't read the chain");
  await expectCards(app, { ...NO_FIGURES, redemptionPriceCard: HIDDEN });
});

test("the recording answered everything that was asked", async () => {
  if (unanswered.size) throw new Error(`not recorded: ${[...unanswered].join(", ")}`);
});

run();
