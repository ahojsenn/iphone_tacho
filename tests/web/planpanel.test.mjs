// Regeln des Bedienfelds beim Planen (A-004).
import { test } from "node:test";
import assert from "node:assert/strict";
import { freeAreas, planSituation, stageFor, stageAfterDrag, maxPanelHeight, panelParts } from "../../build/web-logic.mjs";

const SMALL = 0, MEDIUM = 1, LARGE = 2;
const q = (situation, more = {}) => ({ situation, hasDest: situation !== "empty", imported: false, vias: 0, far: false, ...more });

test("planSituation: Lage der Planung", () => {
  assert.equal(planSituation(false, false, false, null, false), "empty");
  assert.equal(planSituation(true, true, false, null, false), "rough");
  assert.equal(planSituation(true, false, false, "Fehler", true), "error");
  assert.equal(planSituation(true, false, true, null, true), "busy");
  // Nichts berechnet und nichts in Arbeit: kein endloses „wird berechnet“.
  assert.equal(planSituation(true, false, false, null, false), "open");
  assert.equal(planSituation(true, false, false, null, true), "done");
  // Rundtour ohne Wendepunkt (A-017): geht allem anderen vor.
  assert.equal(planSituation(true, true, false, "Fehler", false, true), "turn");
  // Ein alter Fehler zählt nicht mehr, wenn grob geplant wird oder das Ziel fehlt.
  assert.equal(planSituation(true, true, false, "Fehler", false), "rough");
  assert.equal(planSituation(false, false, false, "Fehler", false), "empty");
});

test("stageFor: ohne Ziel, in der Grobplanung und bei Fehlern öffnet sich Mittel", () => {
  for (const situation of ["empty", "rough", "error", "open"])
    for (const stage of [SMALL, MEDIUM, LARGE]) assert.equal(stageFor(stage, situation), MEDIUM);
});

test("stageFor: nach der Berechnung Klein, aber Groß bleibt groß", () => {
  assert.equal(stageFor(SMALL, "done"), SMALL);
  assert.equal(stageFor(MEDIUM, "done"), SMALL);
  assert.equal(stageFor(LARGE, "done"), LARGE);
});

test("stageFor: während der Berechnung ändert sich die Stufe nicht", () => {
  for (const stage of [SMALL, MEDIUM, LARGE]) assert.equal(stageFor(stage, "busy"), stage);
});

test("stageAfterDrag: Wischen nach oben und unten, mit Anschlag", () => {
  assert.equal(stageAfterDrag(SMALL, 100), MEDIUM);
  assert.equal(stageAfterDrag(SMALL, 300), LARGE);
  assert.equal(stageAfterDrag(LARGE, -100), MEDIUM);
  assert.equal(stageAfterDrag(LARGE, -300), SMALL);
  assert.equal(stageAfterDrag(LARGE, 100), LARGE);
  assert.equal(stageAfterDrag(SMALL, -100), SMALL);
  assert.equal(stageAfterDrag(MEDIUM, 20), MEDIUM);
});

test("maxPanelHeight: mindestens 25 % des Bildschirms bleiben für die Karte", () => {
  for (const h of [568, 667, 844, 390]) {
    const gap = 16, free = h - maxPanelHeight(h, gap) - gap;
    assert.ok(free >= h * 0.25, `${h}: ${free}`);
  }
});

test("panelParts: Klein zeigt nur die Kopfwerte mit Farbpunkt", () => {
  assert.deepEqual(panelParts(SMALL, q("done")), ["title", "profileTag", "stats", "trafficDot", "probe"]);
  assert.deepEqual(panelParts(SMALL, q("rough")), ["title", "roughTag", "estimate"]);
});

test("panelParts: Mittel zeigt Punkte, Profil und das Wort zum Verkehr", () => {
  assert.deepEqual(panelParts(MEDIUM, q("done")), ["title", "stats", "trafficWord", "probe", "points", "swap", "addVia", "profile", "extend"]);
  assert.deepEqual(panelParts(MEDIUM, q("empty")), ["question", "points", "roundTour", "profile"]);
});

