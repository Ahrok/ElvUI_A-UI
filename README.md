# ElvUI A-UI

**A-UI** ist ein Plugin für [ElvUI](https://tukui.org/elvui) mit eigenem Look (abgeschrägte Formen, Smoke-Rahmen, Klassenfarben-Verläufe) und vielen Komfortfunktionen.
Es läuft in **WoW Forever**, **TBC Anniversary** und **Retail** und ist komplett auf **Deutsch** und **Englisch** verfügbar.

> *English: A-UI is a plugin for ElvUI with its own visual style and many quality-of-life modules for WoW Forever, TBC Anniversary and Retail. Fully localized in German and English.*

Aktuelle Version: **1.8.0**

---

## Installation

1. **ElvUI** installieren (Voraussetzung).
2. Den Ordner `ElvUI_A-UI` nach `World of Warcraft\_<Version>_\Interface\AddOns\` kopieren.
3. WoW starten. Beim ersten Start führt der **A-UI-Installer** durch die Einrichtung.
4. Alle Einstellungen findest du unter **`/ec` → A-UI**.

WoW lädt automatisch die passende TOC-Datei:

| Spielversion | TOC |
|---|---|
| WoW Forever | `ElvUI_A-UI_forever.toc` |
| TBC Anniversary | `ElvUI_A-UI_BCC.toc` |
| Retail | `ElvUI_A-UI.toc` |

Kennzeichnung unten: **(F)** Forever, **(T)** TBC, **(R)** Retail – ohne Kennzeichnung in allen Versionen.

---

## Neu in 1.8.0

- **Quest-Tracker** (F, T): eigener Tracker im A-UI-Stil – unterteilt wie das Questlog, Sortier-Knopf, scrollbar, Automatik (verfolgen, annehmen, abgeben), im Kampf aufklappbar.
- **Klassenressourcen-Leiste**: Leben, Ressource und Kombopunkte im A-UI-Stil, frei konfigurierbar, mit Energie-Tick und 5-Sekunden-Regel.
- **CC-Timer**: Restzeit von Verwandlung, Kopfnuss, Eisfalle & Co. – auch ohne Ziel.
- **Händler**: Mehrfachkauf beliebiger Mengen in Stapeln, Kaufbestätigung ab Goldbetrag.
- **Alts**: Berufs-Cooldowns aller Charaktere; Goldstatistik mit Gold in der Post und Umbuchungen zwischen eigenen Charakteren.
- **Castbar**: Objektname beim Sammeln/Öffnen statt „Opening - No Text“.
- **Kampfsymbol**: Größe einstellbar.
- **Charakter-Werte** (F): Treffer- und Kritchance korrekt aus Ausrüstung und Talenten.
- **Karte**: keine Fehlermeldungen mehr beim Öffnen im Kampf.

Den vollständigen Verlauf zeigt der **Changelog im Spiel** (A-UI → Info & Hilfe).

---

## Funktionen

### Charakterfenster
- **Armory-Ansicht** mit großem Modell, Gegenstandsnamen in Qualitätsfarbe, Verzauberung bzw. „Fehlt“, Gegenstandsstufe und Haltbarkeit, Reparaturkosten.
- Leichter **Rauch in Qualitätsfarbe**, **Fraktionslogo**, **Ø-Gegenstandsstufe** in der Kopfzeile.
- **A-UI-Wertepanel** mit allen Werten; Treffer- und Kritchance mit Aufschlüsselung (F).
- **Weicher Übergang** zwischen Werten, Ausrüstungsmanager, Titeln und Begleiter; eigene **Begleiter-Kopfzeile** (Jäger).

### Talentplaner (F, T)
- Eigenes Talentfenster mit Spezialisierungs-Hintergründen, Primär-/Sekundärskillung, Lernen per Klick.
- **Planungsmodus** mit Vorlagen, Export/Import und **Reihenfolge-Leiste** (Drag & Drop).
- **Rollen** automatisch oder manuell, Infotext mit Spezialisierung; optional automatisches Lernen beim Stufenaufstieg.

### Alts-Dashboard
- Übersicht aller Charaktere: Stufe, Klasse, Talente/Rolle, Gegenstandsstufe, Gold, Berufe, Spielzeit, Notizen.
- Detailfenster: Armory, Charakter (inkl. Ruf und Berufe), Talente, Inventar, Bank, Vermächtnis (F).
- **Berufs-Cooldowns** aller Charaktere direkt in der Berufszeile.
- **Goldstatistik** mit Graphen, Einnahmen/Ausgaben nach Kategorie, Gold in der Post und Umbuchungen.

### Einheitenfenster & Tags
- **A-UI-Formen** mit Smoke-Rahmen, Castbar mit eigener Farbe/Textur, Latenz- und Verzögerungsanzeige.
- Klassenleiste als Kappe, Elite-/Rar-/Boss-Rahmen, Rollen-/Leiter-Symbole, **Kampfsymbol** (Größe einstellbar), animiertes „zZZ“.
- **Eigene Tags** (Reichweite, erhaltene/eingehende Heilung, Schilde) und **Tag-Inspektor** (`/auitags`).

### Klassenressourcen-Leiste
- Leben, Primärressource und Kombopunkte bzw. Klassenressource – im A-UI- oder ElvUI-Stil.
- Reihenfolge, Größe, Farben, Textur, Textformat und Schriftfarbe frei einstellbar; Energie-Tick und 5-Sekunden-Regel.
- Sichtbarkeit: immer, nur im Kampf, gedimmt oder nach dem Kampf bis die Ressource voll ist; eigener Mover oder am Cooldown Manager.

### CC-Timer
- Eigene Kontrolleffekte als Leisten mit Restzeit, auch ohne Ziel; startet nur, wenn der Effekt wirkt.
- Zielmarkierung, Warnfarbe und Warnton kurz vor Ablauf; Rechtsklick entfernt eine Leiste.

### Quest-Tracker (F, T)
- Gruppiert nach Gebiet, Dungeon und Raid, mit Trennlinien und einklappbaren Gruppen.
- Sortier-Knopf, Scrollen per Mausrad, Stufe in Schwierigkeitsfarbe, Fortschrittsbalken, Questgegenstände als Knopf.
- Automatik für Verfolgen, Annehmen und Abgeben; Hintergrund, Rahmen und Rahmenfarbe einstellbar.

### Buffs & Verbrauchsgüter
- **Buff-Tracker** (F, T) mit Zuteilungsfenster (PallyPower-kompatibel), **Buff-Fach**.
- **AutoBar** für Essen, Trinken, Tränke, Verbände, Fläschchen, Waffenverbesserungen u. v. m. – einzeln oder als Kombi-Leiste.
- **EP-Buff-Erinnerung** (F), **Zauberränge** automatisch ersetzen (F, T).

### Taschen, Händler & Minimap
- **Taschen & Bank** mit Kategorien und freiem Raster.
- **Händler**: Suchleiste, Plunder verkaufen, Auto-Reparatur, **Mehrfachkauf** und **Kaufbestätigung**.
- **Minimap Button Bag** für Addon-Knöpfe.

### Karte, Reisen & Komfort
- **Freier Kartenzoom**, Kartengröße und Fensterskalierung getrennt einstellbar.
- **Nahtlose Kontinentkarte** (F) mit abgedunkelten unerkundeten Gebieten, die per Mouseover aufgedeckt werden.
- **Kartenpins** für Lehrer, Berufe, Waffenmeister u. a.; **Teleporter**, **Flug abbrechen**, **Kalender**, **Tiefen-Tracker** (R).

### Oberfläche
- **Microbar** mit eigenen Symbolen und erweiterten Tooltips, **Erfahrungsleisten**, **Cooldown Manager** im A-UI-, ElvUI- oder Blizzard-Stil.
- **Färbung**: Rahmen mit Klassenfarbe oder Farbverläufen für viele Fenster.

---

## Befehle

| Befehl | Funktion |
|---|---|
| `/ec` → A-UI | alle Einstellungen |
| `/auitags` | Tag-Inspektor |
| `/auimem` | Speicherverbrauch und Größe der gespeicherten Daten |
| `/auihit` (F) | Treffer- und Krit-Quellen aus Ausrüstung und Talenten |
| `/auires` | Diagnose der Klassenressourcen-Leiste |
| `/auimapdetail` | Diagnose der Kartendetails |

---

## Hinweise

- Nach einem Update mit **neuen Dateien** (neue Module oder Texturen) WoW bitte **komplett neu starten** – ein `/reload` lädt neue Dateien nicht.
- Fehler bitte mit Spielversion und Fehlermeldung (z. B. aus BugSack) als **Issue** melden.

## Danksagung & Lizenzen

- Die Daten und Masken für unerkundete Kartengebiete stammen aus **OpenMap** (MIT-Lizenz) – siehe [`LICENSES/OpenMap-MIT.txt`](LICENSES/OpenMap-MIT.txt).
- **ElvUI** © Tukui-Team.

Autor: **Ahrok**
