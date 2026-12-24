# Stadtlandschaft

Generative Stadtlandschaften als hochauflösende Druckgrafik, umgesetzt als Processing-Sketch.

| Stil 1: Altstadt | Stil 2: Hügeldorf |
| --- | --- |
| ![Altstadt](bilder/altstadt.jpg) | ![Hügeldorf](bilder/huegeldorf.jpg) |

## Starten

`Stadtlandschaft/Stadtlandschaft.pde` in [Processing 4](https://processing.org/download) öffnen und ausführen. Zusatzbibliotheken sind nicht nötig.

| Taste | Wirkung |
| --- | --- |
| Leertaste | neues Bild |
| `Z` | vorheriges Bild |
| `1` / `2` | Stil Altstadt / Hügeldorf |
| `P` | nächste Palette (Fiesta, Sonne, Nacht, Pastell) |
| `S` | Druckdatei im Ordner `Stadtlandschaft/druck` speichern |
| `V` | Vorschau speichern |
| `H` | Tastenhilfe ein/aus |

## Einstellen

Oben in `Stadtlandschaft.pde` stehen Papierformat (A5 bis A1, 30x40, 40x50, 50x70 oder ein eigenes Mass in cm), Querformat, dpi, weisser Rand und Beschnitt, dazu Regler für Hausgrösse, Schiefe, Pinselstrich und Papierstruktur.

Samen, Stil, Palette und Format stehen im Dateinamen jeder Druckdatei. Mit denselben Werten und Reglern entsteht dasselbe Bild wieder. Die Druckdateien sind PNG in sRGB.

## Aufbau

| Datei | Inhalt |
| --- | --- |
| `Stadtlandschaft.pde` | Einstellungen, Fenster, Tasten |
| `Szene.pde` | Anordnung der Häuser, Schatten, Fenster, Türen, Treppen, Masten |
| `Haus.pde` | Geometrie der Haustypen |
| `Malerei.pde` | Pinselstrich und Papierstruktur |
| `Farben.pde` | Paletten |
| `Druck.pde` | Formate, Rendern, PNG-Export |
