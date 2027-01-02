# Spieldesign: Klondike (Arbeitstitel)

Stand: freigegeben am 31.12.2026. **[Vorschlag]** heißt: nicht von dir vorgegeben, sondern mein Vorschlag.

## 1. Idee in drei Sätzen

Du bist ein junger Europäer, der in die USA ausgewandert ist und 1897 dem Goldrausch an den Klondike folgt. Du wäschst Gold, erkundest eine raue nordische Landschaft, baust dir ein Geschäft auf und musst dabei warm, satt und gesund bleiben. Es gibt keine Hauptgeschichte: Dein Weg vom Neuling zum wohlhabenden Mann (oder zum Bankrotteur) ist die Geschichte.

## 2. Vorgaben

| Thema | Entscheidung |
|---|---|
| Schwerpunkt | Geld verdienen, Erkunden, Überleben |
| Story | Keine. Dafür Dialoge, kleine Aufträge, Zufallsereignisse, Ruf |
| Kälte und Hunger | Spürbar, aber nicht die Hauptschwierigkeit |
| Figur | Feste Figur mit wählbarem Namen und Aussehen |
| Stil | Realistisch |
| Geräte | Browser am PC, auch schwächere Rechner |
| Steuerung | Maus und Tastatur |
| Sprache | Deutsch |
| Veröffentlichung | GitHub Pages |

**Nicht-Ziele:** Hauptgeschichte, Zwischensequenzen, Mehrspieler, Sprachausgabe, Grafik auf RDR2-Niveau.
**Woran das Spiel scheitern würde:** ruckelt auf normalen Laptops, lange Ladezeiten, leere Landschaft, Überleben als lästige Pflicht.

## 3. Was „realistisch“ hier bedeutet

Browser und schwache Geräte setzen Grenzen. Realistisch heißt deshalb:

- glaubwürdige Proportionen, Kleidung, Werkzeuge und Gebäude der Zeit
- Oberflächen aus echten Fotos (Holz, Fels, Schnee, Schlamm) in kleiner Auflösung
- Stimmung durch Licht, Nebel, Wetter, Himmel und Ton statt durch viele Details
- wenige, dafür gute Modelle, die sich in Größe und Farbe abwandeln

Gesichter, Haare und Stoffe bleiben sichtbar einfacher als in großen Produktionen.

## 4. Die Spielfigur

- Junger Europäer, Anfang 20, seit Kurzem in den USA. Name frei wählbar.
- Aussehen: Gesicht, Haare, Bart, Hautton, Kleidung.
- **[Vorschlag]** Herkunft wählbar (z. B. Deutschland, Irland, Schweden, Italien). Sie ändert einzelne Dialogzeilen und einen kleinen Startgegenstand, aber keine Stärke.
- **[Vorschlag]** Fähigkeiten wachsen durch Benutzung: Schürfen, Handeln, Wildnis, Reiten, Schießen.

## 5. Spielschleifen

- **Minuten:** Stelle suchen → Pfanne schwenken → Gold sehen → weiter oder Platz wechseln.
- **Ein Spieltag:** Ausrüsten → hinausziehen → schürfen, jagen, entdecken → Lager oder Rückweg → wiegen, verkaufen, einkaufen.
- **Langfristig:** Pfanne → Waschrinne → Claim → Schacht → Angestellte → eigenes Geschäft → neue Regionen.

**[Vorschlag]** Ein Spieltag dauert 40 echte Minuten, davon etwa 28 hell. Schlafen überspringt Zeit. Jede Jahreszeit dauert 7 Spieltage.

## 6. Systeme

### 6.1 Gold und Geld (Schwerpunkt)

