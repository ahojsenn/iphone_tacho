import { test } from "node:test";
import assert from "node:assert/strict";
import { distance, bearing, climb } from "../../build/web-logic.mjs";

const berlin = { lat: 52.5200, lon: 13.4050 };
const hamburg = { lat: 53.5511, lon: 9.9937 };

test("distance: gleicher Punkt ergibt 0", () => {
  assert.equal(distance(berlin, berlin), 0);
});

test("distance: Berlin–Hamburg etwa 255 km", () => {
  const km = distance(berlin, hamburg) / 1000;
  assert.ok(Math.abs(km - 255.3) < 1, `war ${km} km`);
});

test("distance: ein Breitengrad sind etwa 111,2 km", () => {
  assert.ok(Math.abs(distance({ lat: 0, lon: 0 }, { lat: 1, lon: 0 }) - 111195) < 10);
});

test("bearing: Himmelsrichtungen", () => {
  const o = { lat: 50, lon: 10 };
  assert.ok(Math.abs(bearing(o, { lat: 51, lon: 10 }) - 0) < 1e-9);
  assert.ok(Math.abs(bearing(o, { lat: 49, lon: 10 }) - 180) < 1e-9);
  assert.ok(Math.abs(bearing(o, { lat: 50, lon: 11 }) - 90) < 0.5);
  assert.ok(Math.abs(bearing(o, { lat: 50, lon: 9 }) - 270) < 0.5);
});

test("climb: erster Wert setzt nur den Anker", () => {
  const s = { anchor: null, ascent: 0 };
  climb(s, 100, 3);
  assert.deepEqual(s, { anchor: 100, ascent: 0 });
});

test("climb: Rauschen unter der Schwelle zählt nicht", () => {
  const s = { anchor: 100, ascent: 0 };
  for (const e of [101, 99, 102, 98, 101]) climb(s, e, 3);
  assert.deepEqual(s, { anchor: 100, ascent: 0 });
});

test("climb: Anstieg über der Schwelle zählt, Abstieg verschiebt nur den Anker", () => {
  const s = { anchor: null, ascent: 0 };
  for (const e of [100, 110, 90, 95]) climb(s, e, 3);
  assert.equal(s.ascent, 10 + 5);
  assert.equal(s.anchor, 95);
});
