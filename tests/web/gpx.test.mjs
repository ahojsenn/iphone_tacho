// Wegpunkte im GPX (A-019): Was gesichert wird, kommt beim Laden genauso zurück.
import { test } from "node:test";
import assert from "node:assert/strict";
import { gpxMarks, pointsFromMarks } from "../../build/web-logic.mjs";

const A = { name: "A", lat: 1, lon: 1 }, B = { name: "B", lat: 2, lon: 2 }, C = { name: "C", lat: 3, lon: 3, stop: true }, Z = { name: "Z", lat: 4, lon: 4 };

test("Tour mit Ziel: Punkte, Reihenfolge und Etappenende bleiben", () => {
  const marks = gpxMarks({ round: false }, [A, B, C, Z]);
  assert.deepEqual(marks.map((m) => m.type), ["Tacho Start", "Tacho Zwischenhalt", "Tacho Zwischenhalt, Etappenende", "Tacho Ziel"]);
  assert.deepEqual(pointsFromMarks(marks), { start: A, dest: Z, vias: [B, C], round: false });
});

test("Rundtour: Das Ende liegt auf dem Start und wird nur in der Grobplanung ausgegeben", () => {
  const pts = [A, B, C, A], plan = { round: true }, back = { start: A, dest: A, vias: [B, C], round: true };
  assert.equal(gpxMarks(plan, pts).length, 3);
  assert.equal(gpxMarks(plan, pts, true).length, 4);
  assert.deepEqual(pointsFromMarks(gpxMarks(plan, pts)), back);
  assert.deepEqual(pointsFromMarks(gpxMarks(plan, pts, true)), back);
});

test("Fremde Dateien: Punkte werden nicht zu Zwischenhalten", () => {
  assert.equal(pointsFromMarks([]), null);
  assert.equal(pointsFromMarks([{ name: "Café", lat: 1, lon: 1, type: null }, { name: "Turm", lat: 2, lon: 2, type: "POI" }]), null);
  assert.equal(pointsFromMarks([{ ...A, type: "Tacho Start" }]), null);
  assert.equal(pointsFromMarks([{ lat: 1, lon: 1, type: "Tacho Start" }, { ...Z, type: "Tacho Ziel" }]).start.name, "Punkt");
});