- **Pfanne:** kurzes Geschicklichkeitsspiel. Zu hastig spült Gold weg, zu langsam kostet Zeit. Farbe des Sandes und Lage am Bach verraten gute Stellen.
- **Waschrinne:** braucht fließendes Wasser und Nachschub an Kies, bringt mehr.
- **Schacht im Permafrost:** Boden mit Feuer auftauen, graben, Aushub im Frühjahr waschen. Winterarbeit mit großer Auszahlung.
- **Vorkommen** sind begrenzt und pro Spielstand anders verteilt.
- **Claims:** abstecken, beim Mining Recorder eintragen, kaufen, verkaufen. Historisch waren Bach-Claims 1897 500 Fuß lang, mit höchstens einer eigenen Eintragung pro Gebiet. Im Spiel verkleinert.
- **Verkauf:** Gold wird gewogen. Käufer unterscheiden sich in Preis und Ehrlichkeit.
- **Preise** folgen Angebot, Nachfrage und Jahreszeit. Ist der Fluss zugefroren, werden Lebensmittel teuer.
- **Geschäfte:** Laden, Saloon, Hotel, Transport, Sägewerk mit Angestellten, Lager und Konkurrenz. Seit v0.19: Bohnenküche, Pelzhandel, Warenhaus, Tanzpalast, Grand Hotel und Bank in der Weststraße. Ein Haus zahlt sich in drei bis sieben Spieltagen aus. Ohne Verwalter muss man Lager und Kasse selbst im Blick behalten.
- **Geldsenken**, damit Reichtum nicht langweilig wird: Löhne, Abgaben, Ausrüstung, Ausbau, Glücksspiel. Dazu Luxus im Salon Fontaine (Kleidung, feine Ausrüstung, Einrichtung der Villa, Denkmal). Der Rang steigt mit dem Vermögen und sinkt nie.

### 6.2 Erkunden (Schwerpunkt)

- Karte mit Nebel, die sich beim Reisen aufdeckt, dazu eigene Markierungen.
- Verlorene Minen, verlassene Hütten, Höhlen, Schatzhinweise aus Briefen und Gesprächen.
- **Regel für die Weltdichte [Vorschlag]:** Alle ein bis zwei Gehminuten gibt es etwas Lohnendes.
- Landmarken wie Bergform, Rauch oder Flussbiegung helfen bei der Orientierung statt vieler Marker.

### 6.3 Überleben

- Drei Werte: **Wärme, Sättigung, Gesundheit**. Bewusst kein Durst und keine Müdigkeitsleiste.
- Am brennenden Feuer heilt man von allein (ganz in gut 90 Sekunden, auch hungrig), unterwegs langsam, solange man warm und satt ist.
- Niedrige Werte schwächen zuerst (langsamer, zitternde Hände beim Schürfen). Gefährlich wird es erst nach langer Vernachlässigung.
- Schutz: Kleidung, Feuer, Zelt, Hütte. Nasse Kleidung kühlt aus.
- **Ziel:** Wer vernünftig ausgerüstet losgeht, muss sich höchstens einmal pro Spieltag aktiv kümmern. Ein Schneesturm darf eine Reise bestimmen, der Alltag nicht: alle zwei bis drei Tage, höchstens sechs Stunden, nie am ersten Tag, immer angekündigt und mit der Schaufel überall zu überstehen.
- Bewusstlosigkeit statt Spielende: Du wachst gerettet auf und verlierst Zeit und etwas Besitz.
- Schwierigkeit: Entspannt, Normal, Hart.

### 6.4 Jagen, Fischen, Sammeln, Handwerk

Elch, Karibu, Hase, Lachs, Äsche, Beeren, Holz, Felle. Kurze Rezeptliste mit klarem Nutzen: Essen, Kleidung, Lagerteile, einfache Reparaturen.

### 6.5 Reisen

Zu Fuß, Pferd, Kanu, Hundeschlitten, Flussdampfer. Der Dampfer dient als Schnellreise zwischen Regionen und verdeckt dabei das Laden.

### 6.6 Menschen und Dialoge

- Feste Bewohner mit Namen, Beruf, Tagesablauf und Meinung über dich, dazu einfache Passanten.
- Dialoge mit Antwortauswahl. Sie reagieren auf Ruf, Wetter, Tageszeit, Besitz und frühere Entscheidungen.
- Gespräche haben einen Nutzen: Gerüchte, Preise, Aufträge, Karten, Warnungen.
- Aufträge sind klein und in sich geschlossen (Lieferung, Suche, Schuldner, Rettung).
- **Ruf** pro Gruppe: Schürfer, Händler, Mounties, Tr'ondëk Hwëch'in, Tagish, Tlingit, Inuit.

