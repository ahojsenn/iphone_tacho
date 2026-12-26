// Highlights aus Wikipedia (A-023). Titel und Beschreibungen sind echte Einträge aus Köln und Ancona.
import { test } from "node:test";
import assert from "node:assert/strict";
import { sightKind, pickSights, sightGrid, distance } from "../../build/web-logic.mjs";

const YES = [
  ["Kölner Dom", "Kirche in Köln, Deutschland", "⛪"], ["Groß St. Martin", "Kirchengebäude in Köln, Deutschland", "⛪"],
  ["St. Cäcilien", "eine der 12 romanischen Kirchen Kölns", "⛪"], ["St. Georg (Köln)", "romanische Basilika in Köln", "⛪"],
  ["Cellitinnenkloster Zederwald", "ehemaliges Kloster in Köln, Deutschland", "⛪"], ["Dom von Ancona", "Kathedrale in Italien", "⛪"],
  ["Museum Ludwig", "Museum der Stadt Köln für die Kunst des zwanzigsten und einundzwanzigsten Jahrhunderts", "🏛️"],
  ["Römisch-Germanisches Museum", "archäologisches Museum und Amt für Archäologische Bodendenkmalpflege des Kölner Stadtgebietes", "🏛️"],
  ["Schokoladenmuseum Köln", "Schokoladenmuseum in Köln", "🏛️"], ["Trajansbogen (Ancona)", "Triumphbogen in Ancona", "🏛️"],
  ["Hohenzollernbrücke (Köln)", "Eisenbahnbrücke über den Rhein in Köln", "🌉"], ["Deutzer Brücke", "Straßen- und Stadtbahnbrücke über den Rhein in Köln", "🌉"],
  ["Eigelsteintorburg", "Stadttorburg der mittelalterlichen Stadtmauer von Köln", "🏰"],
  ["Hahnentorburg", "eine von ursprünglich zwölf Torburgen in der mittelalterlichen Stadtbefestigung von Köln", "🏰"],
  ["Römerturm (Köln)", "Wehrturm in Köln", "🗼"], ["Die Trauernde", "Plastik zum Gedenken der Opfer des Zweiten Weltkriegs", "🗿"],
  ["Alter Markt (Köln)", "Platz und Straße im Stadtteil Köln-Altstadt/Nord", "🏘"], ["Schloss Benrath", "", "🏰"], ["Unterbacher See", "See in Deutschland", "💧"],
];
const NO = [
  ["Köln", "Millionenmetropole am Rhein und bevölkerungsreichste Stadt Nordrhein-Westfalens"], ["Ancona", "italienische Gemeinde"], ["Hamburg", ""],
  ["Köln-Innenstadt", "Stadtbezirk Nr. 1 der Stadt Köln"], ["RTL Television", "privater deutscher Fernsehkanal"], ["Domradio", "Bistumsradio des Erzbistums Köln"],
  ["Zentral-Dombau-Verein zu Köln", "Verein zur Förderung und Erhaltung des Kölner Dom"], ["Sal. Oppenheim", "deutsche Bank"],
  ["Köln Hauptbahnhof", "Knotenpunkt im deutschen Personenverkehrs-Eisenbahnnetz"], ["Mediapark", "Gewerbepark in Köln"], ["Kölnturm", "Hochhaus in Köln"],
  ["Haus Neuerburg (Unternehmen)", "Unternehmen der Zigarettenindustrie in Trier und ab 1918 in Köln"], ["Università Politecnica delle Marche", "Universität in Italien"],
  ["Agfa Foto-Historama", "Photographischer Museumsbestand des Museum Ludwig in Köln"], ["Hochschule für Musik und Tanz Köln", "Musikhochschule in Köln"],
  ["Regierungsbezirk Köln", "südlicher der beiden nordrheinischen Regierungsbezirke; südlichste Region in Nordrhein-Westfalen"], ["Sparkasse KölnBonn", "Sparkasse mit Sitz in Köln"],
];

test("sightKind: Sehenswürdigkeiten bekommen ein passendes Zeichen", () => {
  for (const [title, text, icon] of YES) assert.equal(sightKind(title, text), icon, title);
});

test("sightKind: Orte, Firmen, Sender, Behörden und Bahnhöfe fallen weg", () => {
  for (const [title, text] of NO) assert.equal(sightKind(title, text), null, title);
});

test("pickSights: lange Artikel zuerst, keine Überlappung, höchstens so viele wie erlaubt", () => {
  const list = [{ length: 5 }, { length: 90 }, { length: 50 }, { length: 70 }];
  const px = [[0, 0], [100, 100], [110, 105], [300, 300]];
  assert.deepEqual(pickSights(list, px, 9, 44), [1, 3, 0]);
  assert.deepEqual(pickSights(list, px, 2, 44), [1, 3]);
});

test("sightGrid: Felder decken den Ausschnitt ab, die Mitte zuerst, Umkreis höchstens 10 km", () => {
  const cells = sightGrid(6.7, 50.85, 7.2, 51.05, 11);
  assert.ok(cells.length >= 6 && cells.length <= 20, String(cells.length));
  assert.ok(cells.every((c) => c.radius <= 10000 && c.radius > 5000));
  for (const p of [{ lat: 50.85, lon: 6.7 }, { lat: 51.05, lon: 7.2 }, { lat: 50.94, lon: 6.95 }]) assert.ok(cells.some((c) => distance(c, p) <= c.radius));
  assert.ok(cells[0].far <= cells.at(-1).far);
});
