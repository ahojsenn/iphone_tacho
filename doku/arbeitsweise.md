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

### Karten per Label verschieben

Wer kein Recht auf das Board hat, aber auf die Issues (etwa eine Automatik), verschiebt Karten über ein
Label am Issue. Der Workflow [`board-status.yml`](../.github/workflows/board-status.yml) legt die Karte an,
falls sie fehlt, setzt den Status und entfernt das Label wieder.

| Label | Spalte |
|---|---|
| `status:backlog` | Backlog |
| `status:refinement` | Refinement |
| `status:ready` | Ready for Development |
| `status:entwicklung` | In Entwicklung |

- „Fertig“ hat kein Label: Diesen Status setzt GitHub beim Schließen des Issues.
- Wer weiterschiebt, regelt unverändert die Tabelle oben. Eine Automatik setzt `status:refinement` und
  `status:ready` nur auf ausdrückliche Anweisung des Inhabers.
- Der Job läuft nur, wenn der Inhaber (oder eine App in seinem Namen) das Label setzt, und nur auf einem
  gehosteten Runner.
- Er braucht das Repository-Secret `PROJECT_TOKEN`: ein klassischer GitHub-Token, der nur das Recht
  `project` hat. Er gilt für alle Projekte des Inhabers. Läuft er ab oder fehlt er, schlägt der Job fehl
  und das Label bleibt stehen.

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
| `ios` | Auf dem [eigenen Runner](#eigener-runner): App bauen und testen im iOS-Simulator mit `xcodebuild test` und Code Coverage (Test-Target `TachoTests`, Swift Testing) | `tools/ci/ios-test.sh <Schwelle>` (braucht einen installierten iOS-Simulator) |
| `changes` | Prüft, ob Swift-Code oder das Xcode-Projekt geändert wurde | – |

**Web-Tests:** Die Web-App hat keinen Build-Schritt und soll keinen bekommen. Deshalb holt
[`tests/web/extract.mjs`](../tests/web/extract.mjs) ausgewählte reine Funktionen (ohne DOM, Karte, Netz)
aus dem eingebetteten Skript in `docs/index.html` und schreibt sie nach `build/web-logic.mjs`
(nicht im Repository). Tests liegen in `tests/web/*.test.mjs`. Eine neue Funktion wird testbar, indem
ihr Name in `FUNCTIONS` in `extract.mjs` ergänzt wird. Die Web-Abdeckung bezieht sich auf diese
herausgelösten Funktionen, nicht auf die ganze `index.html`.

**iOS-Tests:** Liegen in `TachoTests/` und werden automatisch ins Test-Target aufgenommen. Gebaut wird
ohne Signieren, es sind keine Schlüssel nötig. DerivedData und Testergebnisse liegen in `build/ios`
im Arbeitsverzeichnis und werden nach jedem Lauf gelöscht.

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
| `ios` | Zeilen im Target `Tacho.app` | 23,5 % (2026-12-14; ein großer Teil davon entsteht beim Start der App als Testumgebung) | 22 % | `.github/workflows/tests.yml`, `IOS_MIN_COVERAGE` |

## Eigener Runner

**Wofür:** Der Job `ios` läuft auf einem selbst gehosteten GitHub-Actions-Runner auf dem MacBook des
Repository-Inhabers (Name `macbook-tacho`, Labels `self-hosted`, `macOS`, `tacho-ios`). Gehostete
macOS-Runner sind teuer und standen zeitweise lange in der Warteschlange.

### Sicherheitsregeln

Das Repository ist öffentlich. Ein selbst gehosteter Runner führt Code mit den Rechten des Benutzers auf
dem MacBook aus. Deshalb gilt:

- Auf dem MacBook läuft nur Code des Inhabers aus diesem Repository. Der Job `ios` hat die Bedingung
  `github.actor == 'ahojsenn'` und läuft bei Pull Requests nur, wenn der Branch in diesem Repository liegt
  (`head.repo.full_name == github.repository`), nie für Forks.
- Kein `pull_request_target`, keine Secrets im Job, `permissions: contents: read`, Checkout ohne
  gespeicherten Token (`persist-credentials: false`).
- Workflows aus Pull Requests aller externen Beitragenden laufen erst nach Freigabe
  (Settings → Actions → General → „Approval for running fork pull request workflows from contributors“:
  „Require approval for all external contributors“).
- Standardrechte des `GITHUB_TOKEN`: nur lesen.
- Der Runner ist nur für dieses Repository registriert und liegt außerhalb des Repositorys in
  `~/actions-runner-tacho`. Registrierungsschlüssel und Zugangsdaten des Runners kommen nie ins Repository.
- Signiert wird in CI nicht (`CODE_SIGNING_ALLOWED=NO`); der Signier-Schlüsselbund aus
  `tools/deploy.sh` wird nicht benutzt.

**Pull Requests aus Forks:** Für sie wird `ios` übersprungen, und ein übersprungener Job zählt bei
erforderlichen Status-Checks als bestanden. Ein Fork-Pull-Request mit Swift-Änderungen wäre also grün,
ohne dass iOS-Tests gelaufen sind. Deshalb: Fork-Pull-Requests nicht direkt mergen, sondern zuerst den
Code lesen, ihn in einen Branch dieses Repositorys übernehmen (etwa `gh pr checkout NN`, dann pushen)
und dort die Tests laufen lassen, oder „Tests“ von Hand mit `workflow_dispatch` anstoßen. Erst mergen,
wenn `ios` dort grün war.

### Start und Stopp

Der Runner läuft nicht als Dienst, sondern nur, wenn er von Hand gestartet wird:

```sh
cd ~/actions-runner-tacho
./run.sh          # startet im Vordergrund, wartet auf Jobs („Listening for Jobs“)
# Ctrl-C          # stoppt ihn; ein laufender Job wird abgebrochen
```

Ist der Runner aus, bleibt der Job `ios` bis zu 24 Stunden in der Warteschlange und läuft los, sobald
der Runner startet.

Später als Dienst (startet bei der Anmeldung automatisch):

```sh
cd ~/actions-runner-tacho
./svc.sh install && ./svc.sh start     # einrichten und starten
./svc.sh status                        # Zustand
./svc.sh stop && ./svc.sh uninstall    # Dienst wieder entfernen
```

Runner ganz entfernen (abmelden bei GitHub, dann Ordner löschen):

```sh
cd ~/actions-runner-tacho
./config.sh remove --token "$(gh api -X POST repos/ahojsenn/iphone_tacho/actions/runners/remove-token --jq .token)"
cd ~ && rm -rf ~/actions-runner-tacho
```

Voraussetzungen auf dem MacBook: Xcode mit iOS-Simulator (`xcodebuild -downloadPlatform iOS`, wenn
`xcrun simctl list runtimes` keine iOS-Version zeigt).

### Ausweichweg über gehostete Runner

Ist das MacBook aus: Actions → „Tests“ → „Run workflow“, Branch wählen, bei „runner“ **gehostet**
auswählen. Dann läuft derselbe iOS-Test auf `macos-latest` (kostet macOS-Minuten und kann warten).
Von der Kommandozeile:

```sh
gh workflow run tests.yml --ref <branch> -f runner=gehostet
```
