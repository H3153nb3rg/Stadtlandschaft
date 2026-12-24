// Papierformate, Rendern in beliebiger Auflösung, PNG mit eingetragener dpi-Zahl

import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.awt.image.DataBufferInt;
import javax.imageio.IIOImage;
import javax.imageio.ImageIO;
import javax.imageio.ImageTypeSpecifier;
import javax.imageio.ImageWriteParam;
import javax.imageio.ImageWriter;
import javax.imageio.metadata.IIOMetadata;
import javax.imageio.metadata.IIOMetadataNode;
import javax.imageio.stream.ImageOutputStream;

// Endgrösse der Datei in mm, inklusive Beschnitt
float[] papierMM() {
  float b = 297, h = 420;
  if (FORMAT.equals("A5")) { b = 148; h = 210; }
  else if (FORMAT.equals("A4")) { b = 210; h = 297; }
  else if (FORMAT.equals("A3")) { b = 297; h = 420; }
  else if (FORMAT.equals("A2")) { b = 420; h = 594; }
  else if (FORMAT.equals("A1")) { b = 594; h = 841; }
  else if (FORMAT.indexOf('x') > 0) {
    String[] t = split(FORMAT, 'x');
    b = parseFloat(t[0]) * 10;
    h = parseFloat(t[1]) * 10;
  } else println("Unbekanntes Format " + FORMAT + ", nehme A3");
  b += 2 * BESCHNITT_MM;
  h += 2 * BESCHNITT_MM;
  return QUER ? new float[] { h, b } : new float[] { b, h };
}

String kennung() {
  return "s" + SAMEN + "_stil" + STIL + "_" + PALETTEN[PALETTE].name + "_" + FORMAT + (QUER ? "quer" : "");
}

// läuft über thread(), damit das Fenster bedienbar bleibt
void druckSpeichern() {
  try {
    Szene sz = szene;
    String name = "druck/stadt_" + kennung() + "_" + DPI + "dpi.png";
    float[] mm = papierMM();
    int t0 = millis();
    BufferedImage bild = rendern(sz, round(mm[0] / 25.4 * DPI), round(mm[1] / 25.4 * DPI));
    File ziel = new File(sketchPath(name));
    ziel.getParentFile().mkdirs();
    pngSchreiben(bild, ziel, DPI);
    println("Gespeichert: " + ziel + "  (" + bild.getWidth() + " x " + bild.getHeight()
      + " px, " + (millis() - t0) / 1000 + " s)");
  }
  catch (OutOfMemoryError e) {
    println("Zu wenig Speicher: Datei > Einstellungen > maximalen Speicher erhöhen, oder DPI senken.");
  }
  catch (Exception e) {
    println("Speichern fehlgeschlagen: " + e);
  }
  speichert = false;
}

// Zeichnet die Szene in waagrechten Streifen, einen je Prozessorkern.
BufferedImage rendern(final Szene sz, final int pw, final int ph) {
  final BufferedImage bild = new BufferedImage(pw, ph, BufferedImage.TYPE_INT_RGB);
  final int[] px = ((DataBufferInt) bild.getRaster().getDataBuffer()).getData();
  java.util.Arrays.fill(px, 0xFFFFFF);
  final int rand = round(RAND_MM / papierMM()[0] * pw);
  final int bw = pw - 2 * rand, bh = ph - 2 * rand;
  final float s = bw / sz.B;
  int n = constrain(Runtime.getRuntime().availableProcessors(), 1, 8);
  Thread[] faeden = new Thread[n];
  for (int i = 0; i < n; i++) {
    final int y0 = (int) ((long) bh * i / n), y1 = (int) ((long) bh * (i + 1) / n);
    faeden[i] = new Thread() {
      public void run() {
        if (y1 <= y0) return;
        BufferedImage teil = bild.getSubimage(rand, rand + y0, bw, y1 - y0);
        Graphics2D g = teil.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_STROKE_CONTROL, RenderingHints.VALUE_STROKE_PURE);
        g.translate(0, -y0);
        g.scale(s, s);
        for (Auftrag a : sz.auftraege) {
          g.setPaint(a.farbe);
          g.fill(a.form);
        }
        g.dispose();
        papierstruktur(px, pw, rand, y0, y1, bw, s, sz.stil);
      }
    };
    faeden[i].start();
  }
  try {
    for (Thread f : faeden) f.join();
  }
  catch (InterruptedException e) {
    println("Rendern abgebrochen");
  }
  return bild;
}

void pngSchreiben(BufferedImage bild, File ziel, int dpi) throws IOException {
  ImageWriter w = ImageIO.getImageWritersByFormatName("png").next();
  ImageWriteParam p = w.getDefaultWriteParam();
  IIOMetadata m = w.getDefaultImageMetadata(ImageTypeSpecifier.createFromRenderedImage(bild), p);
  String proMeter = str(round(dpi / 0.0254));
  IIOMetadataNode phys = new IIOMetadataNode("pHYs");
  phys.setAttribute("pixelsPerUnitXAxis", proMeter);
  phys.setAttribute("pixelsPerUnitYAxis", proMeter);
  phys.setAttribute("unitSpecifier", "meter");
  IIOMetadataNode wurzel = new IIOMetadataNode("javax_imageio_png_1.0");
  wurzel.appendChild(phys);
  m.mergeTree("javax_imageio_png_1.0", wurzel);
  ziel.delete();
  ImageOutputStream aus = ImageIO.createImageOutputStream(ziel);
  try {
    w.setOutput(aus);
    w.write(null, new IIOImage(bild, null, m), p);
  }
  finally {
    aus.close();
    w.dispose();
  }
}
