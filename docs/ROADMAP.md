# Roadmap

Stand: freigegeben am 31.12.2026.

**Fertig ist ein Meilenstein erst, wenn** das Spiel ohne Fehler startet, alle Tests laufen, der Web-Export funktioniert, alles committet ist und du es ausprobiert hast.

Jeder Meilenstein ist für sich spielbar. Du kannst nach jedem aufhören, umplanen oder Reihenfolgen tauschen.

| | Inhalt | Du probierst aus |
|---|---|---|
| **M0** Fundament | Neues Repository, Godot-Projekt, Ordner, Tests, automatischer Web-Bau (noch nicht veröffentlicht), `CLAUDE.md`, `ASSETS.md` | Öffnet sich die leere Testseite? |
| **M1** Laufen am Bach | Figur, Kamera, Hauptregion 2 × 2 km mit Bächen, Fluss und Fernbergen, Maus/Tastatur, Grafikstufen, Leistungsanzeige, Winter mit begehbarem Schnee (Spuren, Einsinken, Schneestaub, Schneefall) | Fühlt sich das Laufen gut an? Wie viele Bilder pro Sekunde auf dem PC? |
| **M2** Erstes Gold | Pfanne, Inventar, Händler, Waschrinne, Speichern | Macht das Schürfen 20 Minuten lang Spaß? |
| **M3** Draußen überleben | Wärme, Sättigung, Gesundheit, Feuer und Zelt, Tag/Nacht, wechselndes Wetter, das den Schnee verändert | Spürbar, aber nicht nervig? |
| **M4** Dawson City | Kleine Stadt, etwa 12 feste Bewohner mit Tagesablauf, Dialoge, erste Aufträge, Figur gestalten | Wirkt die Stadt lebendig? |
| **M5** Wildnis | Pferd, Wälder und Berge, Karte mit Nebel, Höhlen, Jagd, Kampf | Lohnt sich das Erkunden? |
| **M6** Eigenes Geld | Claims, Schacht im Permafrost, Preise nach Angebot und Nachfrage, ein Geschäft mit Angestellten | Ist Reichwerden spannend, nicht nur Zahlenpflege? |
| **Kino und Entdecken** (Wunsch, 31.12.2026) | Vorspann, Kamerafahrten zu neuen Orten, Kinokamera (C), Bildlook, Titelbild, eigene Musik, 10 Fundorte mit Raben als Wegweiser und Schatzkarte | Fühlt es sich nach Abenteuer an? |
| **M7a** Gesetz und Begegnungen | Buße, Holzsägen, Ansehen mit Folgen, Fremde unterwegs | Sind die Begegnungen spannend und nicht zu häufig? |
| **M7b** Völker | Tr'ochëk mit drei Tr'ondëk Hwëch'in, drei Aufträge, eigenes Ansehen, ein Tagish-Händler unterwegs. Tlingit folgen mit dem Chilkoot Pass in M8 | Wirken die Menschen glaubwürdig und respektvoll? |
| **M8a** Yukon River | Kanu, Angeln, Dampfer im Winterlager, das andere Ufer | Fühlt sich das Paddeln gut an? Macht Angeln Spaß? |
| **M8b** Chilkoot-Pass | Zweite Region mit Hundeschlitten-Reise, Goldene Treppe, Lasten tragen, Rutschbahn, Sheep Camp, drei Tlingit, Kompass, Meldung bei neuen Versionen | Macht das Tragen Spaß oder ist es zu lang? Rutscht es sich gut? |
| **v0.15** Häuser und Bewegung | 15 Häuser zum Hineingehen, vier Häuser zum Kaufen mit Bett, Ofen und Truhe, Bewegungen aus echten Aufnahmen | Wirken Gehen und Laufen echt? Sind die Räume hell genug? Passen die Hauspreise? |
| **M8c** Hoher Norden | Dritte Region mit Meereis, tiefer Sonne und Polarlicht, eigenes Hundegespann, Walfangschiffe, Inuvialuit-Siedlung, Rennen, Eisangeln, Polarfüchse | Fährt sich das Gespann gut? Ist es zu kalt oder zu dunkel? |
| **v0.17** | Fort Halloran mit ganzem Regiment, US-Kavallerie in Camp Garrett, Winterlager am Steinbach, Dienst mit Rang, Gefechte, Waffenruhe | erledigt |
| **v0.18** | Belebte Wildnis: 21 neue Fundorte, darunter drei begehbare Minen und drei verlassene Gebäude, sechs Einsiedler mit Gesprächen und Aufträgen | erledigt |
| **v0.19** | Schneestürme mit Vorwarnung, Gegenwind und Schneeloch; sechs eigene Geschäfte in der neuen Weststraße; sechs Ränge des Reichtums, Salon Fontaine, Villa, Denkmal | erledigt |
| **v0.20** | Auf Wunsch mehr Gold: Bäche, Claims und Quarzadern etwa doppelt so reich. Gefallene nach Gefechten ausrauben | erledigt |
| **v0.21** | Auf Wunsch Funde zum Benutzen: Rodelschlitten für jeden Hang, verlassenes Hundegespann, Kanu, Schneeschuhe, Fernrohr, Gewehr, Ausrüstungsbündel | erledigt |
| **v0.22** | Auf Wunsch: am Feuer und in geheizten Räumen heilt man von allein (etwa 90 Sekunden), unterwegs viermal so schnell wie bisher | erledigt |
| **Danach** | Weitere Geschäfte und Räume, Feinschliff | |

## Änderungen gegenüber deinem ersten Plan

- Die Hauptgeschichte in M8 entfällt. Dialoge, Aufträge und Zufallsereignisse bleiben.
- Die Karte mit Nebel und Höhlen kommt schon in M5, weil Erkunden ein Schwerpunkt ist.
- Das iPad ist gestrichen (31.12.2026), Maßstab ist der PC. Die einfache Touch-Bedienung bleibt drin, wird aber nicht weiter gepflegt.
- Die Hauptregion ist auf Wunsch 2 × 2 km groß statt 1 × 1 km. Der Platz für Dawson City ist schon eingeebnet.
- Der Schnee kommt auf Wunsch schon in M1 und bedeckt fast die ganze Karte.
- Das Speichern kommt in M2, damit jeder spätere Test darauf aufbaut.

## Entscheidungspunkte

- **Nach M1:** Gelände-Weg B behalten? Reicht der realistische Stil bei dieser Leistung? Falls nicht, ändern wir hier den Plan, denn später wird es teuer.
- **Nach M2:** Macht die Kernschleife Spaß? Vorher bauen wir keine Stadt.
- **Vor M7:** eigene Recherche zu den indigenen Völkern.
- **Vor der ersten Veröffentlichung:** ausdrückliches OK von dir.

## Größte Risiken

| Risiko | Gegenmittel |
|---|---|
| Realistischer Look auf schwachen Geräten | Früh messen, Stimmung vor Details, drei Grafikstufen |
| Freie realistische Menschen, Tiere und Kleidung der Zeit sind selten | In M1 früh nach Assets suchen, wenige Grundmodelle vielfach abwandeln |
| Umfang wächst zu stark | Pro Meilenstein feste Liste, neue Ideen kommen auf eine Merkliste |
