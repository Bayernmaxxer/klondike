# Roadmap

Stand: freigegeben am 31.12.2026.

**Fertig ist ein Meilenstein erst, wenn** das Spiel ohne Fehler startet, alle Tests laufen, der Web-Export funktioniert, alles committet ist und du es ausprobiert hast.

Jeder Meilenstein ist für sich spielbar. Du kannst nach jedem aufhören, umplanen oder Reihenfolgen tauschen.

| | Inhalt | Du probierst aus |
|---|---|---|
| **M0** Fundament | Neues Repository, Godot-Projekt, Ordner, Tests, automatischer Web-Bau (noch nicht veröffentlicht), `CLAUDE.md`, `ASSETS.md` | Öffnet sich die leere Testseite? |
| **M1** Laufen am Bach | Figur, Kamera, 500 × 500 m Tal mit Bach, Maus/Tastatur und einfache Touch-Bedienung, Grafikstufen, Leistungsanzeige, Winter mit begehbarem Schnee (Spuren, Einsinken, Schneestaub, Schneefall) | Fühlt sich das Laufen gut an? Wie viele Bilder pro Sekunde auf PC und iPad? |
| **M2** Erstes Gold | Pfanne, Inventar, Händler, Waschrinne, Speichern | Macht das Schürfen 20 Minuten lang Spaß? |
| **M3** Draußen überleben | Wärme, Sättigung, Gesundheit, Feuer und Zelt, Tag/Nacht, wechselndes Wetter, das den Schnee verändert | Spürbar, aber nicht nervig? |
| **M4** Dawson City | Kleine Stadt, etwa 12 feste Bewohner mit Tagesablauf, Dialoge, erste Aufträge, Figur gestalten | Wirkt die Stadt lebendig? |
| **M5** Wildnis | Pferd, Wälder und Berge, Karte mit Nebel, Höhlen, Jagd, Kampf | Lohnt sich das Erkunden? |
| **M6** Eigenes Geld | Claims, Schacht im Permafrost, Preise nach Angebot und Nachfrage, ein Geschäft mit Angestellten | Ist Reichwerden spannend, nicht nur Zahlenpflege? |
| **M7** Gesellschaft | Mounties, Gesetz, Ruf, Tr'ochëk und Handel mit Tr'ondëk Hwëch'in, Tagish und Tlingit | Wirken die Menschen glaubwürdig und respektvoll? |
| **M8** Große Welt | Nacheinander: Yukon River (Kanu, Dampfer), Chilkoot Pass, hoher Norden (Inuit, Hundeschlitten, Polarlicht), weitere Geschäfte, Feinschliff | Region für Region |

## Änderungen gegenüber deinem ersten Plan

- Die Hauptgeschichte in M8 entfällt. Dialoge, Aufträge und Zufallsereignisse bleiben.
- Die Karte mit Nebel und Höhlen kommt schon in M5, weil Erkunden ein Schwerpunkt ist.
- Touch und iPad werden schon in M1 getestet, nicht erst am Ende.
- Der Schnee kommt auf Wunsch schon in M1 und bedeckt fast die ganze Karte.
- Das Speichern kommt in M2, damit jeder spätere Test darauf aufbaut.

## Entscheidungspunkte

- **Nach M1:** Gelände-Weg B behalten? Trägt das iPad? Reicht der realistische Stil bei dieser Leistung? Falls nicht, ändern wir hier den Plan, denn später wird es teuer.
- **Nach M2:** Macht die Kernschleife Spaß? Vorher bauen wir keine Stadt.
- **Vor M7:** eigene Recherche zu den indigenen Völkern.
- **Vor der ersten Veröffentlichung:** ausdrückliches OK von dir.

## Größte Risiken

| Risiko | Gegenmittel |
|---|---|
| Realistischer Look auf schwachen Geräten | Früh messen, Stimmung vor Details, drei Grafikstufen |
| iPad-Safari stürzt ab oder lädt neu | Test in M1; notfalls iPad streichen oder nur niedrige Stufe |
| Freie realistische Menschen, Tiere und Kleidung der Zeit sind selten | In M1 früh nach Assets suchen, wenige Grundmodelle vielfach abwandeln |
| Umfang wächst zu stark | Pro Meilenstein feste Liste, neue Ideen kommen auf eine Merkliste |
