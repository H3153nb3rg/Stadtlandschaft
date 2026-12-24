/**
 * STADTLANDSCHAFT
 * Generative, gemalt wirkende Häuserlandschaften für den Druck.
 * Für Processing 4 (Java-Modus), keine Zusatzbibliotheken nötig.
 *
 * Tasten
 *   Leertaste  neues Bild              Z  vorheriges Bild
 *   1 / 2      Stil: Altstadt / Hügeldorf
 *   P          nächste Farbpalette
 *   S          Druckdatei speichern (Ordner "druck", Auflösung siehe unten)
 *   V          kleine Vorschau speichern
 *   H          Tastenhilfe ein/aus
 *
 * Das Bild ist nur durch SAMEN, STIL, PALETTE und das Papierformat bestimmt.
 * Alle vier stehen im Dateinamen, jedes Bild lässt sich also wiederholen.
 */

// ---------- Druck ----------
String FORMAT      = "A3";   // A5 A4 A3 A2 A1, 30x40, 40x50, 50x70 (cm)
boolean QUER       = false;  // true = Querformat
int    DPI         = 300;
float  RAND_MM     = 0;      // weisser Rand rundum (Passepartout-Wirkung)
float  BESCHNITT_MM = 0;     // für Druckereien meist 3; nur ohne Rand sinnvoll

// ---------- Startbild ----------
int SAMEN   = 4515;
int STIL    = 1;             // 1 = Altstadt, 2 = Hügeldorf
int PALETTE = 0;             // 0 Fiesta, 1 Sonne, 2 Nacht, 3 Pastell

// ---------- Regler (1.0 = Vorgabe des Stils) ----------
float HAUSGROESSE = 1.0;     // kleiner = mehr und kleinere Häuser
float SCHIEFE     = 1.0;     // wie krumm die Häuser stehen
float PINSEL      = 1.0;     // Stärke von Pinselstrich und Farbflecken
float PAPIER      = 1.0;     // Stärke der Papierstruktur

Szene szene;
PImage vorschau;
boolean hilfe = true;
boolean neuBauen = true;
volatile boolean speichert = false;
ArrayList<Integer> verlauf = new ArrayList<Integer>();

void settings() {
  float[] mm = papierMM();
  float s = min(displayWidth * 0.85 / mm[0], displayHeight * 0.82 / mm[1]);
  size(round(mm[0] * s), round(mm[1] * s));
}

void setup() {
  frameRate(20);
}

void draw() {
  if (neuBauen) {
    neuBauen = false;
    szene = new Szene(SAMEN, STIL, PALETTE);
    vorschau = new PImage(rendern(szene, width, height));
  }
  image(vorschau, 0, 0);
  if (hilfe) zeigeHilfe();
  surface.setTitle((speichert ? "Speichert Druckdatei ...  " : "") + "Stadtlandschaft  " + kennung());
}

void zeigeHilfe() {
  String t = "Leertaste  neues Bild     Z  zurück\n"
    + "1 / 2  Stil     P  Palette: " + PALETTEN[PALETTE].name + "\n"
    + "S  Druckdatei " + FORMAT + ", " + DPI + " dpi     V  Vorschau\n"
    + "H  Hilfe ausblenden";
  noStroke();
  fill(20, 20, 30, 215);
  rect(12, 12, 330, 92, 6);
  fill(255);
  textSize(13);
  textLeading(19);
  textAlign(LEFT, TOP);
  text(t, 24, 21);
}

void keyPressed() {
  if (key == ' ') {
    verlauf.add(SAMEN);
    SAMEN = (int) (Math.random() * 1000000);  // unabhängig von randomSeed()
    neuBauen = true;
  } else if ((key == 'z' || key == 'Z') && verlauf.size() > 0) {
    SAMEN = verlauf.remove(verlauf.size() - 1);
    neuBauen = true;
  } else if (key == '1' || key == '2') {
    STIL = key - '0';
    neuBauen = true;
  } else if (key == 'p' || key == 'P') {
    PALETTE = (PALETTE + 1) % PALETTEN.length;
    neuBauen = true;
  } else if (key == 'h' || key == 'H') {
    hilfe = !hilfe;
  } else if (key == 'v' || key == 'V') {
    vorschau.save(sketchPath("druck/vorschau_" + kennung() + ".png"));
  } else if ((key == 's' || key == 'S') && !speichert && !neuBauen) {
    speichert = true;
    thread("druckSpeichern");
  }
}
