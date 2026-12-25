// Geteilte Ansicht: Höhenprofil unten, große Karte oben (A-011).
import { test } from "node:test";
import assert from "node:assert/strict";
import { windowDist, windowPercent, keepInside, panelParts } from "../../build/web-logic.mjs";

test("windowDist und windowPercent: ganze Route und Ausschnitt", () => {
  assert.equal(windowDist(0.5, null, 1000), 500);
  assert.equal(windowDist(0.5, [200, 400], 1000), 300);
  assert.equal(windowDist(-1, [200, 400], 1000), 200);
  assert.equal(windowDist(2, null, 1000), 1000);
  assert.equal(windowPercent(300, [200, 400], 1000), 50);
  assert.equal(windowPercent(500, null, 1000), 50);
  assert.equal(windowPercent(100, [200, 400], 1000), 0);
  assert.equal(windowPercent(5, [7, 7], 1000), 0);
});

test("keepInside: Karte rückt nur, wenn der Punkt den freien Bereich verlässt", () => {
  const box = { left: 50, right: 300, top: 50, bottom: 400 };
  assert.deepEqual(keepInside({ x: 100, y: 100 }, box), [0, 0]);
  assert.deepEqual(keepInside({ x: 20, y: 450 }, box), [-30, 50]);
  assert.deepEqual(keepInside({ x: 320, y: 10 }, box), [20, -40]);
  // Sehr niedriger Bereich: in die Mitte.
  assert.deepEqual(keepInside({ x: 100, y: 100 }, { left: 0, right: 300, top: 60, bottom: 40 }), [0, 50]);
});

test("panelParts: geteilte Ansicht zeigt nur Werte und Höhenprofil, und nur mit Route", () => {
  const q = (situation) => ({ situation, split: true, hasDest: true, imported: false, vias: 0, far: false });
  assert.deepEqual(panelParts(2, q("done")), ["probe", "elevation"]);
  assert.ok(panelParts(1, q("rough")).includes("points"));
});
