# E-002: Lizenz des BRouter-Codes

| Feld | Wert |
|---|---|
| ID | E-002 |
| Datum | 2026-12-13 (angelegt) |
| Status | offen, zu prüfen |

## Kontext

Tacho selbst steht unter der MIT-Lizenz. Für den BRouter-Code widersprechen sich die Quellen: Teils wird
MIT genannt, teils GPLv3. Solange die App BRouter nur über das Netz abfragt, ist das unkritisch; anders
kann es sein, wenn BRouter-Code oder -Profile mit der App ausgeliefert oder ein veränderter Server
weitergegeben wird.

## Entscheidung

Noch keine. Die Lizenz wird geprüft, bevor die App oder ein veränderter Server weitergegeben wird.

## Begründung

Gilt GPLv3, müssten bei Weitergabe veränderter Teile auch deren Quellen unter GPLv3 offengelegt werden;
das kann mit der MIT-Lizenz von Tacho kollidieren, falls Code gemischt wird.

Zu prüfen:

- Lizenzdatei und Kopfzeilen im offiziellen BRouter-Repository, auch für ältere Versionen.
- Lizenz der mitgelieferten Profile (`*.brf`) getrennt vom Code.
- Ob reine Netzabfragen und eigene Profile überhaupt als Weitergabe zählen.

## Konsequenzen

Bis zur Klärung: kein BRouter-Code im Tacho-Repository, eigene Profile nur als getrennte Dateien mit eigener
Lizenzangabe, kein veränderter Server wird weitergegeben.

## Betroffene Anforderungen

- [A-001 Eigenes Profil](../anforderungen/A-001-eigenes-profil.md)
- [A-002 Eigener Server](../anforderungen/A-002-eigener-server.md)