test("panelParts: Knopf passend zur Lage", () => {
  const buttons = (x) => panelParts(MEDIUM, x).filter((p) => ["calculate", "retry", "toRough"].includes(p));
  assert.deepEqual(buttons(q("rough")), ["calculate"]);
  assert.deepEqual(buttons(q("error")), ["retry"]);
  assert.deepEqual(buttons(q("busy")), []);
  assert.deepEqual(buttons(q("open")), ["calculate"]);
  assert.deepEqual(buttons(q("done")), []);
  assert.deepEqual(buttons(q("done", { vias: 1 })), ["toRough"]);
  assert.deepEqual(buttons(q("done", { far: true })), ["toRough"]);
});

test("panelParts: Groß zeigt zusätzlich Profil, Belag, Verkehr, Vergleich und Etappen", () => {
  const extra = (x) => panelParts(LARGE, x).filter((p) => !panelParts(MEDIUM, x).includes(p));
  assert.deepEqual(extra(q("done")), ["elevation", "surface", "traffic", "compare", "stages"]);
  assert.deepEqual(extra(q("rough")), ["stages"]);
  assert.deepEqual(extra(q("empty")), []);
});

test("panelParts: GPX-Tour mit Hinweis, ohne Belag und Verkehr", () => {
  const parts = panelParts(LARGE, q("done", { imported: true }));
  assert.ok(parts.includes("importNote") && parts.includes("elevation"));
  assert.ok(!parts.some((p) => ["surface", "traffic", "trafficWord", "trafficDot"].includes(p)));
  assert.ok(panelParts(SMALL, q("done", { imported: true })).includes("importNote"));
});

test("freeAreas: über dem Bedienfeld, bei breitem Bildschirm auch daneben", () => {
  const corner = { left: 336, right: 380, top: 10, bottom: 54 };
  const phone = freeAreas({ w: 390, h: 760, lowest: 748 }, { left: 8, right: 382, top: 190, bottom: 744 }, corner);
  assert.deepEqual(phone, [{ top: 70, bottom: 586, left: 24, right: 24 }, { top: 52, bottom: 586, left: 24, right: 70 }]);
  const wide = freeAreas({ w: 844, h: 390, lowest: 378 }, { left: 8, right: 528, top: 100, bottom: 374 }, { ...corner, left: 790, right: 834 });
  assert.deepEqual(wide[2], { top: 52, bottom: 28, left: 544, right: 70 });
  // Ohne Bedienfeld und Menü: nur die Quellenangabe bleibt frei.
  assert.equal(freeAreas({ w: 390, h: 760, lowest: 748 }, null, null)[0].bottom, 28);
});

test("panelParts: beim Wählen auf der Karte nur der Hinweis, in jeder Stufe (A-016)", () => {
  for (const stage of [SMALL, MEDIUM, LARGE])
    for (const situation of ["empty", "done", "rough"]) assert.deepEqual(panelParts(stage, q(situation, { picking: true })), ["pick"]);
});

test("panelParts: Rundtour ohne Wendepunkt erklärt den nächsten Schritt (A-017)", () => {
  assert.deepEqual(panelParts(MEDIUM, q("turn")), ["title", "turnHint", "points", "addVia", "profile"]);
  assert.equal(stageFor(SMALL, "turn"), MEDIUM);
});

test("panelParts: Sortieren nur bei einer Kreuzung und nicht während der Berechnung (A-018)", () => {
  const shows = (stage, situation, crossing) => panelParts(stage, q(situation, { crossing, vias: 4 })).includes("untangle");
  assert.ok(shows(MEDIUM, "done", true) && shows(LARGE, "done", true) && shows(MEDIUM, "rough", true));
  assert.ok(!shows(MEDIUM, "done", false) && !shows(MEDIUM, "busy", true) && !shows(SMALL, "done", true));
});

test("panelParts: „Weiter ab Ziel“ bei jeder Tour mit Ziel, nicht bei Rundtouren (A-022)", () => {
  const shows = (situation, more) => panelParts(MEDIUM, q(situation, more)).includes("extend");
  assert.ok(shows("done") && shows("rough") && shows("error") && shows("open"));
  assert.ok(!shows("empty") && !shows("busy") && !shows("done", { round: true }));
});
