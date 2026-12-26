// Holt reine Funktionen aus dem eingebetteten <script> von docs/index.html und schreibt sie als
// ES-Modul nach build/web-logic.mjs. So lassen sich die Funktionen testen, ohne docs/ zu ändern
// oder einen Build-Schritt für die Web-App einzuführen.
//
// Neue Funktion testbar machen: Namen in FUNCTIONS ergänzen (Abhängigkeiten zuerst).
// Erlaubt sind nur Funktionen ohne Zugriff auf DOM, Karte oder Netz.
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

export const FUNCTIONS = ["distance", "bearing", "climb", "freeAreas",
  "planSituation", "stageFor", "stageAfterDrag", "maxPanelHeight", "panelParts",
  "copyPlan", "resumeAction", "tourTime", "legCount", "askBeforeCalculating", "cancelAction", "recordingOnLoad", "stageEnds", "longPressAction",
  "windowDist", "windowPercent", "keepInside", "guideProfile", "startInfo", "laneOffsets", "tagPlace", "smoothLine", "locationHint", "tourName", "avoidCircles", "locatePass", "untangle", "gpxMarks", "pointsFromMarks", "passIndices", "sharedPart", "rideDist", "rideToRoute", "ferryLeg", "classifySurface", "carsPerMinute", "decodeLand", "isLand", "overSea", "sightKind", "pickSights", "sightGrid"];

const root = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
export const OUT = join(root, "build", "web-logic.mjs");

/** Inhalt des ersten <script> ohne src-Attribut. */
export function inlineScript(html) {
  const m = html.match(/<script>([\s\S]*?)<\/script>/);
  if (!m) throw new Error("Kein eingebettetes <script> gefunden");
  return m[1];
}

/** Index der schließenden Klammer zu der öffnenden bei `open`; überspringt Strings und Kommentare. */
function matchBrace(src, open) {
  let depth = 0;
  for (let i = open; i < src.length; i++) {
    const c = src[i];
    if (c === '"' || c === "'" || c === "`") {
      for (i++; i < src.length && src[i] !== c; i++) if (src[i] === "\\") i++;
    } else if (c === "/" && src[i + 1] === "/") {
      i = src.indexOf("\n", i);
    } else if (c === "/" && src[i + 1] === "*") {
      i = src.indexOf("*/", i) + 1;
    } else if (c === "{") depth++;
    else if (c === "}" && --depth === 0) return i;
  }
  throw new Error("Klammer ohne Gegenstück ab Position " + open);
}

/** Quelltext der Funktionsdeklaration `function name(...) {...}` auf oberster Ebene. */
export function extractFunction(src, name) {
  const m = new RegExp(`^function ${name}\\(`, "m").exec(src);
  if (!m) throw new Error(`Funktion ${name} nicht in docs/index.html gefunden`);
  const end = matchBrace(src, src.indexOf("{", m.index));
  return src.slice(m.index, end + 1);
}

export function build() {
  const src = inlineScript(readFileSync(join(root, "docs", "index.html"), "utf8"));
  const body = FUNCTIONS.map((n) => extractFunction(src, n)).join("\n\n");
  mkdirSync(dirname(OUT), { recursive: true });
  writeFileSync(OUT, `// Automatisch erzeugt aus docs/index.html durch tests/web/extract.mjs. Nicht bearbeiten.\n"use strict";\n\n${body}\n\nexport { ${FUNCTIONS.join(", ")} };\n`);
  return OUT;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) console.log("geschrieben:", build());
