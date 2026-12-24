// Der "Pinsel": berechnet jeden Bildpunkt aus seiner Lage auf dem Papier, nicht aus
// der Auflösung. Vorschau und Druck zeigen darum dasselbe Bild, der Druck nur feiner.

import java.awt.Paint;
import java.awt.PaintContext;
import java.awt.Rectangle;
import java.awt.Shape;
import java.awt.geom.AffineTransform;
import java.awt.geom.Rectangle2D;
import java.awt.image.ColorModel;
import java.awt.image.Raster;
import java.awt.image.WritableRaster;

class Auftrag {
  Shape form;
  Paint farbe;
  Auftrag(Shape form, Paint farbe) {
    this.form = form;
    this.farbe = farbe;
  }
}

// Schnelles Werterauschen, 0..1, ohne gemeinsamen Zustand (mehrere Threads!)
float gitter(int x, int y) {
  int h = x * 374761393 + y * 668265263;
  h = (h ^ (h >>> 13)) * 1274126177;
  return ((h ^ (h >>> 16)) & 0xFFFF) / 65535.0;
}

float rausch(float x, float y) {
  int xi = (int) Math.floor(x), yi = (int) Math.floor(y);
  float fx = x - xi, fy = y - yi;
  fx = fx * fx * (3 - 2 * fx);
  fy = fy * fy * (3 - 2 * fy);
  float a = gitter(xi, yi), b = gitter(xi + 1, yi);
  float c = gitter(xi, yi + 1), d = gitter(xi + 1, yi + 1);
  float o = a + (b - a) * fx, u = c + (d - c) * fx;
  return o + (u - o) * fy;
}

// blendet Strukturen aus, die feiner als ein Bildpunkt wären
float sichtbar(float periode, float s) {
  return constrain((periode * s - 1) / 2, 0, 1);
}

class Pinsel implements Paint {
  int a, b;                   // Farbverlauf von a nach b
  float da = 1, db = 1;       // Deckkraft an beiden Enden
  float x0, y0, x1, y1;       // Achse des Verlaufs
  float fleck = 0, strich = 0;
  float winkel = HALF_PI;     // Richtung der Pinselstriche
  float ort = random(1000);   // eigener Rauschausschnitt je Fläche

  Pinsel(int a, int b, float x0, float y0, float x1, float y1) {
    this.a = a;
    this.b = b;
    this.x0 = x0;
    this.y0 = y0;
    this.x1 = x1;
    this.y1 = y1;
  }
  Pinsel(int a) {
    this(a, a, 0, 0, 0, 1);
  }
  Pinsel deckkraft(float da, float db) {
    this.da = da;
    this.db = db;
    return this;
  }
  Pinsel malen(float fleck, float strich, float winkel) {
    this.fleck = fleck * PINSEL;
    this.strich = strich * PINSEL;
    this.winkel = winkel;
    return this;
  }
  public int getTransparency() {
    return java.awt.Transparency.TRANSLUCENT;
  }
  public PaintContext createContext(ColorModel cm, Rectangle r, Rectangle2D u, AffineTransform t, RenderingHints h) {
    return new Farbauftrag(this, t);
  }
}

