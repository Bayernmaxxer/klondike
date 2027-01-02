# Klondike

3D-Spiel zum Goldrausch in Godot 4.8 (GDScript), läuft im Browser. Der Nutzer ist kein Profi-Entwickler: auf Deutsch antworten, kurz und verständlich.

## Befehle

- `tools/setup_godot.sh`: Godot und Web-Vorlagen installieren (großer Download, etwa 1,4 GB)
- `tools/test.sh`: alle Tests
- `tools/build_web.sh`: Web-Version nach `build/web`, prüft die Downloadgröße (höchstens 40 MB)
- `tools/build_web.sh debug`: Web-Version mit genauen Fehlermeldungen
- `node tools/smoke_test.cjs`: Web-Version in Chromium starten, in die Welt gehen und laufen, Bild in `build/smoke.png` ansehen

Ein Meilenstein ist erst fertig, wenn alle drei Prüfungen laufen, alles committet ist und der Nutzer weiß, was er ausprobieren soll.

## Regeln

- Freigegebene Vorgaben: `docs/GDD.md`, `docs/ARCHITEKTUR.md`, `docs/ROADMAP.md`. Änderungen daran mit dem Nutzer absprechen.
- Nur Compatibility-Renderer. Web-Export ohne Threads und ohne Erweiterungen, sonst läuft er nicht auf GitHub Pages.
- Schnee: `world/snow/`. Alles, worauf Schnee liegt, bindet `world/terrain/region.gdshaderinc` ein. Spuren und Bremsen rechnet `SnowTracks`.
- Landschaft: `tools/world/make_region.py world/regions/creek/data [Vorschau.png]` erzeugt die Dateien in etwa 30 Sekunden (braucht numpy, numba, scipy, pillow). Nie die Dateien von Hand ändern. Danach die Tests laufen lassen.
- Höhe, Schnee, Wassertiefe und Bodenart immer über `RegionData` abfragen.
- Zielgerät ist der PC. Das iPad ist gestrichen.
- Modelle entstehen mit den Skripten in `tools/blender/` (Blender als Python-Modul). Nicht von Hand ändern.
- Erweiterungen: Dialogue Manager (Gespräche), GLoot (Inventar), Sky3D (Himmel, ungenutzt und vom Export ausgeschlossen, weil der eigene Himmel leichter ist). Unverändert lassen, nur solche ohne GDExtension.
- Terrain3D nur als Editor, nie im Web-Export.
- Spielregeln als reine Klassen ohne Szene in `systems/`, mit Tests. Inhalte als Ressourcen in `data/`.
- Spielstand: `core/game_state.gd` (Inhalt) und `core/save_manager.gd` (Dateien). Bei Änderungen am Format `VERSION` erhöhen und alte Stände umwandeln.
- Gebäude und Dinge über `Props.spawn(name, …)` aufstellen, nie die Modelle direkt laden, sonst fehlt das Material.
- Zeit und Wetter: `systems/time`, `systems/weather`; Licht und Himmel daraus macht `world/sky/daylight.gd`. Das Wetter ergibt sich aus Startwert und Uhrzeit und wird nicht gespeichert.
- Schneestürme: Zeitplan in `Weather` (`next_storm`), Wirkung in `WorldLife` (Böen, Gegenwind, Warnung, `sleep_through`), Flocken und Schneefahnen in `world/snow/snow.gd`.
- Eigene Geschäfte: Regeln `systems/economy/business.gd` und `business_book.gd` (rechnet stundenweise, auch im Schlaf), Zahlen `data/business/business.json`, Häuser `biz_*` in `dawson.json`, Räume `biz_*` in `rooms.json` (`desk`, `crew`, `patrons`), Schilder, Denkmal und Feuerwerk in `world/business/`. Luxus: `luxury.gd` mit `data/business/luxury.json`, Möbel der Villa unter `"luxury"` im Raum `villa`. Ränge: `wealth.gd`.
- Überlebenswerte: `systems/survival/vitals.gd`. `tests/test_survival.gd` sichert „spürbar, aber nicht nervig“.
- Geräusche: `tools/audio/make_sounds.py assets/sounds`, abspielen über `Sounds`.
- Stadt: `data/town/dawson.json` (Häuser, Dinge, Laternen), `data/npcs/residents.json` (Aussehen, Orte, Tagesablauf), `data/dialogs/*.dialogue`, `data/quests/quests.json`. Dialoge sprechen nur über `talk.` (`systems/people/talk.gd`) mit dem Spiel. `Props.merge` fasst feste Teile je Material zusammen.
- Figuren: `tools/blender/make_player.py … <art>`, Kleidung und Farben über `Outfit`. Teile im Modell dürfen nicht wie Gelenke heißen.
- Tiere: `tools/blender/make_animals.py` (Kugelketten, eigene Gelenke), `AnimalGait` rechnet Schritt, Trab und Galopp. Werte je Art in `Animal.KINDS`, Auftauchen in `Wildlife`. Beim Reiten bewegt `Player` sich selbst, das Pferd folgt.
- Stollen: `region.set_underground(true)` blendet die Landschaft aus. Alles, was Höhe, Schnee oder Wasser an x/z abfragt, muss `region.underground` beachten.
- Papierkarte nach Änderungen an Landschaft oder Stadt neu zeichnen: `tools/world/make_map.py`.
- Kino: `ui/cinema/` – `Cinema` spielt Einstellungen (`Scenes` ist das Drehbuch), zeigt Titel und führt die Kinokamera (C). `Score` spielt Musik aus `tools/audio/make_music.py`. Vorspann und Fahrten laufen nur, wenn `Game.shows_films` gesetzt ist (Tests ohne).
- Fundorte: `data/finds/finds.json` (Text, Modell, Belohnung), Stand in `state.flags["find_<id>"]`, Aufbau in `FindsWorld`. Raben kreisen über dem nächsten unentdeckten Ort.
- Funde zum Mitnehmen: `"prop": "parts"` mit `"parts"` (verschwinden danach), `"more"` für weitere Gegenstände, `"grant"` (`sled`/`canoe`) für Gespann und Kanu. Rodeln: `Player.start_toboggan`.
- Augenblicke (erstes Polarlicht, erster Sturm …): Texte in `data/finds/moments.json`, Bedingungen in `Moments`, Bild in `Scenes.moment`.
- Gesetz: `Law` (Buße, Holzsägen, Preise nach Ansehen). Begegnungen: Personen in `data/npcs/strangers.json`, Ablauf in `Encounters`, Gespräch in `data/dialogs/<id>.dialogue`.
- Fluss: `world/river/` – `Canoe` (wie das Pferd: `Player` bewegt sich, das Kanu folgt), `Fishing` mit den Regeln in `FishRun`, `RiverWorld` baut den begehbaren Dampfer. Kapitän Reed wohnt in der dritten `Town` (`region.landing`). Alle Siedlungen: `region.towns()`.
- Regionen: `data/regions/regions.json`, geladen über `RegionStore`. `chilkoot` und `north` liegen im Browser nicht im Startpaket, sondern werden bei der ersten Reise geholt (`build/web/regions/`). Erzeugt mit `make_chilkoot.py`. `region.is_home()` = Klondike; nur dort gibt es `post`, `town`, `trochek`, `landing`, Pferd, Kanu, Stollen und Claims. Aufträge und Funde haben dafür ein Feld `region`. Reise: `talk.journey` → `Game._travel`.
- Hoher Norden (`north`): `make_north.py`, `world/north/NorthWorld` (Schiffe, Schollen, Angellöcher, Rennen), Siedlung `data/town/pauline.json`. In `regions.json` steuern `sea_ice` (Waldkanal = Meereis), `polar` (tiefe Sonne), `warmth`, `wind`, `caribou`, `foxes` und `journey` (Stunden, Preis, Text) eine Region. Karte: `make_map.py … sea_ice`. Modelle: `tools/blender/north_props.py`; `make_props.py <quellen> <ziel> name,name` baut nur einzelne.
- Hundegespann: `world/sled/dog_sled.gd` (Hunde, Leinen, Pfiff, Reise) und `systems/survival/dog_team.gd` (Regeln). `state.sled` leer = nicht gekauft, ohne Ort = wartet am Ankunftsort. Gefahren wird in `Player._mush`. Reisezeit: `JourneyWindow.hours`.
- Chilkoot-Pass: `world/pass/` – `PassWorld` (Lasten, Rutschbahn), `Climbers` (Menschenkette), `Stairs` (Stufen, Seil, Lastenseilbahn).
- Innenräume und Häuser zum Kaufen: `world/interiors/` – `Interiors` (Türen, Räume, Kauf), `Furniture` (Möbel). Daten: `data/interiors/rooms.json`, `houses.json`. Besitz und Truhe: `GameState.stashes`. Drinnen gilt `region.indoors` und `region.underground`.
- Bewegungen: `actors/player/gait.gd` spielt Aufnahmen aus `data/motion/people.json` (`tools/motion/make_motion.py`), `player_model.gd` setzt Arme, Kopf und Füße darauf.
- Fort, Feldlager, Winterlager: drei weitere `Town`s (`fort`, `garrett`, `steinbach`). Dinge und Orte dürfen dort frei stehen (`"x"`, `"z"` statt `"at"`), `"fence"` baut die Palisade. Die Bauplätze ebnet `tools/world/clear_ground.py` **nach** `make_region.py` ein.
- Truppen: `world/troops/` – leichte Soldaten (`assets/props/soldier.glb`, aus `tools/blender/bake_soldier.gd` und `make_soldier.py`), den Gleichschritt macht `soldier.gdshader`. Aufstellung in `data/troops/troops.json`. Dienst, Rang, Sold: `Duty` mit `data/npcs/duties.json`.
- Gefechte: `world/battle/` – `Battles` (Ablauf, Parteinahme, Verwundete, Beute), `Fighter`. Gruppen und Gründe in `data/battles/battles.json`. Ein Auftragsschritt mit `"battle"` löst eines aus. Etwa die Hälfte der Getroffenen fällt und kann durchsucht werden (`"loot"` je Gruppe), die anderen werden verwundet. Kein Blut, für alle Gruppen dieselben Regeln. Indigene Gruppen in Gefechten sind erfunden, haben einen Grund und im Spiel eine Stimme (GDD 7).
- Aufträge mit `"again": Stunden` gibt es nach dieser Pause wieder.
- Fundorte aus mehreren Dingen: in `finds.json` mit `"scene"`, `"turn"` und `"use"` (wo man steht). `"room"` macht sie betretbar (Raum in `rooms.json`, Fundstelle `"search"`), `"mine"` setzt einen Mineneingang davor. Gänge baut `world/interiors/tunnel.gd` aus `"tunnel"`-Punkten. Der Platz muss vorher als Lichtung in `clear_ground.py` (`WILD`) stehen.
- Einsiedler: die `Town` `wilds` mit `"free": true`. Häuser stehen frei (`"side": "free"`), `"label"` steht auf der Papierkarte, sobald die Gegend erkundet ist.
- Neue Version: Nummer in `project.godot` **und** Nummer und Text in `data/news.json` ändern. `Updates` zeigt dann laufenden Spielen die Meldung und nach dem Neuladen einmal, was neu ist.
- Tr'ochëk: zweite `Town` (`region.trochek`) mit `data/town/trochek.json` und `data/npcs/trochek.json`, Straße von Nord nach Süd (`street_x`). Ansehen in `state.fame["trondek"]`.
- Indigene Völker: vor jedem Inhalt `docs/RECHERCHE_M7.md` und GDD Abschnitt 7 lesen.
- Claims: Regeln in `Claim`/`ClaimBook` (reine Zeitrechnung in Stunden, auch über Schlaf hinweg), Aussehen in `ClaimSite`. Preise schwanken über `Demand`; `Market` ohne `demand` hat feste Preise.
- Alles Benutzbare in der Welt ist ein `Interactable` mit Handlungen auf E und F.
- Schneedecke auf Gebäuden steuert die globale Shader-Variable `snow_cover`.
- Systeme reden über Signale, nicht direkt miteinander.
- Assets nur CC0 oder mit Lizenz, die das Weitergeben erlaubt. Jedes Asset in `ASSETS.md` eintragen.
- Jeder Push auf `main` geht nach bestandenen Prüfungen automatisch online (GitHub Pages, vom Nutzer freigegeben am 31.12.2026).
- Bevor etwas Geld kostet, den Nutzer fragen.
- Aussehen, Steuerung und Spielgefühl beurteilt der Nutzer.
- Die Bilder pro Sekunde aus der Cloud sagen nichts aus, dort gibt es keine Grafikkarte.
- Völker beim Namen nennen (Tr'ondëk Hwëch'in, Tagish, Tlingit, Inuit). Regeln in `docs/GDD.md`, Abschnitt 7.
