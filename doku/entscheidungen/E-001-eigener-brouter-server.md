# E-001: Eigener BRouter-Server ja oder nein

| Feld | Wert |
|---|---|
| ID | E-001 |
| Datum | 2026-12-13 (angelegt) |
| Status | offen |

## Kontext

Die App nutzt derzeit den öffentlichen Dienst brouter.de. Er ist kostenlos, bremst aber bei vielen
Anfragen und rechnet nur mit den dort vorhandenen Profilen; lange Strecken teilt Tacho deshalb schon
heute in Stücke von etwa 80 km. Eigene Profile mit Masse und Leistung ([A-001](../anforderungen/A-001-eigenes-profil.md))
sind damit nicht dauerhaft nutzbar.

## Entscheidung

Offen.

## Begründung

Abzuwägen:

- **Dafür:** eigene Profile, keine Last auf dem öffentlichen Dienst, eigene Grenzen für Rechenzeit und Streckenlänge.
- **Dagegen:** Betriebsaufwand (Rechner, Segmentdaten aktualisieren, Sicherheitsupdates), laufende Kosten,
  Zugriffsschutz nötig ([A-003](../anforderungen/A-003-zugriffsschutz.md)), Lizenzfrage ungeklärt ([E-002](E-002-lizenz-brouter.md)).

## Konsequenzen

Bei „ja“: A-002 und A-003 werden umgesetzt, die App bekommt eine Serverauswahl. Bei „nein“: A-001 bis A-003
werden verworfen oder zurückgestellt, die App bleibt beim öffentlichen Dienst.

## Betroffene Anforderungen

- [A-001 Eigenes Profil](../anforderungen/A-001-eigenes-profil.md)
- [A-002 Eigener Server](../anforderungen/A-002-eigener-server.md)
- [A-003 Zugriffsschutz](../anforderungen/A-003-zugriffsschutz.md)
