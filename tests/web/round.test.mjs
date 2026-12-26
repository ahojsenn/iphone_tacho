// Rundtour (A-017): Name, Meiden des Hinwegs, Stelle auf der Route beim Fahren.
import { test } from "node:test";
import assert from "node:assert/strict";
import { tourName, avoidCircles, locatePass, distance } from "../../build/web-logic.mjs";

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
