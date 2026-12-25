import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { STATUS, github, moveCard } from "../../tools/ci/board-status.mjs";

const board = { user: { projectV2: { id: "P", field: { id: "F",
  options: ["Backlog", "Refinement", "Ready for Development", "In Entwicklung", "Fertig"].map((name, i) => ({ id: `o${i}`, name })) } } } };

/** Nachgebautes GitHub: merkt sich die Aufrufe. */
function fake(project = board) {
  const calls = [];
  const query = async (q, v) => {
    calls.push({ q, v });
    if (q.includes("addProjectV2ItemById")) return { addProjectV2ItemById: { item: { id: "I" } } };
    if (q.includes("updateProjectV2ItemFieldValue")) return {};
    return project;
  };
  return { calls, query };
}
const card = (label) => ({ owner: "o", number: 2, issueId: "ISSUE", label });

test("jedes Label verschiebt die Karte in seine Spalte", async () => {
  for (const [label, name] of Object.entries(STATUS)) {
    const { calls, query } = fake();
    assert.equal(await moveCard(card(label), query), name);
    assert.deepEqual(calls[1].v, { project: "P", issue: "ISSUE" });
    const option = board.user.projectV2.field.options.find((o) => o.name === name).id;
    assert.deepEqual(calls[2].v, { project: "P", item: "I", field: "F", option });
  }
});

test("unbekanntes Label ändert nichts, auch „status:fertig“ nicht", async () => {
  for (const label of ["status:fertig", "status:quatsch"]) {
    const { calls, query } = fake();
    await assert.rejects(moveCard(card(label), query), /Unbekanntes Label/);
    assert.equal(calls.length, 0);
  }
});

test("fehlendes Projekt oder fehlende Spalte: Fehler, bevor etwas geändert wird", async () => {
  const none = fake({ user: { projectV2: null } });
  await assert.rejects(moveCard(card("status:ready"), none.query), /nicht gefunden/);
  assert.equal(none.calls.length, 1);
  const empty = fake({ user: { projectV2: { id: "P", field: { id: "F", options: [] } } } });
  await assert.rejects(moveCard(card("status:ready"), empty.query), /keine Spalte/);
  assert.equal(empty.calls.length, 1);
});

test("GraphQL- und HTTP-Fehler werden gemeldet, der Token steht nicht in der Meldung", async () => {
  const reply = (ok, status, body) => async () => ({ ok, status, json: async () => body });
  await assert.rejects(github("geheim", reply(true, 200, { errors: [{ message: "kaputt" }] }))("q"), /kaputt/);
  await assert.rejects(github("geheim", reply(false, 401, { message: "Bad credentials" }))("q"),
    (e) => /401.*Bad credentials/.test(e.message) && !e.message.includes("geheim"));
});

test("Workflow läuft nur für den Inhaber und nie auf dem eigenen Runner", () => {
  const yml = readFileSync(new URL("../../.github/workflows/board-status.yml", import.meta.url), "utf8");
  assert.match(yml, /if: github\.actor == 'ahojsenn' && startsWith\(github\.event\.label\.name, 'status:'\)/);
  assert.match(yml, /runs-on: ubuntu-latest/);
  assert.doesNotMatch(yml, /self-hosted|pull_request/);
});
