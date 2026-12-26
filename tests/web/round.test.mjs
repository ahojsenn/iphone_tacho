// Rundtour (A-017): Name, Meiden des Hinwegs, Stelle auf der Route beim Fahren.
import { test } from "node:test";
import assert from "node:assert/strict";
import { tourName, avoidCircles, locatePass, untangle, passIndices, sharedPart, distance } from "../../build/web-logic.mjs";

const at = (km) => ({ lat: 51 + km / 111.2, lon: 7 });
/** Gerade nach Norden; `kms` sind die Stützpunkte. */
function line(...kms) {
  let dist = 0;
  return { points: kms.map((km, i) => { if (i) dist += distance(at(kms[i - 1]), at(km)); return { ...at(km), dist }; }) };
}

test("tourName: Rundtour nennt nur den Start", () => {
  const start = { name: "Rheinpromenade" }, dest = { name: "Köln" };
  assert.equal(tourName({ round: true, start, dest: start }, "→"), "Rundtour ab Rheinpromenade");
  assert.equal(tourName({ round: false, start, dest }, "→"), "Rheinpromenade → Köln");
  assert.equal(tourName({ round: false, start: null, dest }, "–"), "Meine Position – Köln");
});

test("avoidCircles: Kreise auf dem Hinweg, an Start und Wendepunkt bleibt Platz", () => {
  const list = avoidCircles([line(0, 5)], at(5), at(0));      // nur zwei Stützpunkte, trotzdem gleichmäßig verteilt
  assert.ok(list.length > 30 && list.length < 45, String(list.length));
  for (const c of list) {
    assert.equal(c.r, 46);
    assert.ok(distance(c, at(0)) > 250 && distance(c, at(5)) > 250);
  }
});

test("avoidCircles: lange Touren mit weniger, größeren Kreisen, damit die Anfrage klein bleibt", () => {
  const list = avoidCircles([line(0, 30, 60), line(60, 90)], at(90), at(0));
  assert.ok(list.length <= 80, String(list.length));
  assert.equal(list[0].r, 300);
});

test("avoidCircles: sehr kurze Runde behält Platz an den Enden", () => {
  const list = avoidCircles([line(0, 1)], at(1), at(0));
  assert.ok(list.length > 3);
  assert.ok(list.every((c) => distance(c, at(0)) > 100));
});

test("locatePass: am Start der Rundtour zählt der Anfang, nach der Runde das Ende", () => {
  const r = line(0, 0.5, 1, 1.5, 2, 1.5, 1, 0.5, 0), L = r.points.at(-1).dist;
  assert.equal(locatePass(r, at(0), 0).dist, 0);
  assert.equal(locatePass(r, at(0), L - 400).dist, L);
  assert.equal(locatePass(r, at(1), 600).index, 2);            // hin
  assert.equal(locatePass(r, at(1), 2600).index, 6);           // zurück auf demselben Weg
  assert.equal(locatePass(r, at(2.1), 0).index, 4);
  assert.ok(Math.abs(locatePass(r, at(2.1), 0).off - 100) < 2);
});

// Lage wie in einer echten Runde in Hamburg: Der Weg 3 → 4 kreuzt den Weg 7 → 8.
const START = { lat: 53.59, lon: 9.96 };
const place = ([name, x, y]) => ({ name, lat: START.lat + (1790 - y) * 2.4e-5, lon: START.lon + (x - 840) * 4e-5 });
const RUNDE = [["1", 915, 1760], ["2", 928, 1434], ["3", 820, 1042], ["4", 277, 1062], ["5", 80, 830], ["6", 128, 604],
  ["7", 263, 440], ["8", 712, 1333], ["9", 728, 1714], ["10", 791, 1857]].map(place);
const names = (list) => list.map((p) => p.name).join(" ");

test("untangle: dreht nur das Stück zwischen den gekreuzten Wegen um (A-018)", () => {
  const list = untangle(START, RUNDE);
  assert.equal(names(list), "1 2 3 7 6 5 4 8 9 10");
  assert.equal(untangle(START, list), null);                     // jetzt kreuzt sich nichts mehr
});

test("untangle: auch bei wild gesetzten Punkten bleibt keine Kreuzung und kein Punkt fehlt", () => {
  let z = 7;
  const random = () => (z = (z * 16807) % 2147483647) / 2147483647;
  for (let i = 0; i < 200; i++) {
    const pts = Array.from({ length: 3 + i % 12 }, (_, j) => place([String(j).padStart(2, "0"), random() * 1000, random() * 1800]));
    const list = untangle(START, pts);
    if (!list) continue;
    assert.equal(untangle(START, list), null);
    assert.deepEqual(list.map((p) => p.name).sort(), pts.map((p) => p.name));
  }
});

test("untangle: ohne Kreuzung bleibt die Reihenfolge", () => {
  assert.equal(untangle(START, []), null);
  assert.equal(untangle(START, RUNDE.slice(0, 2)), null);
  assert.equal(untangle(START, RUNDE.slice(0, 5)), null);
});

test("passIndices: Punkte der Reihe nach, auch wenn Hin- und Rückweg übereinanderliegen (A-020)", () => {
  const p = line(0, 1, 2, 3, 2, 1, 0).points;
  assert.deepEqual(passIndices(p, [at(0), at(3), at(0)]), [0, 3, 6]);
  assert.deepEqual(passIndices(p, [at(0), at(1), at(3), at(1), at(0)]), [0, 1, 3, 5, 6]);
  assert.deepEqual(passIndices(p, [at(0), at(2.1), at(0)]).length, 3);
  assert.equal(passIndices(p.slice(0, 2), [at(0), at(1), at(0)]), null);
});

test("sharedPart: Anteil auf schon benutzten Wegen entscheidet über einen zweiten Versuch (A-020)", () => {
  const circles = avoidCircles([line(0, 5)], at(5), at(0));
  assert.ok(sharedPart(line(5, 0), circles) > 0.5);                                   // derselbe Weg zurück
  const aside = line(5, 0); aside.points.forEach((q) => (q.lon += 0.01));             // Parallelweg, 700 m daneben
  assert.equal(sharedPart(aside, circles), 0);
  assert.equal(sharedPart({ points: [{ ...at(0), dist: 0 }] }, circles), 0);
});
