# Architektur

Stand: freigegeben am 31.12.2026. Zahlen ohne Quelle sind Zielwerte, die wir ab M1 messen und anpassen.

## 1. Grundlagen

- **Godot 4.8 stable**, GDScript, Compatibility-Renderer (WebGL 2).
- Web-Export **mit einem Thread**: läuft auf GitHub Pages ohne besondere Server-Einstellungen und laut Godot-Doku besser unter macOS und iOS.
- Folge: Es gibt keine Hintergrund-Threads. Laden und Berechnen wird in kleine Häppchen pro Bild zerlegt.
- Im Browser nicht verfügbar: volumetrischer Nebel, SDFGI, VoxelGI, Compute-Shader. Verfügbar: Tiefen- und Höhennebel, Glow, Decals, gebackene Lightmaps.

## 2. Wichtigste Entscheidung: das Gelände

| Weg | Vorteil | Nachteil |
|---|---|---|
| A: Terrain3D überall | Fertiger, guter Editor | Web nur experimentell. Braucht Erweiterungs-Unterstützung, die laut Godot-Doku besondere Header verlangt. GitHub Pages setzt sie nicht; nötig wäre der Umweg über einen Service Worker. Zusätzlicher Download, iPad unsicher. |
| **B: Terrain3D nur als Editor, eigenes leichtes Gelände im Spiel (Empfehlung)** | Komfortables Bauen; im Browser nur normale Godot-Bausteine; volle Kontrolle über die Leistung | Wir schreiben Export und Darstellung selbst, etwas weniger Details |
| C: Gelände komplett in Blender | Einfachste Technik | Mühsam zu ändern, schlecht für eine wachsende Welt |

**B im Detail:** Höhen- und Materialkarte werden aus Terrain3D exportiert. Daraus entstehen Kacheln von 64 × 64 m in drei Detailstufen, mit einem Shader für vier Bodenarten plus Schnee und einer `HeightMapShape3D` für die Kollision. Terrain3D wird vom Web-Export ausgeschlossen.

**Schnee (`world/snow/`):** Rund um die Figur liegt ein feines Gitter, das der Shader nach Bodenhöhe, Schneetiefe und Spurenbild verformt. Das Spurenbild wandert mit; ältere Abdrücke bleiben gespeichert, solange das Spiel läuft. Weiter weg trägt das Gelände den Schnee selbst. Tiefer Schnee bremst, ausgetretene Wege weniger. Einzelne Flocken werden nicht physikalisch berechnet, sonst wäre es für das iPad zu viel.

**Prüfung in M1:** Weg B wird auf deinem Rechner und, falls vorhanden, deinem iPad gemessen. Einen kurzen Vergleich mit Weg A mache ich nur, wenn B optisch nicht reicht.

## 3. Leistungsziele

| | Niedrig (iPad, alter Laptop) | Mittel | Hoch |
|---|---|---|---|
| Bilder pro Sekunde | 30 | 60 | 60 |
| Dreiecke im Bild | 200.000 | 500.000 | 1 Mio. |
| Zeichenaufrufe | 250 | 500 | 900 |
| Texturen | 512 px | 1024 px | 1024 px |
| Schatten | nur Sonne, kurz | Sonne | Sonne, weiter |
| Interne Auflösung | 60–75 % | 85 % | 100 % |

**Testgeräte**

- **iPad (10. Generation):** A14-Chip, 4 GB Arbeitsspeicher. Maßstab für die Stufe Niedrig. Engpass ist eher der Speicher als der Chip.
- **Asus Vivobook 17X:** Gibt es mit reiner Intel-Grafik und mit eigener Nvidia-Grafikkarte. Bis das geklärt ist, planen wir mit Intel-Grafik und der Stufe Mittel.

- Erster Download höchstens **40 MB**, jede weitere Region höchstens **25 MB** (komprimiert).
- Die Stufe wird beim ersten Start gemessen und ist umstellbar.
- Mittel: MultiMesh für Gras und Bäume, Bilder statt Modelle in der Ferne, Nebel als Sichtgrenze, höchstens 12 voll animierte Menschen gleichzeitig.

**iPad-Risiken:** Safari lädt Seiten mit zu hohem Speicherverbrauch neu. Berichte nennen Kontextverluste und bei Godot 4.6.2 ein eingefrorenes Bild unter iPadOS 18.1. Ob das in 4.8 behoben ist, ist offen. Das iPad ist deshalb ein Ziel, aber **keine Zusage**, bis es in M1 auf einem echten Gerät läuft.

## 4. Aufbau

