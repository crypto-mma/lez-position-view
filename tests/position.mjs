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
const unanswered = new Set();

const sequencer = createServer((request, response) => {
  let body = "";
  request.on("data", (chunk) => { body += chunk; });
  request.on("end", () => {
    if (down) return void request.socket.destroy();
    const { id, method, params } = JSON.parse(body);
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

function cardsFor(name) {
  const { position, minimumRatio } = recording.expected[name];
  return {
    collateralCard: amount(position.collateral, false),
    debtCard: amount(position.debt, true),
    requiredCard: amount(position.required, true),
    ratioCard: percent(BigInt(position.collateral) * BigInt(minimumRatio), BigInt(position.required) * 10n ** 27n),
  };
}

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

  const { minimumRatio, chainTimeMs } = recording.expected.healthy;
  await expectCards(app, {
    redemptionPriceCard: "1.00",
    minimumRatioCard: percent(BigInt(minimumRatio), 10n ** 27n),
    feeCard: "4.84%",
    statusCard: "Active",
  });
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
