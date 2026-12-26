// Startbildschirm: Fahren oder Planen (A-013).
import { test } from "node:test";
import assert from "node:assert/strict";
import { startInfo } from "../../build/web-logic.mjs";

test("startInfo: ohne Tour", () => {
  assert.deepEqual(startInfo("", "", false), { ride: "", plan: "Neue Tour", first: "ride" });
});

test("startInfo: berechnete Tour steht an beiden Knöpfen", () => {
  assert.deepEqual(startInfo("done", "A → B", false), { ride: "mit Tour A → B", plan: "Tour weiterplanen: A → B", first: "ride" });
});

test("startInfo: grobe oder unberechnete Tour nur beim Planen", () => {
  for (const tour of ["rough", "open"]) assert.equal(startInfo(tour, "A → B", false).ride, "");
  assert.equal(startInfo("rough", "A → B", false).plan, "Tour weiterplanen: A → B");
});

test("startInfo: geteilter Link hebt Planen hervor", () => {
  assert.equal(startInfo("open", "A → B", true).first, "plan");
});
