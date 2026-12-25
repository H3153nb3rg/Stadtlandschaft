/**
 * STADTLANDSCHAFT
 * Generative cityscapes with a painted look, made for printing.
 * For Processing 4 (Java mode), no extra libraries needed.
 *
 * Keys
 *   Space      new image               Z  previous image
 *   1 / 2      style: old town / hill village
 *   P          next color palette
 *   S          save print file (folder "prints", resolution see below)
 *   V          save small preview
 *   H          toggle key help
 *
 * An image is defined by SEED, STYLE, PALETTE, the paper format and the
 * tuning values below. The first four are part of the file name.
 */

// ---------- Print ----------
String  FORMAT     = "A3";    // A5 A4 A3 A2 A1, 30x40, 40x50, 50x70 (cm)
boolean LANDSCAPE  = false;   // true = landscape orientation
int     DPI        = 300;
float   MARGIN_MM  = 0;       // white margin all around (passe-partout look)
float   BLEED_MM   = 0;       // print shops usually want 3; only useful without a margin

// ---------- Initial image ----------
int     SEED       = 4515;
int     STYLE      = 1;       // 1 = old town, 2 = hill village
int     PALETTE    = 0;       // 0 Fiesta, 1 Sun, 2 Night, 3 Pastel

// ---------- Tuning (1.0 = style default) ----------
float   HOUSE_SIZE = 1.0;     // smaller = more and smaller houses
float   SLANT      = 1.0;     // how crooked the houses are
float   BRUSH      = 1.0;     // strength of brush strokes and color blotches
float   PAPER      = 1.0;     // strength of the paper texture

Scene scene;
PImage preview;
boolean showHelp = true;
boolean needsRebuild = true;
volatile boolean saving = false;
ArrayList<Integer> history = new ArrayList<Integer>();

void settings() {
  float[] mm = paperMM();
  float s = min(displayWidth * 0.85 / mm[0], displayHeight * 0.82 / mm[1]);
  size(round(mm[0] * s), round(mm[1] * s));
}

void setup() {
  frameRate(20);
}

void draw() {
  if (needsRebuild) {
    needsRebuild = false;
    scene = new Scene(SEED, STYLE, PALETTE);
    preview = new PImage(renderScene(scene, width, height));
  }
  image(preview, 0, 0);
  if (showHelp) drawHelp();
  surface.setTitle((saving ? "Saving print file ...  " : "") + "Stadtlandschaft  " + imageId());
}

void drawHelp() {
  String t = "Space  new image     Z  back\n"
    + "1 / 2  style     P  palette: " + PALETTES[PALETTE].name + "\n"
    + "S  print file " + FORMAT + ", " + DPI + " dpi     V  preview\n"
    + "H  hide help";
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
    history.add(SEED);
    SEED = (int) (Math.random() * 1000000);  // independent of randomSeed()
    needsRebuild = true;
  } else if ((key == 'z' || key == 'Z') && history.size() > 0) {
    SEED = history.remove(history.size() - 1);
    needsRebuild = true;
  } else if (key == '1' || key == '2') {
    STYLE = key - '0';
    needsRebuild = true;
  } else if (key == 'p' || key == 'P') {
    PALETTE = (PALETTE + 1) % PALETTES.length;
    needsRebuild = true;
  } else if (key == 'h' || key == 'H') {
    showHelp = !showHelp;
  } else if (key == 'v' || key == 'V') {
    preview.save(sketchPath("prints/preview_" + imageId() + ".png"));
  } else if ((key == 's' || key == 'S') && !saving && !needsRebuild) {
    saving = true;
    thread("savePrint");
  }
}
