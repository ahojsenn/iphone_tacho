// Aufzeichnung nach dem Öffnen der Seite (A-009).
import { test } from "node:test";
import assert from "node:assert/strict";
import { recordingOnLoad } from "../../build/web-logic.mjs";

const H = 3600000, now = 1000 * H;

test("recordingOnLoad: ohne Einschalten wird nicht aufgezeichnet", () => {
  assert.equal(recordingOnLoad(false, now - 1000, now, 3 * H), false);
  assert.equal(recordingOnLoad(false, 0, now, 3 * H), false);
});

test("recordingOnLoad: Neuladen während der Fahrt zeichnet weiter", () => {
  assert.equal(recordingOnLoad(true, now - 1000, now, 3 * H), true);
  assert.equal(recordingOnLoad(true, now - 2.9 * H, now, 3 * H), true);
});

test("recordingOnLoad: nach langer Pause nicht einfach weiter", () => {
  assert.equal(recordingOnLoad(true, now - 3 * H, now, 3 * H), false);
  assert.equal(recordingOnLoad(true, 0, now, 3 * H), false);
});
