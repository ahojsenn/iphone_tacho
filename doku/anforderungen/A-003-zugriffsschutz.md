# A-003: Zugriffsschutz für den eigenen Server

| Feld | Wert |
|---|---|
| ID | A-003 |
| Titel | Eigener Server nur für berechtigte Nutzer |
| Priorität | hoch |
| Status | offen |

## Nutzen

Ein offen erreichbarer Server würde fremde Last, Kosten und Missbrauch anziehen.

## Akzeptanzkriterien

- [ ] Anfragen ohne gültige Berechtigung werden abgewiesen.
- [ ] Zugangsdaten stehen weder im Repository noch im ausgelieferten Code der Web-App; sie werden auf dem Gerät eingegeben und lokal gespeichert.
- [ ] Die Verbindung zum Server ist verschlüsselt (HTTPS).
- [ ] Einzelne Berechtigungen lassen sich entziehen, ohne alle anderen Nutzer neu einzurichten.
- [ ] Eine Begrenzung der Anfragen je Nutzer verhindert Überlastung.

## Verweise

- Voraussetzung: [A-002 Eigener Server](A-002-eigener-server.md)
- Entscheidungen: [E-001 Eigener BRouter-Server](../entscheidungen/E-001-eigener-brouter-server.md)
- Offene Frage: [Zugriffsschutz](../offene-fragen.md#zugriffsschutz-für-einen-eigenen-server)
- Änderungen: noch keine, siehe [Änderungsprotokoll](../aenderungen.md)
