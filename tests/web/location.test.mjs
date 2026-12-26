// Standort beim Planen (A-015).
import { test } from "node:test";
import assert from "node:assert/strict";
import { locationHint } from "../../build/web-logic.mjs";

test("locationHint: ohne Standort steht da, woran es liegt und was hilft", () => {
  assert.equal(locationHint("ok"), null);
  assert.match(locationHint("denied").text, /Ortungsdienste/);
  for (const state of ["off", "denied", "missing"]) assert.ok(locationHint(state).button, state);
  assert.equal(locationHint("waiting").button, "");
  assert.match(locationHint("insecure").text, /HTTPS/);
});