### 6.7 Gesetz und Konflikte

- Die **North-West Mounted Police** kontrolliert den Yukon: Patrouillen, Zoll, Aufträge, Fahndung. In Dawson sind Schusswaffen im Alltag tabu.
- Banditen, Claim-Räuber, Bären und Wölfe. Kämpfe sind selten, kurz und gefährlich; oft hilft Reden, Zahlen oder Weglaufen.
- Gewalt ohne drastische Darstellung.
- **Abweichung vom Auftrag:** Für die Gegend um Skagway und Dyea belegen die Quellen US-**Infanterie** (14. Regiment ab Februar 1898, ab Mai 1899 Kompanie L des 24. Regiments aus schwarzen Soldaten), keine Kavallerie. **[Vorschlag]** Wir zeigen diese Infanterie. Reiter sind dann die Mounties.

**Funde zum Benutzen (v0.21):** Sieben Fundorte geben Dinge, die man behält: Rodelschlitten (an jedem Hang mit Handlungstaste losfahren, A/D lenken, Rekordweite wird gemerkt), herrenloses Hundegespann (will erst Futter), Kanu, Schneeschuhe (kaum Einsinken), Fernrohr (Karte deckt sich weiter auf), Gewehr mit Patronen, Bündel mit Laterne und Spitzhacke. Wer Gespann oder Kanu schon hat, bekommt Geld.

**Gefechte (v0.17):** Ab Tag 2 geraten draußen gelegentlich zwei Gruppen aneinander: Mounties, US-Kavallerie, Leute vom Steinbach, Schmuggler, im Norden die Jäger vom Ostkap. Die Spielfigur kann wegbleiben, helfen, Verwundete verbinden oder eine Waffenruhe aushandeln. Seit v0.20 fällt etwa die Hälfte der Getroffenen, die anderen sitzen verwundet im Schnee. Gefallene kann man ausrauben. Das gilt für alle Gruppen gleich, ohne Blut, und wer es vor den Augen ihrer Leute tut, verliert dort Ansehen. Wer auf jemanden schießt, hat dessen Seite gegen sich und verliert dort Ansehen.

## 7. Indigene Völker

Auf Wunsch gibt es seit v0.17 Gefechte mit indigenen Gruppen. Dafür gilt: Die Gruppen sind erfunden, sie haben einen nachvollziehbaren Grund, ein Lager mit Namen und Gesprächen, und man kann sich auf ihre Seite stellen. Belohnt wird auch, wer vermittelt.

**Grundsatz:** eigenständige Gesellschaften mit Namen, Zielen, Humor und Konflikten. Sie sind nie Gegnerhorden, Zaubererfiguren oder bloße Helfer.

| Volk | Belegt | Rolle im Spiel |
|---|---|---|
| Tr'ondëk Hwëch'in | Tr'ochëk an der Klondike-Mündung war ihr zentraler Ort zum Fischen und Versammeln. Der Goldrausch verdrängte sie; Chief Isaac führte sie durch diese Zeit, später lebten sie in Moosehide. | Verhandeln um Fischgründe und Holz, Handel, Landeskenntnis. Die Verdrängung ist sichtbar und das eigene Schürfen hat Folgen. |
| Tagish | Trugen Lasten am Chilkoot. Keish (Skookum Jim) und Kāa Goox (Dawson Charlie) waren 1896 am Goldfund beteiligt; wer zuerst fand, ist umstritten. | Transport, Handel, Wissen über die Route, eigene Claims. |
| Tlingit | Kontrollierten den Chilkoot als Handelsroute im Besitz von Clans; Packunternehmer, die teils um ihren Lohn betrogen wurden. | Geschäftspartner und Konkurrenz im Transport, feste Preise und Verträge. |
| Inuit (Inuvialuit) | Handel und Arbeit rund um die Walfänger auf Qikiqtaruk (Herschel Island) ab etwa 1890, mit schweren sozialen Folgen. | Handel im hohen Norden, Reisen im Eis. |

