# E-002: Lizenz des BRouter-Codes

| Feld | Wert |
|---|---|
| ID | E-002 |
| Datum | 2026-12-13 |
| Status | entschieden |

## Kontext

Tacho selbst steht unter der MIT-Lizenz. Für den BRouter-Code widersprechen sich die Quellen: Teils wird
MIT genannt, teils GPLv3. Solange die App BRouter nur über das Netz abfragt, ist das unkritisch; anders
kann es sein, wenn BRouter-Code oder -Profile mit der App ausgeliefert oder ein veränderter Server
weitergegeben wird.

## Entscheidung

BRouter steht seit Version 1.5.0 (30.06.2019) unter der MIT-Lizenz; ältere Versionen stehen unter GPLv3.
Tacho verwendet nur BRouter ab Version 1.5.0.

## Begründung

Belegt durch die Datei `LICENSE` im Repository
[abrensch/brouter](https://github.com/abrensch/brouter) und den Eintrag zu Version 1.5.0 in dessen
`docs/revisions.md`. Der Widerspruch in den Quellen erklärt sich durch den Lizenzwechsel: Angaben zu GPLv3
beziehen sich auf Versionen vor 1.5.0.

## Konsequenzen

- Ein eigener Server und eigene Profile sind lizenzrechtlich unkritisch; MIT ist mit der MIT-Lizenz von Tacho vereinbar.
- Bei Weitergabe von BRouter-Code, auch verändert, bleibt der MIT-Hinweis von BRouter (Urheberrechtsvermerk
  und Lizenztext) erhalten.
- Nur BRouter ab Version 1.5.0 verwenden; ältere Versionen (GPLv3) nicht einsetzen und nicht weitergeben.

## Betroffene Anforderungen

- [A-001 Eigenes Profil](../anforderungen/A-001-eigenes-profil.md)
- [A-002 Eigener Server](../anforderungen/A-002-eigener-server.md)
