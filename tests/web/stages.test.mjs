// Etappen mit festen Enden und langes Drücken (A-010).
import { test } from "node:test";
import assert from "node:assert/strict";
import { stageEnds, longPressAction } from "../../build/web-logic.mjs";

const K = 1000;

test("stageEnds: gleichmäßig verteilt, die letzte darf ein Drittel länger sein", () => {
  assert.deepEqual(stageEnds(300 * K, 75 * K, []), [75 * K, 150 * K, 225 * K, 300 * K]);
  assert.deepEqual(stageEnds(99 * K, 75 * K, []), [99 * K]);
  assert.deepEqual(stageEnds(110 * K, 75 * K, []), [55 * K, 110 * K]);
});

test("stageEnds: festes Ende bleibt, davor und danach wird neu verteilt", () => {
  assert.deepEqual(stageEnds(300 * K, 75 * K, [90 * K]), [90 * K, 160 * K, 230 * K, 300 * K]);
  assert.deepEqual(stageEnds(300 * K, 150 * K, [120 * K]), [120 * K, 300 * K]);
});

test("stageEnds: mehrere feste Enden, Enden am Rand zählen nicht", () => {
  const ends = stageEnds(400 * K, 100 * K, [0, 100 * K, 300 * K, 400 * K]);
  assert.deepEqual(ends, [100 * K, 200 * K, 300 * K, 400 * K]);
});

test("longPressAction: mit Ziel Zwischenhalt, sonst Nachfrage", () => {
  assert.equal(longPressAction(true), "via");
  assert.equal(longPressAction(false), "ask");
});