**Regeln**
- Alle Dialogfiguren sind erfunden. Echte Personen werden höchstens erwähnt.
- Keine nachgestellten Zeremonien, Gesänge oder heiligen Gegenstände.
- Sprachen nur mit belegten Wörtern. Rassismus der Zeit darf vorkommen, wird aber nie als richtig dargestellt.
- Vor M7 folgt eine eigene Recherche mit Quellen der Völker selbst. Ideal wäre Rückmeldung aus den Gemeinschaften; bis dahin behaupten wir keine geprüfte Authentizität.

## 8. Welt

| Region | Charakter | Zuerst in |
|---|---|---|
| Goldbäche (Bonanza, Eldorado) | Schürfen, Hütten, Lärm | M1 |
| Dawson City | Handel, Menschen, Saloon | M4 |
| Wälder und Berge | Jagd, Höhlen, verlorene Minen | M5 |
| Yukon River | Kanu, Dampfer, Fischfang | M8 |
| Chilkoot Pass | Aufstieg, Zoll, Transportgeschäft | M8 |
| Tundra im hohen Norden | Härteste Kälte, Polarlicht | M8 |

Die Hauptregion mit Goldbächen, Dawson City und Wildnis ist 2 × 2 km groß und hängt zusammen. Weitere Regionen sind etwa 1 × 1 km groß. Entfernungen sind stark verkürzt. Historischer Rahmen: Start im Frühjahr 1897, die Stadt wächst sichtbar.

## 9. Bedienung

| Aktion | PC |
|---|---|
| Laufen | WASD, Umschalt = rennen |
| Kamera | Maus |
| Benutzen | E |
| Inventar, Karte | Tab, M |
| Pfanne schwenken | Maus kreisen |

Texte mindestens 16 px groß, Untertitel, abschaltbares Kamerawackeln, freie Tastenbelegung.

## 10. Offene historische Prüfungen

Diese Werte sind nicht belegt und werden vor M2 bzw. M6 geprüft: Gebühren für Lizenz und Claim, Höhe der Abgabe, genauer Zeitpunkt des Umzugs nach Moosehide.

## Quellen

- [NPS: Ton of Goods](https://home.nps.gov/klgo/learn/historyculture/tonofgoods.htm), [14th Infantry](https://www.nps.gov/klgo/learn/historyculture/14th-infantry.htm), [Company L](https://www.nps.gov/klgo/learn/historyculture/company-l.htm), [Keish](https://www.nps.gov/people/keish-skookum-jim.htm)
- [Parks Canada: Chilkoot](https://parks.canada.ca/lhn-nhs/yt/chilkoot/culture/hist), [Herschel Island](https://www.parks.canada.ca/culture/designation/evenement-event/ile-herschel-island)
- [Canada's History: Reconsidering the Gold Rush](https://canadashistory.ca/explore/peace-conflict/reconsidering-the-gold-rush)
- [Yukon Archives: Discovery](https://archives-ftp.gov.yk.ca/exhibits/klondike/en/discovery.html), [Bergbauregeln 1897](https://archives-ftp.gov.yk.ca/library/normal/Regulations_Governing_Placer_Mining_1897.pdf)

Für M6: Abgabe 10 % und Schürferschein 10 $ sind durch Suchauszüge gestützt. Die Eintragsgebühr von 15 $, der Tageslohn im Spiel (5 $) und die Frist von 3 Spieltagen sind Spielwerte ohne geprüfte Quelle. Winterarbeit mit Feuer im Schacht: [NPS: Burning Down to Northern Gold](https://www.nps.gov/yuch/learn/historyculture/burning-down-to-northern-gold.htm).

Bisher wurden Suchauszüge ausgewertet, nicht die vollständigen Dokumente.

Für M2 geprüft (Näherungen, Quellen: University of Washington, Klondike-Dokumente 81 und 124; National Park Service): Goldstaub galt in Dawson je nach Reinheit etwa 15 bis 19 $ pro Unze, im Spiel sind es 16 $. Mehl kostete 6 $ für 50 Pfund, Speck 40 Cent pro Pfund, im Hungerwinter ein Vielfaches. Der Schürferschein kostete 10 $, die Abgabe betrug 10 %.