```
res://
  core/       Start, Ereignisse, Zeit, Speichern, Einstellungen, Regionen laden
  systems/    je ein Ordner pro Spielsystem (gold, survival, economy, npc, ...)
  actors/     Spieler, Menschen, Tiere
  world/      Gelände, Wetter, Himmel, regions/<name>/
  ui/         HUD, Menüs, Touch-Bedienung
  data/       items/, recipes/, prices/, dialogs/, quests/, npcs/
  assets/     Modelle, Texturen, Töne (Git LFS)
  tests/      automatische Tests
  tools/      Hilfsskripte, Gelände-Export
```

**Regeln**
1. Systeme reden über Signale eines kleinen Ereignis-Busses und kennen sich nicht direkt.
2. **Regeln und Darstellung sind getrennt.** Goldmenge, Preise und Wärme sind reine Rechenklassen ohne Szene und dadurch schnell testbar.
3. Inhalte sind Daten (`Resource`-Dateien). Ein neuer Gegenstand braucht keinen neuen Code.
4. Alles hat eine feste Text-ID (z. B. `item.gold_pan`), auch für Speicherstände.
5. Eingaben laufen über Aktionen. Maus, Tastatur und Touch lösen dieselben Aktionen aus.
6. Alle Texte stehen in Übersetzungsdateien, zuerst nur Deutsch.

Autoloads bleiben auf sechs begrenzt: `Events`, `GameClock`, `SaveManager`, `RegionLoader`, `Settings`, `Database`.

## 5. Welt laden

- Jede Region ist ein eigenes Paket (`.pck`), das erst bei Bedarf geladen wird. Die alte Region wird vorher entladen.
- Übergänge liegen an natürlichen Stellen: Pass, Fähre, Dampfer.
- Innerhalb einer Region werden Kacheln nach Entfernung ein- und ausgeblendet, mit festem Zeitbudget pro Bild (Ziel 3 ms).
- Menschen außerhalb der Sicht werden nur berechnet, nicht dargestellt: Ihr Ort ergibt sich aus Uhrzeit und Tagesablauf.

## 6. Speichern

- Format JSON mit Versionsnummer in `user://`, im Browser ist das IndexedDB. Alte Stände werden schrittweise umgewandelt.
- Jedes System liefert `save_state()` und `load_state()`. Gespeichert werden nur Abweichungen vom Ausgangszustand.
- Automatisch beim Schlafen, beim Regionswechsel und alle fünf Minuten. Drei Plätze plus Sicherungskopie.
- **Export und Import als Datei**, weil Browser gespeicherte Daten löschen können, besonders Safari oder der private Modus.

## 7. Tests und Veröffentlichung

- **Regeltests:** ohne Bild, bei jedem Push. Testrahmen: GUT 9.7.1. Offiziell für Godot 4.7, läuft in unseren Tests auch unter 4.8.
- **Starttest:** Der Web-Export wird in Chromium geöffnet und auf Fehler und ein sichtbares Bild geprüft.
- **Größentest:** Der Bau schlägt fehl, wenn Downloadgrenzen überschritten werden.
- GitHub Action: Checkout mit LFS → Tests → Web-Export → Pages. Freigegeben am 31.12.2026: Jeder geprüfte Stand von `main` geht online.
- Leistung kann ich in der Cloud nicht verlässlich messen, weil es dort keine Grafikkarte gibt. Das prüfst du mit der eingebauten Anzeige.

## 8. Repository und Assets

- Pages ist bei öffentlichen Repositorys kostenlos; private brauchen einen Bezahl-Tarif. GitHub begrenzt außerdem LFS-Speicher und -Datenmenge, deshalb kommen nur fertige Spieldateien hinein, keine großen Rohdaten.
- Nur CC0 oder Lizenzen, die das Weitergeben erlauben. Jedes Asset steht mit Quelle und Lizenz in `ASSETS.md`.
- **Mixamo:** Die Rohdateien gehören voraussichtlich nicht in ein öffentliches Repository. Bevorzugt werden daher CC0-Animationen; sonst wird die Lizenz vorher geprüft.

## 9. Werkzeuge

| Werkzeug | Stand |
|---|---|
| superpowers, feature-dev, commit-commands, claude-md-management | installiert |
| context7 | installiert, Netzfreigabe erteilt, Server erreichbar, Werkzeuge in der ersten Sitzung noch nicht geladen |
| Godot 4.8 | wird in M0 in der Cloud eingerichtet; du brauchst es nur zum eigenen Bearbeiten |
| Godot-MCP, Blender-MCP | fehlen, laufen nur mit deinem Computer. Ersatz: Godot über die Kommandozeile, Blender ohne Oberfläche |

## Quellen

[Godot: Web-Export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html), [Godot: Renderer](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html), [Terrain3D 1.1.0](https://github.com/TokisanGames/Terrain3D/releases/tag/v1.1.0-stable), [Terrain3D im Web](https://github.com/TokisanGames/Terrain3D/issues/502), [Godot-Fehler iPadOS](https://github.com/godotengine/godot/issues/126426)
