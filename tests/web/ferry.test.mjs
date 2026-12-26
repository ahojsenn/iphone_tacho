// Fähren (A-021): Strecke und Etappen zählen ohne Überfahrt.
import { test } from "node:test";
import assert from "node:assert/strict";
import { rideDist, rideToRoute, ferryLeg, classifySurface, carsPerMinute, gpxMarks, pointsFromMarks, copyPlan, panelParts, decodeLand, isLand, overSea } from "../../build/web-logic.mjs";

const seg = (from, to, surface) => ({ from, to, surface });
const r = { segments: [seg(0, 1000, "asphalt"), seg(1000, 6000, "ferry"), seg(6000, 8000, "gravel"), seg(8000, 9000, "ferry"), seg(9000, 9500, "asphalt")] };

test("rideDist: Meter ohne Fähren, auch für einen Ausschnitt mitten in der Überfahrt", () => {
  assert.equal(rideDist(r, 0, 9500), 3500);
  assert.equal(rideDist(r, 500, 3000), 500);
  assert.equal(rideDist(r, 2000, 3000), 0);
  assert.equal(rideDist(r, 6000, 8000), 2000);
});

test("rideToRoute: am Anleger davor oder dahinter", () => {
  assert.equal(rideToRoute(r, 500, false), 500);
  assert.equal(rideToRoute(r, 1000, false), 1000);
  assert.equal(rideToRoute(r, 1000, true), 6000);
  assert.equal(rideToRoute(r, 3000, false), 8000);
  assert.equal(rideToRoute(r, 3000, true), 9000);
  assert.equal(rideToRoute(r, 3500, false), 9500);
  assert.equal(rideToRoute({ segments: [seg(0, 900, "ferry"), seg(900, 1000, "asphalt")] }, 0, true), 900);
});

test("Fähre im Server-Ergebnis: eigener Belag, kein Verkehr", () => {
  assert.equal(classifySurface({ route: "ferry", surface: "asphalt" }), "ferry");
  assert.equal(carsPerMinute({ route: "ferry" }), 0);
  assert.equal(classifySurface({ highway: "residential" }), "asphalt");
});

test("ferryLeg: gerade Linie ohne Zeit und Anstieg, auch lang mit begrenzter Punktzahl", () => {
  const leg = ferryLeg({ lat: 43.6, lon: 13.5, ele: 2 }, { lat: 38.2, lon: 21.7, ele: 4 }, "trekking"), L = leg.points.at(-1).dist;
  assert.ok(L > 850000 && leg.points.length <= 302);
  assert.deepEqual([leg.duration, leg.points.at(-1).ascent, leg.points.at(-1).ele], [0, 0, 4]);
  assert.equal(rideDist(leg, 0, L), 0);
  assert.equal(ferryLeg({ lat: 1, lon: 1 }, { lat: 1.001, lon: 1 }, "x").points[0].ele, null);
  assert.equal(ferryLeg({ lat: 1, lon: 1, ele: 7 }, { lat: 1.001, lon: 1 }, "x").points[1].ele, 7);
});

test("GPX und Rückgängig behalten gewählte Fähren", () => {
  const A = { name: "A", lat: 1, lon: 1 }, B = { name: "B", lat: 2, lon: 2, stop: true, ferry: true }, Z = { name: "Z", lat: 4, lon: 4, ferry: true };
  assert.deepEqual(pointsFromMarks(gpxMarks({ round: false }, [A, B, Z])), { start: A, dest: Z, vias: [B], round: false });
  const home = { ...A, ferry: true };
  assert.deepEqual(pointsFromMarks(gpxMarks({ round: true }, [A, B, home])), { start: A, dest: home, vias: [B], round: true });
  assert.deepEqual(copyPlan({ start: A, dest: Z, vias: [B] }).vias, [B]);
});

test("panelParts: Hinweis nur mit Fähre", () => {
  const q = { situation: "done", hasDest: true, vias: 0 };
  assert.ok(panelParts(0, { ...q, ferries: 1 }).includes("ferryNote"));
  assert.ok(!panelParts(0, { ...q, ferries: 0 }).includes("ferryNote"));
});

// Zwei Küsten mit einem Meer von einem Grad Breite dazwischen; die rechte teilt sich eine Kante mit sich selbst (umgedrehter Bogen).
const topo = { transform: { scale: [0.1, 0.1], translate: [0, 40] },
  arcs: [[[0, 0], [10, 0], [0, 30], [-10, 0], [0, -30]], [[20, 0], [20, 0], [0, 30]], [[20, 0], [0, 30], [20, 0]]],
  objects: { land: { geometries: [{ type: "Polygon", arcs: [[0]] }, { type: "MultiPolygon", arcs: [[[1, ~2]]] }] } } };

test("Meer zwischen zwei Punkten erkennen", () => {
  const rings = decodeLand(topo), P = (lon, lat) => ({ lat, lon });
  assert.deepEqual(rings[0].box.map((v) => +v.toFixed(3)), [0, 40, 1, 43]);
  assert.ok(isLand(rings, 41, 0.5) && !isLand(rings, 41, 1.5) && isLand(rings, 41, 3));
  assert.ok(overSea(rings, P(0.95, 41), P(2.05, 41)));                 // Hafen zu Hafen
  assert.ok(!overSea(rings, P(0.1, 41), P(0.9, 41)));                  // an Land
  assert.ok(!overSea(rings, P(0.1, 40.5), P(3.9, 40.5)));              // Meer dazwischen, aber überwiegend Land
});
