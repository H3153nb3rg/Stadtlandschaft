// Ein Haus: Zufallsmasse im Konstruktor, daraus baut form() die Flächen.

final int BLOCK = 0, AUFSICHT = 1, GIEBEL = 2, PULT = 3;

class Haus {
  int nr;
  int typ;
  boolean gespiegelt, klein;
  float x, y, b;          // linke Kante, Oberkante, Breite der Front
  float t, dy;            // Breite der Seitenwand, Neigung ihrer Oberkante
  float giebel;           // Höhe von Giebel oder Pultschräge
  float boden = 5000;     // Unterkante; wird auf den sichtbaren Teil gekürzt
  float tiefe;            // Malreihenfolge, klein = weit hinten
  float lipp;             // Höhe des Dachrands
  float[] k = new float[6];
  int farbe, farbe2, seitenfarbe, dachfarbe;
  int sicht = 0;          // sichtbare Rasterzellen

  float[] front, seite, dach;

  Haus(float x, float y, float b, int typ, Szene s) {
    this.x = x;
    this.y = y;
    this.b = b;
    this.typ = typ;
    boolean dorf = s.stil == 2;
    gespiegelt = random(1) < (dorf ? 0.5 : 0.35);
    t = random(1) < (dorf ? 0.85 : 0.68) ? b * random(0.18, dorf ? 0.55 : 0.42) : 0;
    dy = t * random(-0.1, dorf ? 0.5 : 0.22);
    giebel = b * random(0.25, 0.55);
    lipp = dorf ? 0 : random(9, 22);
    if (typ == AUFSICHT) {
      t = max(t, b * 0.2);
      dy = -t * random(0.35, 0.8);
    }
    if (typ == GIEBEL) {
      t = b * random(0.75, 1.3);
      this.b = b * 0.72;
      dy = -this.b * random(0, 0.12);
      giebel = this.b * random(0.55, 0.95);
    }
    for (int i = 0; i < k.length; i++) k[i] = random(-1, 1) * s.schiefe;
  }

  float spiegel(float px) {
    return gespiegelt ? 2 * x + b + t - px : px;
  }

  float[] eck(float... p) {
    for (int i = 0; i < p.length; i += 2) p[i] = spiegel(p[i]);
    return p;
  }

  void form() {
    float l = x, r = x + b, a = r + t;
    float yl = y + k[0], yr = y + k[1];
    float u = boden;
    float schr = k[4] * 0.8;  // Wände laufen nach unten leicht auseinander
    dach = null;
    seite = null;
    if (typ == GIEBEL) {
      float gx = l + b * 0.5 + k[2] * 1.5, ye = y + giebel;
      front = eck(l, ye + k[0], gx, y, r, ye + k[1], r + schr, u, l - schr, u);
      dach = eck(gx, y, gx + t, y + dy, a, ye + k[1] + dy, r, ye + k[1]);
      seite = eck(r, ye + k[1], a, ye + k[1] + dy, a + schr, u, r + schr, u);
    } else {
      if (typ == PULT) yl += giebel;
      front = eck(l, yl, r, yr, r + schr, u, l - schr, u);
      if (t > 0) seite = eck(r, yr, a, yr + dy, a + schr, u, r + schr, u);
      if (typ == AUFSICHT) dach = eck(l, yl, l + t, yl + dy, a, yr + dy, r, yr);
    }
  }

  float linksAussen() {
    return x;
  }
  float rechtsAussen() {
    return x + b + t;
  }

  boolean trifft(float px, float py) {
    return imVieleck(front, px, py) || imVieleck(seite, px, py) || imVieleck(dach, px, py);
  }
}

boolean imVieleck(float[] p, float x, float y) {
  if (p == null) return false;
  boolean drin = false;
  for (int i = 0, j = p.length - 2; i < p.length; j = i, i += 2) {
    if ((p[i + 1] > y) != (p[j + 1] > y)
      && x < (p[j] - p[i]) * (y - p[i + 1]) / (p[j + 1] - p[i + 1]) + p[i]) drin = !drin;
  }
  return drin;
}

// Viereck, in dem Fenster und Türen mit Anteilen 0..1 gezeichnet werden
class Rahmen {
  float[] e;
  Rahmen(float... e) {
    this.e = e;
  }
  float px(float u, float v) {
    return lerp(lerp(e[0], e[2], u), lerp(e[6], e[4], u), v);
  }
  float py(float u, float v) {
    return lerp(lerp(e[1], e[3], u), lerp(e[7], e[5], u), v);
  }
  float[] weg(float... uv) {
    float[] p = new float[uv.length];
    for (int i = 0; i < uv.length; i += 2) {
      p[i] = px(uv[i], uv[i + 1]);
      p[i + 1] = py(uv[i], uv[i + 1]);
    }
    return p;
  }
  // Rechteck, wahlweise mit Rundbogen oder Spitzbogen; bogen = Anteil der Höhe
  float[] feld(float u0, float v0, float u1, float v1, int art, float bogen) {
    if (art == 0) return weg(u0, v0, u1, v0, u1, v1, u0, v1);
    int n = 14;
    float[] uv = new float[(n + 1) * 2 + 4];
    for (int i = 0; i <= n; i++) {
      float q = i / (float) n;
      float h = art == 1 ? sin(PI * q) : 1 - pow(abs(2 * q - 1), 1.6);
      float uu = art == 1 ? 0.5 - 0.5 * cos(PI * q) : q;
      uv[i * 2] = lerp(u0, u1, uu);
      uv[i * 2 + 1] = v0 + bogen * (1 - h);
    }
    uv[n * 2 + 2] = u1;
    uv[n * 2 + 3] = v1;
    uv[n * 2 + 4] = u0;
    uv[n * 2 + 5] = v1;
    return weg(uv);
  }
}
