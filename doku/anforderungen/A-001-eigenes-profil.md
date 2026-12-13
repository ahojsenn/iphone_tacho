# A-001: Eigenes BRouter-Profil

| Feld | Wert |
|---|---|
| ID | A-001 |
| Titel | Eigene BRouter-Profile mit Masse und Leistung |
| Priorität | mittel |
| Status | offen |

## Nutzen

Fahrzeit und Routenwahl sollen zum tatsächlichen Gespann aus Fahrer und Rad passen, statt auf den
Standardannahmen der öffentlichen Profile zu beruhen.

## Akzeptanzkriterien

- [ ] Es gibt mindestens ein eigenes BRouter-Profil, das Fahrermasse, Fahrzeugmasse und Dauerleistung als Parameter nutzt.
- [ ] Die Parameter sind in der App einstellbar und werden nur lokal auf dem Gerät gespeichert.
- [ ] Bei gleicher Route ändert sich die berechnete Fahrzeit nachvollziehbar, wenn Masse oder Leistung geändert werden.
- [ ] Das Profil liegt als Datei im Repository, ohne personenbezogene Standardwerte.
- [ ] Die bestehenden Profile (Trekking, Rennrad, Rennrad autoarm, Ruhig & sicher, Gravel) bleiben nutzbar.

## Verweise

- Voraussetzung: [A-002 Eigener Server](A-002-eigener-server.md), da der öffentliche Dienst keine eigenen Profile dauerhaft vorhält
- Entscheidungen: [E-001 Eigener BRouter-Server](../entscheidungen/E-001-eigener-brouter-server.md),
  [E-002 Lizenz BRouter](../entscheidungen/E-002-lizenz-brouter.md)
- Änderungen: noch keine, siehe [Änderungsprotokoll](../aenderungen.md)
