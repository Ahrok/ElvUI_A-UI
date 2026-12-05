local E, L, V, P, G = unpack(ElvUI)
local AUI = E:GetModule('A-UI')

-- =====================================================================
-- CHANGELOG (DEUTSCH)
-- =====================================================================
AUI.Changelog_deDE = [[
|cff00ffd2Version 1.8.0|r
• |cffffd100Klassenressourcen-Leiste – A-UI-Stil:|r Power-Form mit Formrahmen, eigener weicher Schein entlang der Form, Kombopunkte als schräge Segmente (erstes/letztes mit Spitze) in den Farben der Einheitenfenster; Text Aktuell / Aktuell | % / Aktuell | Max / Aktuell | Max | % / Prozent mit Schriftfarbe; Sichtbarkeit: immer, nur im Kampf, gedimmt oder nach dem Kampf bis die Ressource voll ist.

• |cffffd100Einheitenfenster:|r Größe des A-UI-Kampfsymbols einstellbar.

• |cffffd100Charakter-Werte (Forever):|r Treffer- und Kritchance zählen Ausrüstung (Anlegen- und Set-Boni, auch mit Nachkommastellen) und Talente selbst, Tooltip mit Aufschlüsselung, Diagnose mit /auihit.

• |cffffd100Karte:|r Keine Fehlermeldungen mehr beim Öffnen der Karte im Kampf (Kartenmarkierungen).

• |cffffd100Quest-Tracker:|r Sortier-Knopf in der Kopfzeile, Bildlaufanzeige bei Mouseover, Blizzards Tracker bleibt zuverlässig ausgeblendet, „Teilen“ öffnet die Questdetails (Blizzard sperrt direktes Teilen).

• |cffffd100Neues Modul: Klassenressourcen-Leiste:|r Leben, Primärressource und Kombopunkte/Klassenressource frei konfigurierbar (Reihenfolge, Größe, Farben, Textur, Text, Sichtbarkeit), Energie-Tick und 5-Sekunden-Regel, eigener Mover oder am Cooldown Manager, Rahmenfarbe über die Färbung.

• |cffffd100Neues Modul: CC-Timer:|r Eigene Kontrolleffekte (Verwandlung, Kopfnuss, Eisfalle, Fesseln, Winterschlaf, Verbannen, Furcht …) als Leisten mit Restzeit – auch ohne Ziel; Zielmarkierung, Warnfarbe und -ton kurz vor Ablauf, Hinweis bei vorzeitigem Brechen.

• |cffffd100Castbar:|r Beim Sammeln und Öffnen steht der Name des Objekts (z. B. Verdammniskraut) statt „Opening - No Text“.

• |cffffd100Gold-Statistik:|r Gold, das per Post an eigene Charaktere unterwegs ist, zählt weiter zum Account-Gold; Post zwischen eigenen Charakteren wird als Umbuchung statt als Einnahme/Ausgabe geführt (auch rückwirkend erkannt). Falsche 0-Stände beim Einloggen behoben, Kategorien-Liste passt ins Fenster.

• |cffffd100Alts – Berufs-Cooldowns:|r In der Charakter-Ansicht stehen unter den Berufen Transmutation, Mondstoff, Salzstreuer & Co. mit Restzeit bzw. „Bereit“ – für alle Charaktere. Rezepte mit Abklingzeit werden beim Öffnen des Berufsfensters erfasst.

• |cffffd100Händler – Mehrfachkauf:|r Shift-Klick öffnet ein Fenster für beliebige Mengen (z. B. 127), gekauft wird automatisch in Stapeln; Schnellknöpfe für ganze Stapel (einstellbar), „Max“ nach Gold/Vorrat/Taschenplatz, Gesamtpreis und Taschenplatz-Anzeige; Kaufbestätigung ab einstellbarem Goldbetrag.

• |cffffd100Neues Modul: Quest-Tracker (Forever & TBC):|r
  - Eigener Tracker im A-UI-Stil mit Klassenfarben-Linie und färbbarem Rahmen, verschiebbar.
  - Unterteilt wie im Questlog: Gebiete, Dungeons und Raids, darunter je Gebiet bzw. Instanz (aktueller Ort oben), mit Trennlinien.
  - Sortierung nach Entfernung, Stufe, Name oder Questlog; fertige Quests oben oder unten.
  - Stufe in Schwierigkeitsfarbe, Kennzeichen (Elite, Gruppe, Dungeon), Entfernung, Fortschrittsbalken, Questgegenstände als Knopf.
  - Klick: Questlog, Alt: Karte, Shift: verlinken, Strg: nicht verfolgen, Rechtsklick: Menü (teilen, abbrechen …).
  - Klappt optional im Kampf oder in Instanzen ein, per Knopf auch im Kampf wieder aufklappbar; Gruppen per Klick auf- und zuklappbar.
  - Mit dem Mausrad scrollbar, wenn die Liste länger als die maximale Höhe ist.
  - Automatik: neue Quests verfolgen, Quests annehmen und abgeben (nur ohne Belohnungsauswahl), Shift setzt aus.

|cff00ffd2Version 1.7.0|r
• |cffffd100Neues Modul: Talentplaner (Forever & TBC):|r
  - Eigenes Talentfenster mit Spezialisierungs-Hintergründen; öffnet auf Wunsch statt Blizzards Fenster (Taste N).
  - Primär/Sekundär wie im Blizzard-Fenster, Standardansicht lernt per Klick, Planungsmodus zum Umschalten.
  - Vorlagen mit Bearbeiten (Stift), Löschen (X) und Punkteverteilung im Auswahlmenü; Export/Import.
  - Reihenfolge-Leiste unten (Stufe » Talent) per Drag & Drop umsortierbar, nur gültige Reihenfolgen.
  - Tooltips mit dem gelernten bzw. geplanten Rang, Shift-Klick verlinkt das Talent im Chat.
  - Rolle (Tank/Heiler/Schaden) automatisch erkannt oder gewählt, in Gruppen und im LFG gesetzt.
  - Infotext „Spezialisierung: Primär - Vorlage + Rollensymbol“ mit Menü zum Wechseln.
  - Optional automatisch lernen beim Stufenaufstieg oder Hinweis auf das nächste geplante Talent.

• |cffffd100Alts:|r
  - Neue Reiter Inventar und Bank, sortiert nach den Kategorien des Taschen-Moduls.
  - Talentbäume mit Hintergründen; Verteilung und Rolle stimmen jetzt immer (auch Druide/Jäger).
  - Goldstatistik per Klick auf „Gesamtgold“: Kontogold und Gold je Charakter als Graph,
    Einnahmen/Ausgaben nach Kategorie, Charakterauswahl per Haken, granular oder akkumuliert.
  - Jetzt auch für Retail und TBC.

• |cffffd100Charakterfenster:|r
  - Weicher Übergang (Vorhang) beim Wechsel zwischen Werten, Ausrüstungsmanager, Titeln und Begleiter.
  - Ausrüstungsmanager und Titel in der schmalen Ansicht; Reiter, Name und Stufe stehen überall an derselben Stelle.
  - Fraktionslogo vor Name/Stufe, Ø-Gegenstandsstufe in der Kopfzeile, leichter Rauch in Qualitätsfarbe hinter den Gegenstandsnamen.
  - Begleiter-Ansicht mit eigener Kopfzeile („Stufe 14, Fuchs - Treuestufe 6 - Bester Freund“).
  - Im Kampf bleibt das Fenster heil und zeigt die zuletzt bekannten Werte.
  - Jetzt auch für Retail (mit Retail-Werten) und TBC.

• |cffffd100Neues Modul: Eigene Tags & Tag-Inspektor:|r
  - Tags für Reichweite ([aui:range], [aui:range:yards]), erhaltene Heilung ([aui:heal]), eingehende Heilung und Schilde.
  - /auitags zeigt, welche Tags wo an den Einheitenfenstern sitzen: Testmodus, Ankeransicht und Ankerkarte mit Tooltips.

• |cffffd100Neues Modul: Zauberränge (Forever & TBC):|r
  - Ersetzt beim Lernen eines neuen Rangs die alten Ränge in den Aktionsleisten, mit Chat-Hinweis „Rang X » Rang Y“.

• |cffffd100Neues Modul: EP-Buff-Erinnerung (Forever):|r
  - Erinnert in der Levelphase (1–59) an Bufffood (+5 % EP) und den Schlafsack-Buff, mit Leuchten, das mit der Knopfgröße mitwächst.

• |cffffd100Kartenpins:|r
  - Alle Hauptstädte, Horde-Paladinlehrer, Barbiere, Transmogrifizierer und Bibliothekare (Forever).
  - Pins im Spiel verwalten: Rechtsklick zum Verschieben, Ausblenden, Umbenennen, Löschen; Alt+Klick setzt neue Pins.
  - Filter: nur eigene Klasse, nur gelernte Berufe. Jetzt auch für Retail und TBC.
  - Neu: freier Kartenzoom – in feinen Stufen zum Mauszeiger zoomen, mit dem Mausrad zwischen Zone, Kontinent und Welt wechseln (ohne weitere Addons); Kartengröße (per Regler oder Ziehgriff) und Fenster-Skalierung getrennt einstellbar. Unerkundete Gebiete werden abgedunkelt gezeigt – in Forever vollständig (Gebietsdaten und Zonenmasken aus OpenMap), sonst kontoweit von allen Charakteren gesammelt. Bei Mausberührung hellt das Gebiet weich auf.

• |cffffd100Weitere Neuerungen:|r
  - AutoBar: neue Leiste „Waffenverbesserungen“ (Wetz- und Gewichtssteine, Zauber- und Manaöle, Gifte) – Linksklick auf die Waffenhand, Rechtsklick auf die Schildhand.
  - AutoBar: wahlweise eine Kombi-Leiste – je Kategorie ein Knopf, der beim Überfahren ausklappt.
  - Händler: automatische Reparatur (optional über die Gildenbank); „Plunder verkaufen“ auch bei Händlern ohne Reparatur.
  - Flug abbrechen: Knopf bleibt nach dem Klick hervorgehoben, mit „Landet …“-Hinweis.
  - Buff-Tracker: aktualisiert sich auch im Kampf; Leiste wahlweise ausblenden, wenn niemand in Reichweite ist.
  - Färbung: Rahmen des Talentplaners.

• |cffffd100Fehlerbehebungen:|r
  - Castbar: Fehler durch geheime Werte (nicht unterbrechbar) behoben.
  - Buff-Tracker: keine halb sichtbaren Symbole mehr nach dem Ausblenden; Reichweitenfehler behoben.
  - Keine verbotenen Kampflog-Aufrufe mehr in Forever.

|cff00ffd2Version 1.6.0|r
• |cffffd100Taschen & Bank:|r
  - Freies Raster: Abschnitte in mehreren Spalten nebeneinander anordnen und über mehrere Spalten verbreitern.
  - Bearbeitungsmodus (Zahnrad im Fenster): Überschriften per Drag & Drop verschieben, Vorschau direkt im Fenster.
  - Bank mit eigenem Layout; Layout zwischen Rucksack und Bank übernehmen.
  - Eigener Abschnitt „Schlüssel"; freie Plätze mit Taschensymbol (Rucksack, Schlüsselbund, Spezialtaschen).
  - Handwerkswaren wahlweise zusammengefasst oder nach Beruf/Typ (Stoff, Leder, Kräuter …).
  - Nur noch ein Rahmen pro Gegenstand (Symbol-Zoom einstellbar); Bank zeigt die echte Zahl freier Plätze.

• |cffffd100Neues Modul: Erfahrungsleiste:|r
  - Ausblenden auf einstellbare Deckkraft statt nur Mouseover, kurz voll sichtbar bei Zuwachs.
  - Füllung mit 2/3-Farben-Verlauf, Klassenfarbe oder Klassen-Verlauf; Glanz, leuchtende Spitze, Segmente, Erholt-Markierung.
  - Rahmen mit Farbverlauf und Textfarbe (Weiß, Klassenfarbe, eigene Farbe); alles global oder je Leiste.
  - Begleiter-Stufe auf der Begleiter-Erfahrungsleiste.

• |cffffd100Neues Modul: Buff-Fach:|r
  - Spieler-Buffs zum Ausklappen hinter einem dezenten Knopf neben den Buffs, mit Pfeil und Anzahl.
  - Farben für Pfeil und Zahl (A-UI, Klasse, ElvUI, Weiß), Rahmen mit Farbverlauf, automatisches Zuklappen.

• |cffffd100Buff-Tracker:|r
  - Ablauf-Warnung (30-120 Sek.) per Chat, Raidwarnung und Leuchten auf der Leiste.
  - Magier: Magische Rüstung, Frost- und Eisrüstung als eigener Knopf.

• |cffffd100Einheitenfenster:|r
  - Zusätzliche Kraft (z. B. Mana in Gestalten) als „>"-Kappe rechts am Spielerfenster, mit Rauch und Rahmen.
  - Castbar: Füllfarbe einstellbar (Klassenfarbe, Klassen-Verlauf, eigene Farbe, Verlauf); Name auch beim Öffnen/Aufheben.
  - Castbar-Textur wählbar, automatischer Rückfall, wenn die ElvUI-Textur fehlt.

• |cffffd100Weitere Neuerungen:|r
  - AutoBar: Buff-Food wird zuverlässig erkannt (auch ohne „Satt"-Text).
  - „Flug abbrechen"-Knopf im ElvUI-Stil mit eigenem Symbol.
  - Post-Symbol an der Minimap ausblendbar.
  - Neues A-UI-Logo: in der Addon-Liste, im Addon-Fach und im Optionstitel samt A-UI-Version.

• |cffffd100Fehlerbehebungen:|r
  - Absturz beim Jäger mit Begleiter behoben (Begleiter-Erfahrungsleiste).
  - Charakterfenster: Werte-Panel überlagert die anderen Reiter nicht mehr.
  - Minimap Button Bag liegt nicht mehr über den Taschen.

|cff00ffd2Version 1.5.0|r
• |cffffd100Buff-Tracker:|r
  - Zuteilungsfenster waagerecht: Klassen als Spalten mit Symbol und Anzahl, eine Zeile pro Paladin bzw. Buff.
  - Aura, Zorn der Gerechtigkeit und „Alle Klassen" (klappt nach unten aus) direkt im Fenster.
  - Druide, Priester, Magier: eigener Knopf pro Klasse und zugeteiltem Buff (z. B. Mal der Wildnis und Dornen getrennt).
  - Priester: Furchtzauberschutz (in Forever für alle Priester).
  - Leiste: Rahmen in Klassenfarbe, Symbol grau bei fehlendem Buff, Restzeit auf dem Symbol, vorzeitiges Nachbuffen, Mouseover-Ausblendung.
  - Zuteilungen pro Klasse getrennt gespeichert (mehrere Charaktere im selben ElvUI-Profil).
  - Im Kampf keine Buff-Abfragen mehr (behebt Fehler durch geheime Werte); Restzeiten laufen weiter.

• |cffffd100AutoBar:|r
  - Neue Leisten: Camping, Lernbare Rezepte, Behälter & Muscheln.
  - Leisten verketten: eine Leiste an eine andere AutoBar-Leiste heften, die Kette verschiebt sich gemeinsam.

• |cffffd100Taschen:|r
  - Platzgröße und Abstand einstellbar, Fensterbreite passt sich automatisch an.

• |cffffd100Minimap Button Bag:|r
  - Wegpunkte und Kartenmarkierungen (TomTom, HandyNotes, GatherMate, Questie …) bleiben an der Minimap.
  - Symbolgröße, Abstand, Symbole pro Reihe/Spalte, Füllrichtung, Knopfgröße und Leistenhöhe einstellbar.
  - Eigene Ausnahmen in den Einstellungen; /auibag listet die eingesammelten Knöpfe.

• |cffffd100Einheitenfenster:|r
  - Smoke-Farbverlauf (innen und außen) mit zweiter Farbe: dunklere Variante, eigene Farbe, Klassenfarbe oder Klasse/Reaktion der Einheit.
  - Castbar: Latenz wieder sichtbar, rotes Aufblitzen und „+0.5" bei Verzögerung durch Treffer.
  - Neues A-UI Kampf-Symbol (gekreuzte Schwerter) mit optionalem Pulsieren.
  - Gruppenfenster: Hintergrund und Füllung behalten zuverlässig die A-UI-Form.
  - Weniger Last: Smoke-Farben und Animation werden nur noch bei Änderungen neu gesetzt.

• |cffffd100Charakterfenster (Forever):|r
  - Begleiter-Reiter: normale Ansicht statt Armory, A-UI-Stats-Panel zeigt die Werte des Begleiters.

• |cffffd100Optionen:|r
  - Willkommensnachricht auf der Startseite; Plugin-Synergien nur noch, wenn die Plugins aktiv sind.

|cff00ffd2Version 1.4.0|r
• |cffffd100Neues Modul: Buff-Tracker (Classic & Forever):|r
  - Verfolgt die Gruppen-Buffs der eigenen Klasse: Paladin-Segen, Priester (Seelenstärke, Göttlicher Willen, Schattenschutz), Magier (Arkane Intelligenz) und Druide (Mal der Wildnis, Dornen).
  - Leiste mit einem Knopf pro Klasse: Rahmen in Klassenfarbe, Symbol grau bei fehlendem Buff, Restzeit und Anzahl direkt auf dem Symbol.
  - Linksklick zaubert die Gruppen-/große Version, Rechtsklick die einfache – auch vorzeitiges Nachbuffen möglich.
  - Zuteilungsfenster (Microbar „Buffs", /auibuffs) mit Aura-Zeile, Klassen und „Alle Klassen"-Auswahl.
  - Paladin: Zuteilungen kompatibel mit PallyPower (Kanal PLPWR); Leiter/Assistenten können andere Paladine einteilen.
  - Aura-Knopf und optionaler Zorn-der-Gerechtigkeit-Knopf mit Restzeit; optionale Mouseover-Ausblendung.

• |cffffd100Alts Dashboard (Forever):|r
  - Neues Detailfenster mit Reitern: Armory (Ausrüstung mit Verzauberungen), Charakter, Talente und Legacy.
  - Charakter: Rasse, Fraktion, Standort, Erfahrung mit Ruhebonus, Post, freie Taschenplätze, letzter Login (Hinweis nach 30 Tagen), Reitfertigkeit.
  - Alle Haupt- und Nebenberufe mit Fortschritt sowie Ruf aller bekannten Fraktionen.
  - Talente: Talentbäume nachgebildet, umschaltbar zwischen Primär- und Sekundärskillung.
  - Legacy: Vermächtnisbäume (Abenteuer, Berufe, Einfallsreichtum) mit verfügbaren und vergebenen Punkten.
  - Spalte „Ruleset" (PvE, PvP, RP, Hardcore) statt Realm; Gold jetzt mit Silber.

• |cffffd100Charakterfenster (Forever):|r
  - Armory-Ansicht: großes Modell, Gegenstandsname, Verzauberung bzw. „Fehlt" und Haltbarkeit neben jedem Platz.
  - Name linksbündig und größer (Platz für Titel); Titel und Ausrüstungsmanager bleiben über die Reiter erreichbar.
  - Stats-Panel: Blizzard-Tooltips eingebunden; im Kampf bleiben die zuletzt gültigen Werte sichtbar.

• |cffffd100Einheitenfenster:|r
  - Rahmen-Erweiterung für Elite (gold), Rar (silber), Rar-Elite und Boss (rot), Größe einstellbar.
  - PvP-Markierung für feindliche und freundliche Spieler sowie NPCs in Fraktionsfarbe – auch am eigenen Spielerfenster.
  - Rollen-, Leiter- und Assistenten-Symbole im A-UI-Stil für Gruppe und Schlachtzug.
  - Smoke-Animation in drei Stufen: Fixiert, Ressourcensparend und Smokey (16 Bilder).
  - Animiertes „zZZ" beim Ausruhen; Debuff-Hervorhebung, Zauberleiste und zusätzliche Kraftleiste in A-UI-Form.

• |cffffd100Neue und erweiterte Module:|r
  - Cooldown Manager: Blizzards Abklingzeit-Anzeige im A-UI-, ElvUI- oder Blizzard-Stil, mit Smoke, Mouseover und Ausklappen.
  - AutoBar: Essen, Trinken, Buff-Essen, Tränke, Verbände und Fläschchen als Leiste mit Ausklapp-Menü.
  - Taschen: Kategorien (u. a. Camping, Angeln, Elixiere, Tränke, Munition, Rezepte), freie Plätze getrennt nach Taschenart, Köcher-Hinweis für Munition.
  - Kartenpins (Forever): Hauptstadt-Pins nach Kategorien abwählbar, eigene Pins per /auipin.
  - Kalender: Blizzard-Kalender mit eigenen Terminen verbunden.

• |cffffd100Stabilität & Kompatibilität:|r
  - Anpassungen an neuere Client-Schnittstellen (C_Item, C_UnitAuras) und geheime Werte im Kampf.
  - Microbar: Shop- und Hilfe-Knopf funktionieren wieder; neue Knöpfe für Shop und Buffs.
  - Zahlreiche Diagnose-Befehle (/auitalents, /auilegacy, /auibuffs debug u. a.) für schnelle Fehlersuche.

|cff00ffd2Version 1.3.0|r
• |cffffd100Neues Modul: Kalender (TBC Classic & Retail):|r
  - TBC Classic Kalender: Vollwertiger Kalender für Classic-Clients mit Monats-Rasteransicht und Microbar-Anbindung.
  - Dunkelmond-Jahrmarkt (DMF): Automatische Berechnung von Aufbau, aktiver Laufzeit und Standortwechsel (Mulgore, Goldhain, Shattrath).
  - Weltereignisse & Resets: Statische TBC-Feiertage (Braufest, Schlotternächte etc.) und automatische Mittwochs-Raidresets.
  - Termine & Notizen: Erstellen, Bearbeiten und Löschen von ganztägigen oder zeitbasierten Events mit Start-/Enddatum.
  - Farbcodierte Event-Balken: Bis zu 3 Event-Balken pro Tag mit benutzerdefinierter Rahmenfarbe via integriertem Farbwähler.
  - Vollständiges Löschen: Mehrtägige Terminserien können mit einem Klick über den gesamten Zeitraum entfernt werden.
  - Microbar-Tooltip: Kalender-Button zeigt aktive Weltereignisse und heutige Termine live im Tooltip an.

• |cffffd100Händlerfenster (Merchant):|r
  - Dynamisches Raster: Konfigurierbare Spalten- und Zeilenanzahl für das Händler- und Rückkauf-Fenster.
  - Suchfunktion: Integrierte Echtzeit-Suchleiste oben rechts zum Filtern von Items via Hervorhebung und Ausgrauen.
  - Layout-Optimierung: Relative Ankerpunkte verhindern verschobene Buttons und Abstandsfehler bei unterschiedlichen Fenstergrößen.

• |cffffd100Minimap Bag & Buttons:|r
  - Neues Minimap-Button-Sammelmodul (Minimap Bag) zur sauberen Kapselung von Addon-Minimap-Icons.
  - Layer- & Strata-Fix: Addon-Buttons rendern nun ohne Transparenzverlust oder Backdrop-Überlappung zuverlässig im Vordergrund.

• |cffffd100Erweitertes Coloring & Rahmen:|r
  - Neue Gradient-Optionen für Kalender, Charakterfenster, Stats-Panel, Inspect-Fenster und Minimap-Bag.
  - Ziel-Klassenfarben: Inspect-Rahmen unterstützt nun dynamische Zielfarben (Target Class & Target Class Gradient).
  - Volle Farbmodus-Unterstützung (Klassenfarbe, Verlauf, Eigene Farben) inkl. Richtung und Umkehrung.

• |cffffd100Alts Dashboard (Midnight & Spielzeit):|r
  - Tracking für gespielte Gesamtzeit (/played) via diskreter Serverabfrage ohne störende Chatmeldungen.
  - Neues Tracking für Katalysator-Aufladungen und Vorbereitung für Midnight-Währungen (Schlüssel & Wappen).
  - Absolute Pixel-Koordinaten für eine exakte Spaltenausrichtung im Tabellenkopf.

|cff00ffd2Version 1.2.0|r
• |cffffd100Alts Dashboard:|r
  - TBC Classic: Automatische Rollen-Erkennung (Tank, Heal, DPS) anhand der Talentbäume.
  - Notizen-Funktion: Rechtsklick auf einen Charakter öffnet ein Fenster zum Hinzufügen, Bearbeiten oder Löschen von Notizen.
  - Tabellen-Layout optimiert und ungenutzte Spalten entfernt. 
  - Neuer 3-Farben-Farbverlauf für den Rahmen des Alts-Fensters (Top & Bottom Panel Stil).

• |cffffd100Coloring & Rahmen:|r
  - Chat EditBox: Option hinzugefügt, um den Rahmen des Texteingabefelds im linken Chat mit Klassenfarbe oder Farbverläufen einzufärben.
  - Alts-Dashboard: Vollständige Integration in das Coloring-Menü mit Unterstützung für Klassenverläufe und eigene Farben.

• |cffffd100Lokalisierung & Optionen:|r
  - Vollständige deutsche und englische Synchronisierung aller Menüs (Installer, Microbar-Tooltips, Optik-Einstellungen).
  - Doppelten "Info & Help"-Reiter in den ElvUI-Optionen behoben.
  - Versionsanzeige in der ElvUI-Kopfzeile sauber über LibElvUIPlugin angebunden.

• |cffffd100Stabilität & Kompatibilität:|r
  - Client-Weichen für TBC Classic und Retail (Midnight) weiter verfeinert.
  - Tooltip-Berechnungen und Datatext-Hooks gegen seltene Nil-Fehler abgesichert.
]]

-- =====================================================================
-- CHANGELOG (ENGLISCH)
-- =====================================================================
AUI.Changelog_enUS = [[
|cff00ffd2Version 1.8.0|r
• |cffffd100Class resource bar – A-UI style:|r power shape with shaped border, own soft glow along the shape, combo points as slanted segments (first/last pointed) in the unit frame colors; text current / current | % / current | max / current | max | % / percent with font color; visibility: always, only in combat, dimmed or after combat until the resource is full.

• |cffffd100Unit frames:|r size of the A-UI combat icon adjustable.

• |cffffd100Character stats (Forever):|r hit and crit chance count equipment (equip and set bonuses, decimals included) and talents themselves, tooltip with breakdown, diagnosis with /auihit.

• |cffffd100Map:|r no more errors when opening the map in combat (map pins).

• |cffffd100Quest tracker:|r sort button in the header, scroll indicator on mouseover, Blizzard's tracker stays hidden reliably, "Share" opens the quest details (Blizzard blocks direct sharing).

• |cffffd100New module: Class resource bar:|r Health, primary resource and combo points/class resource, freely configurable (order, size, colors, texture, text, visibility), energy tick and 5-second rule, own mover or attached to the Cooldown Manager, border color via Coloring.

• |cffffd100New module: CC timer:|r Your crowd control effects (polymorph, sap, freezing trap, shackle, hibernate, banish, fear …) as bars with time left – even without a target; raid marker, warning color and sound before expiry, note when broken early.

• |cffffd100Castbar:|r When gathering or opening, the object's name (e.g. Gravemoss) is shown instead of "Opening - No Text".

• |cffffd100Gold statistics:|r Gold in the mail to your own characters still counts towards account gold; mail between your own characters is shown as a transfer instead of income/expense (also detected retroactively). Fixed false zero balances at login, category list fits the window.

• |cffffd100Alts – profession cooldowns:|r The character view lists transmute, mooncloth, salt shaker & co. below the professions with time left or "Ready" – for all characters. Recipes with cooldowns are recorded when the profession window is opened.

• |cffffd100Merchant – bulk buying:|r Shift-click opens a window for any amount (e.g. 127), bought automatically in stacks; quick buttons for whole stacks (configurable), "Max" by gold/stock/bag space, total price and bag space display; purchase confirmation from a configurable gold amount.

• |cffffd100New module: Quest tracker (Forever & TBC):|r
  - Own tracker in A-UI style with class-colored line and colorable border, movable.
  - Divided like the quest log: zones, dungeons and raids, each split by zone or instance (current location first), with separator lines.
  - Sort by distance, level, name or quest log; completed quests at the top or bottom.
  - Level in difficulty color, tags (elite, group, dungeon), distance, progress bars, quest items as buttons.
  - Click: quest log, Alt: map, Shift: link, Ctrl: stop tracking, right-click: menu (share, abandon …).
  - Optionally collapses in combat or in instances, can be expanded again with the button even in combat; groups collapse on click.
  - Scrollable with the mouse wheel when the list is longer than the maximum height.
  - Automation: track new quests, accept and turn in quests (only without reward choice), Shift skips.

|cff00ffd2Version 1.7.0|r
• |cffffd100New module: Talent planner (Forever & TBC):|r
  - Own talent window with spec backgrounds; optionally opens instead of Blizzard's window (N key).
  - Primary/secondary like Blizzard's window, default view learns on click, planning mode toggle.
  - Templates with edit (pen), delete (X) and point distribution in the dropdown; export/import.
  - Order strip at the bottom (level » talent), reorder via drag & drop, only valid orders.
  - Tooltips with the learned or planned rank, shift-click links the talent in chat.
  - Role (tank/healer/damage) detected automatically or chosen, applied in groups and LFG.
  - Datatext "Specialization: Primary - template + role icon" with a menu to switch.
  - Optionally learn automatically on level up or get a hint for the next planned talent.

• |cffffd100Alts:|r
  - New Inventory and Bank tabs, sorted by the bag module's categories.
  - Talent trees with backgrounds; distribution and role are always correct now (incl. druid/hunter).
  - Gold statistics by clicking "Total gold": account gold and gold per character as graphs,
    income/expenses by category, character selection with checkboxes, granular or cumulative.
  - Now also for Retail and TBC.

• |cffffd100Character window:|r
  - Smooth transition (curtain) between stats, equipment manager, titles and pet.
  - Equipment manager and titles in the narrow view; tabs, name and level stay in the same place everywhere.
  - Faction logo before name/level, average item level in the header, light smoke in quality color behind item names.
  - Pet view with its own header ("Level 14, Fox - Loyalty Level 6 - Best Friend").
  - In combat the window stays intact and shows the last known values.
  - Now also for Retail (with Retail stats) and TBC.

• |cffffd100New module: Custom tags & tag inspector:|r
  - Tags for range ([aui:range], [aui:range:yards]), received healing ([aui:heal]), incoming heals and absorbs.
  - /auitags shows which tags sit where on the unit frames: test mode, anchor view and anchor map with tooltips.

• |cffffd100New module: Spell ranks (Forever & TBC):|r
  - Replaces old ranks in the action bars when a new rank is learned, with a chat note "Rank X » Rank Y".

• |cffffd100New module: XP buff reminder (Forever):|r
  - Reminds you of buff food (+5% XP) and the sleeping bag buff while levelling (1–59), with a glow that scales with the button size.

• |cffffd100Map pins:|r
  - All capitals, Horde paladin trainers, barbers, transmogrifiers and librarians (Forever).
  - Manage pins in game: right-click to move, hide, rename, delete; Alt+click sets new pins.
  - Filters: own class only, learned professions only. Now also for Retail and TBC.
  - New: free map zoom - zoom in fine steps towards the cursor, switch between zone, continent and world with the mouse wheel (no other addons needed); map size (slider or resize grip) and window scale set separately. Unexplored areas are shown darkened - complete in Forever (area data and zone masks from OpenMap), otherwise collected account-wide from all characters. Hovering an area brightens it smoothly.

• |cffffd100More:|r
  - AutoBar: new "Weapon enhancements" bar (sharpening and weight stones, wizard and mana oils, poisons) - left-click applies to the main hand, right-click to the off hand.
  - AutoBar: optional one combined bar - one button per category that folds out on mouseover.
  - Merchant: auto repair (optionally from the guild bank); "Sell junk" also at merchants without repair.
  - Leave flight: button stays highlighted after clicking, with a "Landing ..." note.
  - Buff tracker: updates in combat too; bar can hide when nobody is in range.
  - Coloring: talent planner border.

• |cffffd100Bug fixes:|r
  - Castbar: error from secret values (not interruptible) fixed.
  - Buff tracker: no half-visible icons after fading out; range error fixed.
  - No forbidden combat log registration in Forever any more.

|cff00ffd2Version 1.6.0|r
• |cffffd100Bags & Bank:|r
  - Free grid: arrange sections side by side in several columns and stretch them over multiple columns.
  - Edit mode (gear in the window): drag section headers, live preview in the window.
  - Bank with its own layout; copy the layout between bags and bank.
  - Own "Keys" section; free slots with bag icons (backpack, keyring, special bags).
  - Trade goods combined or split by profession/type (cloth, leather, herbs ...).
  - Only one border per item (adjustable icon zoom); bank shows the real number of free slots.

• |cffffd100New module: Experience bar:|r
  - Fade to an adjustable opacity instead of only mouseover, briefly fully visible on gain.
  - Fill with 2/3-color gradient, class color or class gradient; gloss, glowing tip, segments, rested marker.
  - Gradient border and text color (white, class color, custom); everything global or per bar.
  - Pet level on the pet experience bar.

• |cffffd100New module: Buff compartment:|r
  - Fold your buffs behind a subtle button next to them, with arrow and count.
  - Colors for arrow and number (A-UI, class, ElvUI, white), gradient border, auto-close.

• |cffffd100Buff Tracker:|r
  - Expiry warning (30-120 s) via chat, raid warning and button glow.
  - Mage: Mage Armor, Frost Armor and Ice Armor as their own button.

• |cffffd100Unit frames:|r
  - Additional power (e.g. mana in forms) as a ">" cap on the right of the player frame, with smoke and border.
  - Castbar: fill color (class color, class gradient, custom, gradient); spell name also when opening/picking up.
  - Selectable castbar texture, automatic fallback if the ElvUI texture is missing.

• |cffffd100More:|r
  - AutoBar: buff food is detected reliably (also without "Well Fed" text).
  - "Exit flight" button in ElvUI style with its own icon.
  - Minimap mail icon can be hidden.
  - New A-UI logo: in the addon list, the addon compartment and the options title with the A-UI version.

• |cffffd100Fixes:|r
  - Fixed a client crash for hunters with a pet (pet experience bar).
  - Character frame: the stats panel no longer overlaps the other tabs.
  - Minimap Button Bag no longer covers the bags.

|cff00ffd2Version 1.5.0|r
• |cffffd100Buff Tracker:|r
  - Horizontal assignment window: classes as columns with icon and count, one row per paladin or buff.
  - Aura, Righteous Fury and "All classes" (expands downward) right in the window.
  - Druid, priest, mage: one button per class and assigned buff (e.g. Mark of the Wild and Thorns separately).
  - Priest: Fear Ward (available to all priests in Forever).
  - Bar: class-colored border, desaturated icon while a buff is missing, timer on the icon, early rebuffs, mouseover fading.
  - Assignments stored per class (several characters sharing one ElvUI profile).
  - No aura queries in combat anymore (fixes errors caused by secret values); timers keep counting down.

• |cffffd100AutoBar:|r
  - New bars: Camping, Learnable recipes, Containers & clams.
  - Chain bars: attach a bar to another AutoBar bar, the whole chain moves together.

• |cffffd100Bags:|r
  - Slot size and spacing adjustable, window width adapts automatically.

• |cffffd100Minimap Button Bag:|r
  - Waypoints and map markers (TomTom, HandyNotes, GatherMate, Questie …) stay on the minimap.
  - Icon size, spacing, icons per row/column, fill direction, button size and bar height adjustable.
  - Custom exceptions in the options; /auibag lists the collected buttons.

• |cffffd100Unit Frames:|r
  - Smoke gradient (inner and outer) with a second color: darker shade, custom color, class color or unit class/reaction.
  - Castbar: latency visible again, red flash and "+0.5" on spell pushback.
  - New A-UI combat icon (crossed swords) with optional pulse.
  - Group frames: background and fill reliably keep the A-UI shape.
  - Less load: smoke colors and animation are only reapplied when something changes.

• |cffffd100Character Frame (Forever):|r
  - Pet tab: normal view instead of armory, the A-UI stats panel shows the pet's stats.

• |cffffd100Options:|r
  - Welcome message on the start page; plugin synergies only shown when the plugins are active.

|cff00ffd2Version 1.4.0|r
• |cffffd100New Module: Buff Tracker (Classic & Forever):|r
  - Tracks the group buffs of your own class: paladin blessings, priest (Fortitude, Divine Spirit, Shadow Protection), mage (Arcane Intellect) and druid (Mark of the Wild, Thorns).
  - Bar with one button per class: class-colored border, desaturated icon while a buff is missing, remaining time and count right on the icon.
  - Left-click casts the group/greater version, right-click the single version – early rebuffs supported.
  - Assignment window (microbar "Buffs", /auibuffs) with aura row, classes and an "All classes" picker.
  - Paladin: assignments compatible with PallyPower (PLPWR channel); leaders/assists can assign other paladins.
  - Aura button and optional Righteous Fury button with timer; optional mouseover fading.

• |cffffd100Alts Dashboard (Forever):|r
  - New tabbed detail window: Armory (gear with enchants), Character, Talents and Legacy.
  - Character: race, faction, location, experience with rested bonus, mail, free bag slots, last login (hint after 30 days), riding skill.
  - All primary and secondary professions with progress plus reputation for every known faction.
  - Talents: rebuilt talent trees, switchable between primary and secondary spec.
  - Legacy: legacy trees (Adventure, Professions, Resourcefulness) with available and spent points.
  - "Ruleset" column (PvE, PvP, RP, Hardcore) instead of realm; gold now includes silver.

• |cffffd100Character Frame (Forever):|r
  - Armory view: large model, item name, enchant or "missing" and durability next to every slot.
  - Name left-aligned and larger (room for titles); titles and equipment manager remain available via the tabs.
  - Stats panel: Blizzard tooltips integrated; during combat the last valid values stay visible.

• |cffffd100Unit Frames:|r
  - Frame extension for elite (gold), rare (silver), rare elite and boss (red), adjustable size.
  - PvP flag for hostile and friendly players and NPCs in faction colors – also on your own player frame.
  - Role, leader and assistant icons in A-UI style for party and raid.
  - Smoke animation in three modes: Fixed, Resource-friendly and Smokey (16 frames).
  - Animated "zZZ" while resting; debuff highlight, castbar and additional power bar in A-UI shape.

• |cffffd100New & Extended Modules:|r
  - Cooldown Manager: Blizzard's cooldown viewer in A-UI, ElvUI or Blizzard style, with smoke, mouseover and flyout.
  - AutoBar: food, drink, buff food, potions, bandages and flasks as a bar with flyout menu.
  - Bags: categories (incl. camping, fishing, elixirs, potions, ammunition, recipes), free slots split by bag type, quiver hint for ammunition.
  - Map pins (Forever): capital city pins with toggleable categories, custom pins via /auipin.
  - Calendar: Blizzard calendar linked with your own events.

• |cffffd100Stability & Compatibility:|r
  - Adapted to newer client APIs (C_Item, C_UnitAuras) and secret values during combat.
  - Microbar: store and help buttons work again; new buttons for store and buffs.
  - Several diagnostic commands (/auitalents, /auilegacy, /auibuffs debug and more) for quick troubleshooting.

|cff00ffd2Version 1.3.0|r
• |cffffd100New Module: Calendar (TBC Classic & Retail):|r
  - TBC Classic Calendar: Dedicated monthly grid calendar for Classic clients hooked directly into the microbar.
  - Darkmoon Faire (DMF): Automatic tracking of setup, active duration, and location rotation (Mulgore, Goldshire, Shattrath).
  - World Events & Resets: Static TBC holidays (Brewfest, Hallow's End, etc.) and automatic Wednesday raid reset indicators.
  - Custom Events & Notes: Create, edit, and delete all-day or time-based events with custom start and end date pickers.
  - Color-Coded Event Bars: Up to 3 stacked event bars per day cell with custom border tinting via color picker.
  - Series Deletion: Multi-day event spans can now be deleted in their entirety with a single click.
  - Microbar Tooltip Integration: Calendar microbar button dynamically shows active world events and today's planned notes.

• |cffffd100Merchant Frame Extension:|r
  - Dynamic Grid: Configurable columns and rows for both vendor and buyback interfaces.
  - Instant Search: Integrated search box in the top-right corner that fades and desaturates non-matching items.
  - Layout Fix: Relative anchoring ensures consistent button placement across any custom frame size.

• |cffffd100Minimap Button Bag:|r
  - Added dedicated Minimap Bag module to neatly bundle all third-party minimap buttons.
  - Rendering Fix: Restructured frame strata and parent hierarchy so addon icons render fully opaque in the foreground.

• |cffffd100Extended Coloring & Borders:|r
  - Added gradient border support for Calendar, Character Frame, Stats Panel, Inspect Frame, and Minimap Bag.
  - Target Class Colors: Inspect frame now supports dynamic target class coloring and target class gradients.
  - Full orientation control (horizontal/vertical) and gradient inversion support.

• |cffffd100Alts Dashboard (Midnight & Playtime):|r
  - Silent played-time tracking (/played) without chat output.
  - Added tracking for Catalyst charges and configured Midnight currency IDs (Coffer Keys & Crests).
  - Pixel-perfect column alignments for all header elements and data rows.

|cff00ffd2Version 1.2.0|r
• |cffffd100Alts Dashboard:|r
  - TBC Classic: Automatic role detection (Tank, Heal, DPS) based on talent tree point distribution.
  - Interactive Notes: Right-click any character row to add, edit, or remove custom notes.
  - Optimized table layout and removed unused columns.
  - Added 3-color gradient border styling matching the Top & Bottom panels.

• |cffffd100Coloring & Borders:|r
  - Chat EditBox: Added setting to apply class colors or gradients to the text input box border.
  - Alts Dashboard: Full integration into the Coloring settings with class gradient and custom color support.

• |cffffd100Localization & Options:|r
  - Full synchronization of English and German localizations across all installer, tooltip, and design settings.
  - Resolved the duplicate "Info & Help" tab issue in AceConfig.
  - Plugin version display cleanly hooked into the ElvUI header via LibElvUIPlugin.

• |cffffd100Stability & Cross-Client:|r
  - Refined client checks for TBC Classic and Retail (Midnight).
  - Hardened tooltip calculations and DataText font hooks against nil errors.
]]