class Farbauftrag implements PaintContext {
  Pinsel p;
  float s, tx, ty;
  WritableRaster raster;
  Farbauftrag(Pinsel p, AffineTransform t) {
    this.p = p;
    s = (float) t.getScaleX();
    tx = (float) t.getTranslateX();
    ty = (float) t.getTranslateY();
  }
  public void dispose() {
  }
  public ColorModel getColorModel() {
    return ColorModel.getRGBdefault();
  }
  public Raster getRaster(int px, int py, int w, int h) {
    if (raster == null || raster.getWidth() < w || raster.getHeight() < h)
      raster = getColorModel().createCompatibleWritableRaster(max(w, 64), max(h, 64));
    int breite = raster.getWidth();
    int[] z = ((DataBufferInt) raster.getDataBuffer()).getData();
    float gx = p.x1 - p.x0, gy = p.y1 - p.y0;
    float l2 = max(gx * gx + gy * gy, 0.0001);
    gx /= l2;
    gy /= l2;
    float co = cos(p.winkel), si = sin(p.winkel);
    int ar = (p.a >> 16) & 255, ag = (p.a >> 8) & 255, ab = p.a & 255;
    int br = (p.b >> 16) & 255, bg = (p.b >> 8) & 255, bb = p.b & 255;
    boolean gemalt = p.fleck > 0 || p.strich > 0;
    float fein = 0.8 * sichtbar(1.8, s), haar = 0.55 * sichtbar(0.7, s);
    for (int j = 0; j < h; j++) {
      float y = (py + j + 0.5 - ty) / s;
      for (int i = 0; i < w; i++) {
        float x = (px + i + 0.5 - tx) / s;
        float t = (x - p.x0) * gx + (y - p.y0) * gy;
        float m = 1;
        if (gemalt) {
          float u = x * co + y * si + p.ort * 7, v = y * co - x * si + p.ort * 3;
          float wolke = rausch(x / 85 + p.ort, y / 85) * 0.65 + rausch(x / 32, y / 32 + p.ort) * 0.35 - 0.5;
          float zug = rausch(u / 95, v / 7) - 0.5;
          t += wolke * 0.9 + zug * 0.28;
          float borsten = zug;
          if (fein > 0) borsten += fein * (rausch(u / 48, v / 1.8) - 0.5);
          if (haar > 0) borsten += haar * (rausch(u / 26, v / 0.7) - 0.5);
          m += p.fleck * 2 * (rausch(x / 46 + 9, y / 46 + p.ort) - 0.5) + p.strich * 2 * borsten;
        }
        t = t < 0 ? 0 : t > 1 ? 1 : t;
        if (gemalt) t = t * t * (3 - 2 * t);
        int al = (int) ((p.da + (p.db - p.da) * t) * 255 + 0.5);
        z[j * breite + i] = al << 24
          | kanal((ar + (br - ar) * t) * m) << 16
          | kanal((ag + (bg - ag) * t) * m) << 8
          | kanal((ab + (bb - ab) * t) * m);
      }
    }
    return raster;
  }
}

// Geprägtes Aquarellpapier (Stil 1) oder feine Leinwand (Stil 2), von links oben beleuchtet
float papierhoehe(float x, float y, int stil, float s) {
  if (stil == 1)
    return rausch(x / 5.5, y / 5.5) + 0.55 * rausch(x / 2.6 + 40, y / 2.6) + 0.3 * sichtbar(1.1, s) * rausch(x / 1.1, y / 1.1 + 70);
  return 0.35 * rausch(x / 14, y / 1.5) + 0.35 * rausch(x / 1.5, y / 14) + 0.3 * rausch(x / 3, y / 3);
}

void papierstruktur(int[] px, int pw, int rand, int y0, int y1, int bw, float s, int stil) {
  float kraft = PAPIER * (stil == 1 ? 0.115 : 0.06) * sichtbar(stil == 1 ? 4 : 3, s);
  if (kraft <= 0) return;
  float d = stil == 1 ? 1.1 : 0.6;
  for (int j = y0; j < y1; j++) {
    int k = (rand + j) * pw + rand;
    float y = j / s;
    for (int i = 0; i < bw; i++, k++) {
      float x = i / s;
      float m = 1 + kraft * (papierhoehe(x + d, y + d, stil, s) - papierhoehe(x - d, y - d, stil, s));
      int c = px[k];
      px[k] = kanal(((c >> 16) & 255) * m + (m - 1) * 25) << 16
        | kanal(((c >> 8) & 255) * m + (m - 1) * 25) << 8
        | kanal((c & 255) * m + (m - 1) * 25);
    }
  }
}
