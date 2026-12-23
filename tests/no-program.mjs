// Without STABLECOIN_PROGRAM_ID there is nothing to read, and the screen has to say so.
import { resolve } from "node:path";

delete process.env.STABLECOIN_PROGRAM_ID;
delete process.env.STABLECOIN_PROGRAM_BIN;

const { test, run } = await import(resolve(process.env.LOGOS_QT_MCP, "test-framework/framework.mjs"));

async function on(app, name, expression) {
  const found = (await app.findByProperty("objectName", name)).matches ?? [];
  if (found.length === 0) throw new Error(`no object named ${name}`);
  const reply = await app.inspector.send("evaluate", { objectId: found[0].id, expression });
  if (reply.error) throw new Error(`${name}: ${reply.error}`);
  return reply.result;
}

test("no program configured: says so and shows no figures", async (app) => {
  await app.waitFor(async () => {
    const title = await on(app, "protocolProblem", 'visible ? title : ""');
    if (title !== "No stablecoin program configured") throw new Error(`the page says: ${title}`);
  }, { timeout: 30000, interval: 300 });
  for (const name of ["collateralCard", "debtCard", "requiredCard", "redemptionPriceCard", "ownerField"])
    if (await on(app, name, "visible")) throw new Error(`${name} is visible`);
});

run();
