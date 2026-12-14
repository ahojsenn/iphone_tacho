# Arbeitsweise

So wird an Tacho gearbeitet: Jede Änderung beginnt als Karte im GitHub-Projekt „Tacho“, wird bis zur
Definition of Ready geschärft, dann testgetrieben in einem Branch gebaut und über einen Pull Request
gemergt. Karten in „Ready for Development“ dürfen auch automatisiert gebaut werden; deshalb müssen sie
ohne Rückfragen umsetzbar und ihre Akzeptanzkriterien automatisch prüfbar sein.

## Ablauf

| Status | Bedeutung | Wer schiebt weiter |
|---|---|---|
| **Backlog** | Ideen und Wünsche, ungeordnet. Jede neue Karte landet hier. | Inhaber des Repositorys |
| **Refinement** | Die Karte wird geschärft: Nutzen, Akzeptanzkriterien, Verweis auf A-NNN, offene Fragen klären. | Inhaber des Repositorys |
| **Ready for Development** | Erfüllt die [Definition of Ready](#definition-of-ready). Ab hier darf gebaut werden, auch automatisiert. | Inhaber des Repositorys |
| **In Entwicklung** | Zuerst Tests aus den Akzeptanzkriterien, dann Code, alles in einem Branch mit Pull Request. | wer baut (Mensch oder Automatik) |
| **Fertig** | Pull Request gemergt, Tests grün. Erfüllt die [Definition of Done](#definition-of-done). | GitHub, automatisch beim Schließen |

Neue Karten entstehen über die Issue-Vorlagen
[Anforderung](../.github/ISSUE_TEMPLATE/anforderung.yml) oder [Fehler](../.github/ISSUE_TEMPLATE/fehler.yml).
Leere Issues ohne Vorlage sind abgeschaltet.

### In Entwicklung, Schritt für Schritt

1. Branch von `main` anlegen, Name `<issue-nummer>-<kurzname>`, etwa `12-eigenes-profil`.
2. Für jedes Akzeptanzkriterium zuerst einen Test schreiben, der fehlschlägt.
3. Code schreiben, bis die Tests grün sind.
4. Doku anpassen: Status der Anforderung in `doku/anforderungen/` und in [README.md](README.md),
   Eintrag in [aenderungen.md](aenderungen.md).
5. Pull Request nach der [Vorlage](../.github/pull_request_template.md) öffnen, mit `Closes #NN`.
6. GitHub Actions müssen grün sein. Der Inhaber des Repositorys gibt frei und mergt.

## Definition of Ready

Eine Karte ist bereit für die Entwicklung, wenn sie hat:

- [ ] Nutzen in einem Satz.
- [ ] Prüfbare Akzeptanzkriterien, aus denen sich Tests ableiten lassen.
- [ ] Verweis auf die Anforderung in [anforderungen/](anforderungen/) (A-NNN), falls vorhanden.
- [ ] Umfang klein genug für einen Pull Request.
- [ ] Keine offenen Fragen oder Abhängigkeiten.

## Definition of Done

Eine Karte ist fertig, wenn:

- [ ] Jedes Akzeptanzkriterium durch mindestens einen automatischen Test abgedeckt ist.
- [ ] Alle Tests in GitHub Actions grün sind und die Testabdeckung nicht gesunken ist.
- [ ] Der Pull Request vom Inhaber des Repositorys freigegeben und gemergt ist; die Karte schließt sich über `Closes #NN`.
- [ ] Die Doku angepasst ist (Anforderungsstatus, [aenderungen.md](aenderungen.md)).

## Tests

Die Pipeline [`.github/workflows/tests.yml`](../.github/workflows/tests.yml) läuft bei jedem Pull Request
auf `main` und bei jedem Push auf `main`.

| Job | Was | Lokal ausführen |
|---|---|---|
| `web` | Logik der Web-App aus `docs/index.html` mit `node:test` (Node ≥ 22.5), ohne Abhängigkeiten | `npm test` |
| `ios` | App bauen und testen im iOS-Simulator mit `xcodebuild test` und Code Coverage (Test-Target `TachoTests`, Swift Testing) | `tools/ci/ios-test.sh <Schwelle>` (braucht einen installierten iOS-Simulator) |
| `changes` | Prüft, ob Swift-Code oder das Xcode-Projekt geändert wurde | – |

**Web-Tests:** Die Web-App hat keinen Build-Schritt und soll keinen bekommen. Deshalb holt
[`tests/web/extract.mjs`](../tests/web/extract.mjs) ausgewählte reine Funktionen (ohne DOM, Karte, Netz)
aus dem eingebetteten Skript in `docs/index.html` und schreibt sie nach `build/web-logic.mjs`
(nicht im Repository). Tests liegen in `tests/web/*.test.mjs`. Eine neue Funktion wird testbar, indem
ihr Name in `FUNCTIONS` in `extract.mjs` ergänzt wird. Die Web-Abdeckung bezieht sich auf diese
herausgelösten Funktionen, nicht auf die ganze `index.html`.

**iOS-Tests:** Liegen in `TachoTests/` und werden automatisch ins Test-Target aufgenommen. Gebaut wird
ohne Signieren, es sind keine Schlüssel nötig.

**macOS-Minuten:** Der Job `ios` läuft nur, wenn sich etwas unter `Tacho/`, `TachoTests/`,
`Tacho.xcodeproj/`, `Config/`, `tools/ci/ios-test.sh` oder am Workflow geändert hat. Sonst wird er
übersprungen; ein übersprungener Job gilt für die Branch-Regel als bestanden.

### Schwellenwerte für die Testabdeckung

Ein Job schlägt fehl, wenn die Abdeckung unter den Schwellenwert fällt. Die Schwellenwerte liegen knapp
unter dem jeweils erreichten Stand und **dürfen nur steigen**. Wer die Abdeckung deutlich erhöht, hebt
den Schwellenwert im selben Pull Request an und trägt ihn hier ein.

| Job | Gemessen | Stand | Schwellenwert | Wo eingestellt |
|---|---|---|---|---|
| `web` | Zeilen / Funktionen / Zweige in `build/web-logic.mjs` | 100 % / 100 % / 100 % (2026-12-14) | 95 % / 95 % / 90 % | `package.json`, Skript `test` |
| `ios` | Zeilen im Target `Tacho.app` | IOS_STAND | IOS_SCHWELLE | `.github/workflows/tests.yml`, `IOS_MIN_COVERAGE` |
