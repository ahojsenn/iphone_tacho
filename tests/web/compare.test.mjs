// Routen auf der Karte vergleichen (A-014).
import { test } from "node:test";
import assert from "node:assert/strict";
import { laneOffsets, tagPlace, smoothLine } from "../../build/web-logic.mjs";

test("laneOffsets: jede Linie hat ihren eigenen Platz neben der gewählten Route", () => {
  assert.deepEqual(laneOffsets(0, 7), []);
  assert.deepEqual(laneOffsets(5, 7), [7, -7, 14, -14, 21]);
  assert.ok(!laneOffsets(5, 7).includes(0));
});

const line = (f) => Array.from({ length: 11 }, (_, i) => ({ lat: 51 + i / 100, lon: 7 + f(i) }));

test("tagPlace: Stelle mit dem größten Abstand zu allen anderen", () => {
  const straight = line(() => 0), bow = line((i) => (i === 4 ? 0.02 : 0));
  const r = tagPlace(bow, [straight], []);
  assert.equal(r.index, 4);
  assert.ok(r.dist > 1300 && r.dist < 1450, String(r.dist));
  // Der nächste Nachbar zählt: Ein Zwilling macht das Schild überflüssig.
  assert.equal(tagPlace(bow, [straight, bow], []).dist, 0);
});

test("tagPlace: weicht vergebenen Plätzen aus", () => {
  const straight = line(() => 0), bow = line((i) => 0.02 * Math.sin(i / 10 * Math.PI));
  assert.equal(tagPlace(bow, [straight], []).index, 5);
  const i = tagPlace(bow, [straight], [bow[5]]).index;
  assert.ok(i === 2 || i === 8, String(i));
});

test("smoothLine: Enden bleiben, dichte Punkte und Ecken verschwinden", () => {
  const zigzag = Array.from({ length: 41 }, (_, i) => ({ lat: 51 + i / 10000, lon: 7 + (i % 2) / 10000 }));
  const out = smoothLine(zigzag, 100);
  assert.deepEqual(out[0], zigzag[0]);
  assert.deepEqual(out[out.length - 1], zigzag[40]);
  assert.ok(out.length < 8, String(out.length));
  assert.equal(smoothLine([zigzag[0], zigzag[1]], 100).length, 2);
});
