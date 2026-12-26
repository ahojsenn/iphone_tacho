// Rückgängig und Neuladen während einer Berechnung (A-007).
import { test } from "node:test";
import assert from "node:assert/strict";
import { copyPlan, resumeAction } from "../../build/web-logic.mjs";

test("copyPlan: spätere Änderungen an der Tour lassen die Kopie unverändert", () => {
  const route = { id: 1 };
  const plan = { start: { name: "A", lat: 1, lon: 2 }, dest: { name: "B", lat: 3, lon: 4 }, vias: [{ name: "V", lat: 5, lon: 6, stop: true }],
                 profile: "gravel", stageKm: 75, rough: false, round: true, route };
  const copy = copyPlan(plan);
  assert.deepEqual(copy, plan);
  plan.vias[0].lat = 99;                 // Punkt gezogen
  plan.vias.push({ name: "W", lat: 0, lon: 0 });
  plan.start = null; plan.route = null;
  assert.deepEqual(copy.vias, [{ name: "V", lat: 5, lon: 6, stop: true }]);
  assert.equal(copy.start.name, "A");
  assert.equal(copy.route, route);       // dieselbe Route, also ohne neue Anfrage
});

test("copyPlan: fehlender Start (eigene Position) bleibt leer", () => {
  assert.equal(copyPlan({ start: null, dest: null, vias: [] }).start, null);
});

test("resumeAction: unterbrochene Berechnung nach dem Neuladen", () => {
  assert.equal(resumeAction(true, false, false, false), "calculate");
  assert.equal(resumeAction(true, false, false, true), "rough");
  assert.equal(resumeAction(true, false, true, true), "nothing");   // Route ist da
  assert.equal(resumeAction(true, true, false, true), "nothing");   // schon in der Grobplanung
  assert.equal(resumeAction(false, false, false, false), "nothing");
});
