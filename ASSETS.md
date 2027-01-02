# Assets und fremde Bestandteile

Jede fremde Datei steht hier mit Quelle und Lizenz, bevor sie ins Repository kommt.

| Datei | Was | Quelle | Lizenz | Im Spiel enthalten |
|---|---|---|---|---|
| `addons/gut/` | Testrahmen GUT 9.7.1 | https://github.com/bitwes/Gut | MIT, siehe `addons/gut/LICENSE.md` | Nein |
| `addons/dialogue_manager/` | Dialogue Manager 4.3.0, Gespräche (ab M4) | https://github.com/nathanhoad/godot_dialogue_manager | MIT, siehe `LICENSE` im Ordner | Ja |
| `addons/gloot/` | GLoot 3.0.2, Inventar (ab M2) | https://github.com/peter-kish/gloot | MIT, siehe `LICENSE` im Ordner | Ja |
| `addons/sky_3d/` | Sky3D 2.1.0, Reserve für Tag und Nacht; das Spiel nutzt einen eigenen, leichteren Himmel mit Nordlicht | https://github.com/TokisanGames/Sky3D | MIT; Milchstraße: ESO/S. Brunier, CC BY 4.0 (Nennung im Spiel nötig); Mond: GPoSM, MIT | Noch nicht |
| `assets/player/*.glb` | Spielfigur und Bewohner (auch in Tr'ochëk), eigene Kleidung und Bearbeitung mit `tools/blender/make_player.py` | Grundkörper: https://github.com/makehumancommunity/makehuman | CC0 | Ja |
| `assets/player/shirt.jpg` | Leinen | https://polyhaven.com/a/rough_linen | CC0 | Ja |
| `assets/player/cloth.jpg` | Wollstoff, entfärbt | https://polyhaven.com/a/poly_wool_herringbone | CC0 | Ja |
| `assets/player/trousers.jpg`, `denim.jpg` | Hosenstoff, einmal entfärbt | https://polyhaven.com/a/denim_fabric_03 | CC0 | Ja |
| `assets/player/leather.jpg` | Leder | https://polyhaven.com/a/brown_leather | CC0 | Ja |
| `assets/nature/ground_colors.jpg`, `ground_normals.png` (1) | Wiese | https://polyhaven.com/a/leafy_grass | CC0 | Ja |
| dieselben (2) | Waldboden | https://polyhaven.com/a/forest_ground_04 | CC0 | Ja |
| dieselben (3), `ground_gravel_n.png` | Kies | https://polyhaven.com/a/ganges_river_pebbles | CC0 | Ja |
| dieselben (4) | Fels | https://polyhaven.com/a/rock_face_03 | CC0 | Ja |
| `assets/nature/snow_n.png`, `ground_normals.png` (5) | Schneeoberfläche | https://polyhaven.com/a/snow_02 | CC0 | Ja |
| `assets/nature/rock_07*`, `rock_09*` | Steine, verkleinert | https://polyhaven.com/a/rock_07, https://polyhaven.com/a/rock_09 | CC0 | Ja |
| `assets/nature/spruce*` | Fichten, eigenes Modell mit `tools/blender/make_nature.py` | Zweige: https://polyhaven.com/a/fir_tree_01, Rinde: https://polyhaven.com/a/pine_bark | CC0 | Ja |
| `assets/nature/grass.png` | Gras | https://polyhaven.com/a/grass_medium_02 | CC0 | Ja |
| `assets/music/*.ogg` | Musik, komponiert und berechnet mit `tools/audio/make_music.py` | Eigene Arbeit | wie das Projekt | Ja |
| `assets/title/title.jpg` | Titelbild, Aufnahme aus dem Spiel | Eigene Arbeit | wie das Projekt | Ja |
| `assets/fonts/IMFe*.ttf` | IM Fell English von Igino Marini, [Google Fonts](https://github.com/google/fonts/tree/main/ofl/imfellenglish) | SIL OFL 1.1 | Text liegt bei | Ja |
| `assets/animals/*.glb` | Pferd, Karibu, Wolf, Hase, Schlittenhund, eigene Modelle mit `tools/blender/make_animals.py` | Eigene Arbeit | wie das Projekt | Ja |
| `assets/cave/*` | Stollen, eigenes Modell mit `tools/blender/make_cave.py` | Eigene Arbeit | wie das Projekt | Ja |
| `assets/map/*.jpg` | Papierkarten je Region, gezeichnet mit `tools/world/make_map.py` | Eigene Arbeit | wie das Projekt | Ja |
| `assets/props/soldier.glb` | Leichter Soldat für Kolonnen, vereinfacht aus der eigenen Figur mit `tools/blender/bake_soldier.gd` und `make_soldier.py` (Grundkörper MakeHuman, siehe Figuren) | Eigene Arbeit auf CC0-Grundlage | CC0 |
| `assets/props/climber_*.glb` | Kletterer der Menschenkette, vereinfacht aus der eigenen Figur mit `tools/blender/bake_climbers.gd` und `make_climbers.py` (Grundkörper MakeHuman, siehe Figuren) | Eigene Arbeit auf CC0-Grundlage | CC0 | Ja |
| `assets/props/*.glb` | Handelsposten, Waschrinne, Pfanne, Schaufel, Zelt, Lagerfeuer, Holzstapel, Sack, Häuser und Straßendinge von Dawson, Bank, Grand Hotel, Villa, Gewehr, Spitzhacke, Stolleneingang, Quarz, Fundorte (Steinmann, Stoßzähne, Grabkreuz, Boot, Blitzbaum, Geweihe, Schatzkiste), Trockengestelle und Spannrahmen in Tr'ochëk, Kanu, Paddel, Dampfer und Steg, Hundeschlitten, Walfangschiff, Erdhaus, Haus der Walfänger, Fellboot und Treibholz, eigene Modelle mit `tools/blender/make_props.py` | Eigene Arbeit | wie das Projekt | Ja |
| `assets/props/planks.jpg`, `grey.jpg`, `wood.jpg` | Bretter und altes Holz | https://polyhaven.com/a/weathered_planks, https://polyhaven.com/a/wood_planks_grey, https://polyhaven.com/a/rough_wood | CC0 | Ja |
| `assets/props/metal.jpg`, `bark.jpg`, `stone.jpg`, `gravel.jpg` | Blech, Rinde, Fels, Kies | https://polyhaven.com/a/metal_plate_02, https://polyhaven.com/a/pine_bark, https://polyhaven.com/a/rock_face_03, https://polyhaven.com/a/ganges_river_pebbles | CC0 | Ja |
| `assets/props/barrel*`, `crate_a*`, `crate_b*`, `lantern*` | Fass, Kisten, Laterne, verkleinert | https://polyhaven.com/a/wine_barrel_01, https://polyhaven.com/a/wooden_crate_01, https://polyhaven.com/a/wooden_crate_02, https://polyhaven.com/a/wooden_lantern_01 | CC0 | Ja |
| `assets/props/axe*`, `bucket*`, `stove*`, `pot*` | Axt, Eimer, Ofen, Topf, verkleinert | https://polyhaven.com/a/wooden_axe_03, https://polyhaven.com/a/wooden_bucket_01, https://polyhaven.com/a/barrel_stove, https://polyhaven.com/a/pot_enamel_01 | CC0 | Ja |
| `assets/props/table*`, `stool*`, `stump*` | Tisch, Hocker, Baumstumpf, verkleinert | https://polyhaven.com/a/wooden_table_02, https://polyhaven.com/a/wooden_stool_01, https://polyhaven.com/a/tree_stump_01 | CC0 | Ja |
| `data/motion/people.json` | Bewegungen der Menschen (Gehen, Laufen, Stehen, Reden), gekürzt und umgerechnet mit `tools/motion/make_motion.py`. "The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217." | CMU Graphics Lab Motion Capture Database, http://mocap.cs.cmu.edu, BVH-Fassung: https://github.com/una-dinosauria/cmu-mocap | Frei für jede Nutzung, Weitergabe erlaubt | Ja |
| `data/interiors/`, `world/interiors/` | Räume und Möbel, im Spiel aus Brettern gebaut | Eigene Arbeit | wie das Projekt | Ja |
| `assets/sounds/` | Alle Geräusche, rein rechnerisch erzeugt mit `tools/audio/make_sounds.py` | Eigene Arbeit | wie das Projekt | Ja |
| `world/regions/*/data/` | Landschaften, berechnet mit `tools/world/make_region.py`, `make_chilkoot.py` und `make_north.py` | Eigene Arbeit | wie das Projekt | Ja |
| `icon.svg` | Symbol | Eigene Arbeit | wie das Projekt | Ja |

Die Browser-Version enthält die Godot Engine (MIT, https://godotengine.org/license). Die Lizenztexte stehen im Spiel unter „Lizenzen“.
