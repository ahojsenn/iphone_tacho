# Offene Fragen und Risiken

Erledigte Fragen werden nicht gelöscht, sondern mit Datum und Verweis auf die Entscheidung als geklärt markiert.

## Lizenz von BRouter

- **Frage:** Steht der BRouter-Code unter MIT oder GPLv3? Die Quellen widersprechen sich.
- **Risiko:** Lizenzverstoß bei Weitergabe der App oder eines veränderten Servers.
- **Ergebnis:** Seit Version 1.5.0 (30.06.2019) MIT, ältere Versionen GPLv3. Tacho verwendet nur BRouter ab 1.5.0.
- **Status:** geklärt am 2026-12-13, siehe [E-002](entscheidungen/E-002-lizenz-brouter.md)

## Regeln für OSM-Kacheln

- **Frage:** Bleibt die Nutzung der Kachelserver von OpenStreetMap und der anderen Kartenstile im Rahmen
  ihrer Nutzungsregeln, wenn Kacheln dauerhaft gespeichert und beim Fahren vorausgeladen werden?
- **Risiko:** Sperrung durch den Anbieter, sobald mehr Menschen die App nutzen; massenhaftes Vorladen
  ist nach der [Tile Usage Policy](https://operations.osmfoundation.org/policies/tiles/) verboten.
- **Nächster Schritt:** Regeln je Kartenstil nachlesen, Kennung der App (User-Agent/Referer) und Grenzen
  fürs Vorladen prüfen; bei wachsender Nutzerzahl eigenen oder kommerziellen Kachelanbieter erwägen.
- **Status:** offen

## Last des öffentlichen BRouter-Servers

- **Frage:** Wie viele Anfragen verträgt der öffentliche Dienst brouter.de, ohne dass Tacho ihn
  unangemessen belastet? Profilvergleich und Teilstücke langer Strecken erzeugen mehrere Anfragen pro Planung.
- **Risiko:** Bremsung oder Sperrung; schlechtes Verhalten gegenüber einem freiwillig betriebenen Dienst.
- **Nächster Schritt:** Anfragen pro Planung zählen, unnötige vermeiden; Entscheidung
  [E-001](entscheidungen/E-001-eigener-brouter-server.md).
- **Status:** offen

## Zugriffsschutz für einen eigenen Server

- **Frage:** Wie wird ein eigener Server so geschützt, dass nur berechtigte Nutzer ihn erreichen, obwohl
  die Web-App öffentlich und ihr Code einsehbar ist?
- **Risiko:** Im Code hinterlegte Zugangsdaten wären für alle lesbar; ein offener Server zieht fremde Last an.
- **Nächster Schritt:** Verfahren auswählen (etwa persönliche Schlüssel, die auf dem Gerät eingegeben
  werden, oder ein vorgeschalteter Anmeldedienst); siehe [A-003](anforderungen/A-003-zugriffsschutz.md).
- **Status:** offen
