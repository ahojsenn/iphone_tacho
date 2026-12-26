// Lange Touren (A-008).
import { test } from "node:test";
import assert from "node:assert/strict";
import { tourTime, legCount, askBeforeCalculating, cancelAction, panelParts, guideProfile } from "../../build/web-logic.mjs";

test("tourTime: ab zehn Stunden nur volle Stunden", () => {
  assert.equal(tourTime(45 * 60), "45 min");
  assert.equal(tourTime(2 * 3600 + 5 * 60), "2:05 h");
  assert.equal(tourTime(9 * 3600 + 59 * 60), "9:59 h");
  assert.equal(tourTime(10 * 3600 + 20 * 60), "10 h");
  assert.equal(tourTime(52 * 3600 + 40 * 60), "53 h");
});

test("legCount: Zahl der Anfragen je Abschnitt", () => {
  assert.equal(legCount([100], 120, 80), 1);
  assert.equal(legCount([121], 120, 80), 2);
  assert.equal(legCount([700], 120, 80), 9);
  assert.equal(legCount([100, 110, 170], 120, 80), 5);
});

test("askBeforeCalculating: nur bei Abschnitten über der Grenze", () => {
  assert.equal(askBeforeCalculating([700], 200), true);
  assert.equal(askBeforeCalculating([200, 180], 200), false);
  assert.equal(askBeforeCalculating([90, 201], 200), true);
});

test("cancelAction: Abbrechen verliert nichts", () => {
  assert.equal(cancelAction(true, true), "undo");
  assert.equal(cancelAction(false, true), "keep");
  assert.equal(cancelAction(false, false), "rough");
});

test("Bedienfeld: Grobplanung ist in jeder Stufe benannt, das Profil steht in der kleinen Ansicht", () => {
  const q = (situation) => ({ situation, hasDest: true, imported: false, vias: 0, far: true });
  for (const stage of [0, 1, 2]) {
    assert.ok(panelParts(stage, q("rough")).includes("roughTag"));
    assert.equal(panelParts(stage, q("done")).includes("profileTag"), stage === 0);
  }
});

test("guideProfile: Leitweg passend zum Profil, zu Fuß auf Wanderwegen (A-012)", () => {
  assert.equal(guideProfile("hiking-mountain"), "foot-hiking");
  assert.equal(guideProfile("fastbike-lowtraffic"), "cycling-road");
  assert.equal(guideProfile("gravel"), "cycling-mountain");
  assert.equal(guideProfile("trekking"), "cycling-regular");
});
