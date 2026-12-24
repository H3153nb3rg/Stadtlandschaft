// Anordnung der Häuser und alle Malaufträge, von hinten nach vorn.
// Masseinheit: Das Bild ist im Hochformat 1000 Einheiten breit.

import java.awt.BasicStroke;
import java.awt.geom.Area;
import java.awt.geom.Path2D;

class Szene {
  final int stil;
  final Palette pal;
  final boolean dorf;
  final float B, H, schiefe;
  ArrayList<Auftrag> auftraege = new ArrayList<Auftrag>();
  ArrayList<Haus> haeuser = new ArrayList<Haus>();
  Area bemalt = new Area();       // nur mit Himmel nötig: dort fällt kein Schatten hin

  final float Z = 4;              // Rasterweite für die Frage "was verdeckt was?"
  int rb, rh;
  int[] raster;
  ArrayList<float[]> belegt = new ArrayList<float[]>();

  Szene(int samen, int stil, int palette) {
    randomSeed(samen);
    this.stil = stil;
    pal = PALETTEN[palette];
    dorf = stil == 2;
    float[] mm = papierMM();
    float bw = mm[0] - 2 * RAND_MM, bh = mm[1] - 2 * RAND_MM;
    float s = 1000 / min(bw, bh);
    B = bw * s;
    H = bh * s;
    schiefe = SCHIEFE * (dorf ? 7 : 1.2);
    himmel();
    anordnen();
    faerben();
    hinterhof();
    for (Haus h : haeuser) malen(h);
  }

  // ---------- Anordnung ----------

  void anordnen() {
    float g = HAUSGROESSE;
    float reihe = (dorf ? 178 : 158) * g;
    float y = dorf ? H * random(0.07, 0.11) : -reihe * 1.25;
    for (int r = 0; y < H + reihe * 0.35; r++, y += reihe * random(0.88, 1.12)) {
      float x = -random(160) * g;
      while (x < B) {
        float b = (dorf ? random(125, 230) : random(96, 176)) * g;
        float oben = y + random(-0.5, 0.45) * reihe;
        if (random(1) < 0.2) oben -= reihe * random(0.4, 0.9);     // einzelne Türme
        if (dorf) oben = max(oben, 18);
        Haus h = new Haus(x, oben, b, typ(), this);
        h.tiefe = y + random(-0.2, 0.2) * reihe;
        haeuser.add(h);
        if (!dorf && random(1) < 0.24) {                              // kleiner Dachaufbau
          Haus a = new Haus(x + b * random(0, 0.5), oben - random(28, 62) * g, b * random(0.3, 0.45), BLOCK, this);
          a.klein = true;
          a.lipp *= 0.55;
          a.tiefe = h.tiefe - 0.01;
          haeuser.add(a);
        }
        x += (h.b + h.t) * random(0.78, 1.02);
      }
    }
    java.util.Collections.sort(haeuser, new java.util.Comparator<Haus>() {
      public int compare(Haus a, Haus b) {
        return Float.compare(a.tiefe, b.tiefe);
      }
    }
    );
    rasterBauen();
    // fast ganz verdeckte Häuser ergeben nur unruhige Splitter
    for (int i = haeuser.size() - 1; i >= 0; i--) {
      Haus h = haeuser.get(i);
      if (h.sicht * Z * Z < (h.klein ? 900 : 4200) * g * g) haeuser.remove(i);
    }
    float[] unten = rasterBauen();
    for (Haus h : haeuser) {
      h.boden = max(unten[h.nr] + 30, h.y + h.giebel + 40);
      h.form();
    }
  }

  int typ() {
    float w = random(1);
    if (!dorf) return w < 0.88 ? BLOCK : AUFSICHT;
    return w < 0.30 ? BLOCK : w < 0.58 ? AUFSICHT : w < 0.82 ? GIEBEL : PULT;
  }

  // Trägt je Zelle das vorderste Haus ein; liefert die sichtbare Unterkante je Haus
  float[] rasterBauen() {
    rb = ceil(B / Z);
    rh = ceil(H / Z);
    raster = new int[rb * rh];
    java.util.Arrays.fill(raster, -1);
    for (int n = 0; n < haeuser.size(); n++) {
      Haus h = haeuser.get(n);
      h.nr = n;
      h.sicht = 0;
      h.form();
      int i0 = max(0, (int) ((h.linksAussen() - 20) / Z)), i1 = min(rb - 1, (int) ((h.rechtsAussen() + 20) / Z));
      int j0 = max(0, (int) ((h.y - 200) / Z));
      for (int j = j0; j < rh; j++) for (int i = i0; i <= i1; i++)
        if (h.trifft((i + 0.5) * Z, (j + 0.5) * Z)) raster[j * rb + i] = n;
    }
    float[] unten = new float[haeuser.size()];
    for (int j = 0; j < rh; j++) for (int i = 0; i < rb; i++) {
      int n = raster[j * rb + i];
      if (n < 0) continue;
      haeuser.get(n).sicht++;
      unten[n] = (j + 1) * Z;
    }
    return unten;
  }

  int werIst(float x, float y) {
    int i = (int) Math.floor(x / Z), j = (int) Math.floor(y / Z);
    return i < 0 || j < 0 || i >= rb || j >= rh ? -2 : raster[j * rb + i];
  }

  // Liegt das Rechteck ganz auf dem sichtbaren Teil der Wandfläche?
  boolean frei(Haus h, float[] wand, float x0, float y0, float x1, float y1) {
    for (int j = 0; j <= 8; j++) for (int i = 0; i <= 5; i++) {
      float x = lerp(x0, x1, i / 5.0), y = lerp(y0, y1, j / 8.0);
      if (!imVieleck(wand, x, y)) return false;
      int n = werIst(x, y);
      if (n != h.nr && n != -2) return false;
    }
    for (float[] r : belegt)
      if (x0 < r[2] && x1 > r[0] && y0 < r[3] && y1 > r[1]) return false;
    return true;
  }

  // Nachbarn sollen sich in der Farbe klar unterscheiden
  void faerben() {
    for (Haus h : haeuser) {
      int[] beste = null;
      float bestwert = -1;
      for (int v = 0; v < 7; v++) {
        int[] f = pal.haus[(int) random(pal.haus.length)];
        float wert = 400;
        for (Haus o : haeuser) {
          if (o == h) break;
          boolean nah = o.linksAussen() < h.rechtsAussen() + 30 && o.rechtsAussen() > h.linksAussen() - 30
            && abs(o.y - h.y) < 330 * HAUSGROESSE;
          if (nah) wert = min(wert, farbabstand(o.farbe, f[0]));
        }
        wert = min(wert, 110) + random(30);
        if (wert > bestwert) {
          bestwert = wert;
          beste = f;
        }
      }
      float hell = random(-0.10, 0.10);
      h.farbe = hell > 0 ? heller(beste[0], hell) : dunkler(beste[0], -hell);
      h.farbe2 = beste[1];
      int[] gast = pal.haus[(int) random(pal.haus.length)];   // manchmal läuft eine verwandte Farbe hinein
      if (random(1) < 0.5 && farbabstand(gast[0], beste[1]) < 95) h.farbe2 = gast[0];
      boolean rechts = !h.gespiegelt;
      h.seitenfarbe = random(1) < 0.8 ? dunkler(beste[1], rechts ? random(0.38, 0.66) : random(0.18, 0.42))
        : dunkler(eine(pal.haus[(int) random(pal.haus.length)]), rechts ? 0.4 : 0.15);
      h.dachfarbe = h.typ == GIEBEL ? dunkler(eine(pal.haus[(int) random(pal.haus.length)]), 0.22)
        : random(1) < 0.7 ? heller(beste[0], 0.25) : dunkler(beste[1], 0.3);
    }
  }

  // ---------- Malen ----------

  // Vieleck mit leicht zittriger Hand; gleiche Ecken bleiben deckungsgleich
  Path2D weg(float[] p) {
    Path2D w = new Path2D.Float();
    float amp = dorf ? 1.5 : 0.8;
    for (int i = 0; i < p.length; i += 2) {
      int j = (i + 2) % p.length;
      int n = max(1, (int) (dist(p[i], p[i + 1], p[j], p[j + 1]) / 14));
      for (int q = 0; q < n; q++) {
        float x = lerp(p[i], p[j], q / (float) n), y = lerp(p[i + 1], p[j + 1], q / (float) n);
        float wx = x + (rausch(x / 38, y / 38) - 0.5) * 2 * amp;
        float wy = y + (rausch(x / 38 + 50, y / 38) - 0.5) * 2 * amp;
        if (i == 0 && q == 0) w.moveTo(wx, wy);
        else w.lineTo(wx, wy);
      }
    }
    w.closePath();
    return w;
  }

  void fuelle(Shape s, Paint f) {
    auftraege.add(new Auftrag(s, f));
  }

  void fuelle(float[] p, Paint f) {
    fuelle(weg(p), f);
  }

  void linie(Shape s, int farbe, float dicke, float deck) {
    BasicStroke st = new BasicStroke(dicke, BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND);
    fuelle(st.createStrokedShape(s), new Pinsel(farbe).deckkraft(deck, deck));
  }

  void linie(int farbe, float dicke, float deck, float... p) {
    Path2D w = new Path2D.Float();
    w.moveTo(p[0], p[1]);
    for (int i = 2; i < p.length; i += 2) w.lineTo(p[i], p[i + 1]);
    linie(w, farbe, dicke, deck);
  }

  // Dunkle Gasse unter der Dachlinie, damit zwischen schiefen Wänden kein Himmel durchblitzt
  void hinterhof() {
    int[] oben = new int[rb];
    for (int i = 0; i < rb; i++)
      while (oben[i] < rh && raster[oben[i] * rb + i] < 0) oben[i]++;
    Path2D w = new Path2D.Float();
    w.moveTo(-5, H + 5);
    for (int i = 0; i < rb; i++) {
      float y = (max(oben[i], max(oben[max(i - 1, 0)], oben[min(i + 1, rb - 1)])) + 3) * Z;
      w.lineTo(i == 0 ? -5 : i * Z, y);
      w.lineTo(i == rb - 1 ? B + 5 : (i + 1) * Z, y);
    }
    w.lineTo(B + 5, H + 5);
    w.closePath();
    fuelle(w, new Pinsel(#241A30));
  }

  void himmel() {
    if (!dorf) {
      fuelle(new Rectangle2D.Float(-5, -5, B + 10, H + 10), new Pinsel(#241A30));
      return;
    }
    float unten = H * 0.32;
    fuelle(new Rectangle2D.Float(-5, -5, B + 10, H + 10),
      new Pinsel(pal.himmelOben, pal.himmelUnten, 0, -unten * 0.1, B * 0.12, unten).malen(0.05, 0.02, 0.35));
  }

  void malen(Haus h) {
    belegt.clear();
    schatten(h);
    wand(h, h.seite, h.seitenfarbe, dunkler(h.seitenfarbe, 0.3), true);
    if (h.dach != null) {
      fuelle(h.dach, new Pinsel(h.dachfarbe, dunkler(h.dachfarbe, 0.28), h.dach[0], h.dach[1], h.dach[4], h.dach[5])
        .malen(0.05, 0.07, 0.1));
      kante(h.dach);
    }
    wand(h, h.front, h.farbe, h.farbe2, false);
    if (h.lipp > 0) dachrand(h);
    fensterSetzen(h);
    if (dorf && random(1) < 0.4) mauerwerk(h);
    if (random(1) < (dorf ? 0.05 : 0.34)) mast(h);
  }

  void schatten(Haus h) {
    float l = h.linksAussen(), r = h.rechtsAussen(), u = h.boden;
    float weit = random(45, 95) * (h.klein ? 0.4 : 1);
    float oben = h.gespiegelt || h.seite == null ? h.front[1] : h.seite[3];
    if (h.typ == GIEBEL || h.typ == PULT) oben = h.y + h.giebel;
    // Schlagschatten nach rechts, mit schräger Oberkante
    schattenfleck(new float[] { r - 6, oben + 4, r + weit, oben + weit * 1.1, r + weit, u, r - 6, u },
      new Pinsel(#120C24, #120C24, r, 0, r + weit, 0).deckkraft(0.62, 0.05));
    // weiches Dunkel rings um das Haus löst es vom Hintergrund
    schattenfleck(new float[] { l, h.y - 60, r, h.y - 60, r, h.y + h.giebel, l, h.y + h.giebel },
      new Pinsel(#120C24, #120C24, 0, h.y + 6, 0, h.y - 60).deckkraft(0.34, 0));
    schattenfleck(new float[] { l - 26, h.y + 10, l + 8, h.y + 10, l + 8, u, l - 26, u },
      new Pinsel(#120C24, #120C24, l, 0, l - 26, 0).deckkraft(0.30, 0));
    if (dorf) {
      bemalt.add(flaeche(h.front));
      if (h.seite != null) bemalt.add(flaeche(h.seite));
      if (h.dach != null) bemalt.add(flaeche(h.dach));
    }
  }

  Area flaeche(float[] p) {
    Path2D w = new Path2D.Float();
    w.moveTo(p[0], p[1]);
    for (int i = 2; i < p.length; i += 2) w.lineTo(p[i], p[i + 1]);
    w.closePath();
    return new Area(w);
  }

  void schattenfleck(float[] p, Paint f) {
    if (!dorf) {
      fuelle(p, f);
      return;
    }
    Area a = flaeche(p);
    a.intersect(bemalt);
    if (!a.isEmpty()) fuelle(a, f);
  }

  void wand(Haus h, float[] p, int c1, int c2, boolean seite) {
    if (p == null) return;
    float l = p[0], r = p[0], o = p[1], u = h.boden;
    for (int i = 0; i < p.length; i += 2) {
      l = min(l, p[i]);
      r = max(r, p[i]);
      o = min(o, p[i + 1]);
    }
    float lang = random(190, 380) * HAUSGROESSE;
    fuelle(p, new Pinsel(c1, c2, l, o, l + (r - l) * random(-0.4, 0.8), o + lang).malen(0.055, 0.055, HALF_PI + random(-0.08, 0.08)));

    // kubistische Farbfelder: dieselbe Wand, einen Ton versetzt
    Area flaeche = null;
    int n = seite ? (random(1) < 0.4 ? 1 : 0) : (int) random(dorf ? 3 : 2, dorf ? 6 : 5);
    for (int i = 0; i < n; i++) {
      if (flaeche == null) flaeche = new Area(weg(p));
      float w = (r - l) * random(0.3, 0.75), hh = random(50, 190) * HAUSGROESSE;
      float x = random(1) < 0.5 ? l - 3 : r + 3 - w, y = o + random(-10, 260) * HAUSGROESSE;
      int c = random(1) < 0.55 ? heller(c1, random(0.12, 0.34)) : random(1) < 0.5 ? c2 : dunkler(c2, 0.2);
      float s = random(1) < 0.3 ? random(-0.5, 0.5) * w : 0;
      Area a = new Area(weg(new float[] { x, y, x + w, y + s, x + w, y + hh, x, y + hh }));
      a.intersect(flaeche);
      if (a.isEmpty()) continue;
      boolean quer = random(1) < 0.5;
      fuelle(a, new Pinsel(c, c, x, y, quer ? x + w : x, quer ? y : y + hh)
        .deckkraft(random(0.45, 0.8), random(0, 0.2)).malen(0.04, 0.05, quer ? 0 : HALF_PI));
    }
    // Fugen zwischen den Geschossen
    if (!dorf && !seite && !h.klein) {
      float neig = (p[3] - p[1]) / (p[2] - p[0]);
      for (float y = o + random(75, 125); y < u; y += random(75, 125))
        linie(dunkler(c2, 0.5), 0.9, 0.38, l + 1, y, r - 1, y + neig * (r - l));
    }
    kante(p);
  }

  void kante(float[] p) {
    Path2D w = weg(p);
    if (dorf) {
      linie(w, #1C1226, 3.4, 0.16);
      linie(w, #1C1226, 1.3, 0.8);
    } else linie(w, #140F20, 0.9, 0.4);
  }

  // abgesetzter Dachrand mit gerundeten Ecken, über Front und Seite
  void dachrand(Haus h) {
    float ue = h.klein ? 2 : 4, d = h.lipp;
    boolean ton = random(1) < 0.6;
    int c = ton ? heller(h.farbe, 0.05) : random(1) < 0.5 ? dunkler(h.farbe2, 0.22) : dunkler(h.farbe, 0.12);
    if (h.seite != null) {
      float[] s = h.seite;
      float dir = s[2] > s[0] ? 1 : -1;
      int cs = dunkler(h.seitenfarbe, 0.12);
      fuelle(new float[] { s[0], s[1] - 2, s[2] + dir * ue * 0.6, s[3] - 2, s[2] + dir * ue * 0.6, s[3] + d * 0.85, s[0], s[1] + d },
        new Pinsel(cs, dunkler(cs, 0.2), s[0], s[1], s[2], s[3]).malen(0.03, 0.04, 0));
    }
    float l = min(h.front[0], h.front[2]) - ue, r = max(h.front[0], h.front[2]) + ue;
    float yl = h.front[0] < h.front[2] ? h.front[1] : h.front[3], yr = h.front[0] < h.front[2] ? h.front[3] : h.front[1];
    // Schatten des Dachrands auf der Wand
    fuelle(new float[] { l + ue, yl + d - 1, r - ue, yr + d - 1, r - ue, yr + d + 9, l + ue, yl + d + 9 },
      new Pinsel(#120C24, #120C24, 0, h.y + d, 0, h.y + d + 9).deckkraft(0.26, 0));
    float e = 6;
    float[] rand = { l, yl + e, l + 1.8, yl + 1.8, l + e, yl - 2, r - e, yr - 2, r - 1.8, yr + 1.8, r, yr + e, r, yr + d, l, yl + d };
    fuelle(rand, new Pinsel(c, mische(c, h.farbe2, 0.55), l, 0, r, d).malen(0.04, 0.05, 0));
    linie(heller(c, 0.6), 1.3, 0.55, l + e, yl - 0.8, r - e, yr - 0.8);
    linie(dunkler(c, 0.6), 1.2, 0.6, l + 1, yl + d, r - 1, yr + d);
  }

  // ---------- Fenster, Türen, Treppen ----------

  void fensterSetzen(Haus h) {
    float g = HAUSGROESSE;
    float l = min(h.front[0], h.front[2]), r = max(h.front[0], h.front[2]);
    if (h.typ == GIEBEL) {
      l = min(h.front[0], h.front[4]);
      r = max(h.front[0], h.front[4]);
    }
    float neig = h.typ == PULT || h.typ == GIEBEL ? 0 : (h.front[3] - h.front[1]) / (h.front[2] - h.front[0]);
    float o = h.y + h.lipp + (h.typ == GIEBEL || h.typ == PULT ? h.giebel : 0);

    if (h.klein) {
      if (random(1) < 0.6) versuche(h, h.front, (l + r) / 2, o + 9, (r - l) * 0.3, 24 * g, neig, 0);
      return;
    }
    if (random(1) < (dorf ? 0.38 : 0.26)) tuerSetzen(h, l, r, dorf && random(1) < 0.45);

    // ein Haus behält sein Fenstermass, die Anordnung wechselt je Geschoss
    float fb = (dorf ? random(34, 50) : random(23, 34)) * g, fh = (dorf ? random(40, 62) : random(44, 64)) * g;
    if (random(1) < 0.14) {
      fb = random(56, 74) * g;
      fh = random(32, 42) * g;
    }
    int art = !dorf && random(1) < 0.24 ? 1 : !dorf && random(1) < 0.06 ? 2 : 0;
    int spalten = r - l > fb * 3.6 && random(1) < 0.62 ? 2 : 1;
    float mitte = random(0.36, 0.64);
    float y = o + random(18, 34) * g;
    int gesetzt = 0;
    for (int stock = 0; y < min(h.boden, H) && stock < 7; stock++) {
      if (stock == 0 || random(1) < (dorf ? 0.8 : 0.66)) {
        int sp = stock > 0 && random(1) < 0.3 ? 3 - spalten : spalten;
        if (r - l < fb * 3) sp = 1;
        for (int i = 0; i < sp; i++) {
          float x = lerp(l, r, sp == 1 ? mitte : i == 0 ? 0.28 : 0.72);
          if (versuche(h, h.front, x, y, fb, fh, neig, art)) gesetzt++;
        }
      }
      y += fh + random(30, 62) * g;
    }
    // Wand noch leer, aber genug zu sehen: an freier Stelle nachsetzen
    for (int v = 0; v < 26 && gesetzt == 0; v++) {
      float m = v < 13 ? 1 : 0.72;
      if (versuche(h, h.front, random(l + fb * 0.7, max(l + fb * 0.7, r - fb * 0.7)), random(o + 14, min(h.boden, H)), fb * m, fh * m, neig, art)) gesetzt++;
    }
    if (h.seite != null && h.t > 52 * g && random(1) < 0.65) {
      float sn = (h.seite[3] - h.seite[1]) / (h.seite[2] - h.seite[0]);
      float sb = min(fb, h.t * 0.42);
      for (int v = 0, ok = 0; v < 8 && ok < 1; v++)
        if (versuche(h, h.seite, (h.seite[0] + h.seite[2]) / 2, max(h.seite[1], h.seite[3]) + h.lipp + random(16, 150) * g, sb, fh, sn, art)) ok++;
    }
  }

  boolean versuche(Haus h, float[] wand, float mx, float y, float b, float hh, float neig, int art) {
    if (!frei(h, wand, mx - b / 2 - 6, y - 6 - abs(neig) * b / 2, mx + b / 2 + 6, y + hh + 9 + abs(neig) * b / 2)) return false;
    belegt.add(new float[] { mx - b / 2 - 9, y - 9, mx + b / 2 + 9, y + hh + 12 });
    fenster(rahmenBauen(mx, y, b, hh, neig), b, hh, art);
    return true;
  }

  Rahmen rahmenBauen(float mx, float y, float b, float hh, float neig) {
    float w = SCHIEFE * (dorf ? 2.6 : 0.5), d = neig * b / 2;
    return new Rahmen(mx - b / 2 + random(-w, w), y - d + random(-w, w), mx + b / 2 + random(-w, w), y + d + random(-w, w),
      mx + b / 2 + random(-w, w), y + hh + d + random(-w, w), mx - b / 2 + random(-w, w), y + hh - d + random(-w, w));
  }

  void fenster(Rahmen q, float b, float hh, int art) {
    int rc = eine(pal.rahmen), g1 = eine(pal.glas), g2 = eine(pal.glas);
    if (g2 == g1) g2 = dunkler(g1, 0.35);
    float bogen = art == 0 ? 0 : min(0.5, b * (art == 1 ? 0.5 : 0.95) / hh);
    float ru = (dorf ? 4.6 : 2.6) / b, rv = (dorf ? 4.6 : 2.6) / hh;
    float[] aussen = q.feld(0, 0, 1, 1, art, bogen);
    float[] innen = q.feld(ru, rv, 1 - ru, 1 - rv, art, bogen);
    Path2D wa = weg(aussen), wi = weg(innen);
    if (dorf) linie(wa, #1C1226, 3.4, 0.55);
    fuelle(wa, new Pinsel(rc, dunkler(rc, 0.28), q.px(0, 0), q.py(0, 0), q.px(1, 1), q.py(1, 1)).malen(0.05, 0.06, 0));
    fuelle(wi, new Pinsel(g1, dunkler(g1, 0.25), q.px(0, 0), q.py(0, 0), q.px(0.6, 1), q.py(0.6, 1)).malen(0.08, 0.08, 0.6));
    // Spiegelung: zweites Glasfeld mit schräger Kante
    float a = random(0.2, 0.8), e = random(0.2, 0.8);
    Area sp = new Area(weg(q.weg(a, 0, 1, 0, 1, 1, e, 1)));
    sp.intersect(new Area(wi));
    fuelle(sp, new Pinsel(g2, g1, q.px(1, 0), q.py(1, 0), q.px(0, 1), q.py(0, 1)).deckkraft(0.85, 0.5).malen(0.06, 0.08, 0.6));
    // Laibung wirft oben und links Schatten ins Fenster
    Area la = new Area(wi);
    AffineTransform v = AffineTransform.getTranslateInstance(2.6, 3.4);
    la.subtract(new Area(v.createTransformedShape(wi)));
    fuelle(la, new Pinsel(#120C24).deckkraft(0.55, 0.55));
    linie(wi, #1C1226, dorf ? 1.3 : 0.8, dorf ? 0.85 : 0.6);
    if (random(1) < 0.25 && art == 0) linie(rc, dorf ? 3 : 1.8, 1, q.px(0.5, rv), q.py(0.5, rv), q.px(0.5, 1 - rv), q.py(0.5, 1 - rv));
    if (!dorf) {
      float u = 3.5 / b, v0 = 1 - 1 / hh, v1 = 1 + 5 / hh;
      int bank = random(1) < 0.5 ? rc : dunkler(rc, 0.3);
      fuelle(q.weg(0, v1, 1, v1, 1, v1 + 5 / hh, 0, v1 + 5 / hh), new Pinsel(#120C24).deckkraft(0.25, 0.25));
      fuelle(q.weg(-u, v0, 1 + u, v0, 1 + u, v1, -u, v1), new Pinsel(bank, dunkler(bank, 0.3), 0, q.py(0, v0), 0, q.py(0, v1)));
    }
  }

  // Tür oder Treppe steht dort, wo die Wand hinter dem vorderen Haus verschwindet
  void tuerSetzen(Haus h, float l, float r, boolean treppe) {
    float g = HAUSGROESSE;
    float b = (treppe ? random(58, 84) : random(32, 46)) * g, hh = (treppe ? random(52, 80) : random(72, 100)) * g;
    if (b > (r - l) * 0.7) return;
    float x = random(l + b * 0.65, r - b * 0.65);
    float yu = h.y + h.giebel;
    for (float y = yu; y < H; y += Z)
      if (werIst(x, y) == h.nr || werIst(x - b * 0.4, y) == h.nr || werIst(x + b * 0.4, y) == h.nr) yu = y;
    // Unterkante so weit senken, bis keine Lücke zur vorderen Dachlinie bleibt
    float yo = yu - hh;
    if (yu > H - 8 || !frei(h, h.front, x - b / 2 - 5, yo - 6, x + b / 2 + 5, yo + hh * 0.72)) return;
    belegt.add(new float[] { x - b / 2 - 10, yo - 12, x + b / 2 + 10, H });
    if (treppe) treppe(x, yo, b, hh + 14);
    else tuer(x, yo, b, hh + 14);
  }

  void tuer(float x, float y, float b, float hh) {
    int c = eine(pal.tuer), rc = random(1) < 0.5 ? eine(pal.rahmen) : dunkler(c, 0.35);
    int art = random(1) < 0.25 ? 1 : 0;
    float bogen = art == 0 ? 0 : b * 0.5 / hh;
    Rahmen q = rahmenBauen(x, y, b, hh, 0);
    float ru = 3.6 / b, rv = 3.6 / hh;
    Path2D wa = weg(q.feld(0, 0, 1, 1, art, bogen)), wi = weg(q.feld(ru, rv, 1 - ru, 1, art, bogen));
    if (dorf) linie(wa, #1C1226, 3, 0.55);
    fuelle(wa, new Pinsel(rc, dunkler(rc, 0.25), 0, y, 0, y + hh).malen(0.05, 0.06, HALF_PI));
    fuelle(wi, new Pinsel(c, dunkler(c, 0.45), x - b / 2, y, x + b / 3, y + hh).malen(0.07, 0.09, HALF_PI));
    linie(wi, #1C1226, 1.1, 0.7);
    if (art == 0) {
      linie(dunkler(c, 0.55), 1.1, 0.7, q.px(0.27, 0.13), q.py(0.27, 0.13), q.px(0.73, 0.13), q.py(0.73, 0.13),
        q.px(0.73, 0.45), q.py(0.73, 0.45), q.px(0.27, 0.45), q.py(0.27, 0.45), q.px(0.27, 0.13), q.py(0.27, 0.13));
      linie(heller(c, 0.6), 2.6, 0.9, q.px(0.82, 0.56), q.py(0.82, 0.56), q.px(0.82, 0.58), q.py(0.82, 0.58));
    }
  }

  void treppe(float x, float y, float b, float hh) {
    int c = eine(pal.haus[(int) random(pal.haus.length)]);
    int n = max(4, round(hh / 13));
    float s = hh / n, zug = random(-0.35, 0.35) * b;
    for (int i = 0; i < n; i++) {
      float q = i / (float) n, m = x + zug * (0.5 - q), w = b * (0.36 + 0.14 * q);
      float yy = y + i * s;
      float[] stufe = { m - w, yy, m + w, yy, m + w, yy + s + 1, m - w, yy + s + 1 };
      fuelle(stufe, new Pinsel(dunkler(c, 0.45), dunkler(c, 0.6), m - w, 0, m + w, 0).malen(0.04, 0.06, 0));
      fuelle(new float[] { m - w - 2, yy, m + w + 2, yy, m + w + 2, yy + s * 0.5, m - w - 2, yy + s * 0.5 },
        new Pinsel(heller(c, 0.25), c, m - w, 0, m + w, 0).malen(0.04, 0.06, 0));
      linie(#1C1226, 1, 0.7, m - w - 2, yy + s * 0.5, m + w + 2, yy + s * 0.5);
    }
  }

  // ein paar freigelegte Steine
  void mauerwerk(Haus h) {
    float l = min(h.front[0], h.front[2]), r = max(h.front[0], h.front[2]);
    float x = random(l + 8, lerp(l, r, 0.55)), y = h.y + h.giebel + random(20, 170);
    for (int i = 0; i < 4; i++) {
      float b = random(26, 52), hh = random(17, 27), xx = x + (i % 2) * random(8, 20);
      if (!frei(h, h.front, xx, y, xx + b, y + hh)) return;
      linie(weg(new float[] { xx, y, xx + b, y, xx + b, y + hh, xx, y + hh }), dunkler(h.farbe2, 0.6), 1.1, 0.6);
      y += hh;
    }
  }

  // Masten, Ausleger und durchhängende Leitungen auf den Dächern
  void mast(Haus h) {
    float l = h.linksAussen(), r = h.rechtsAussen(), dir = random(1) < 0.5 ? -1 : 1;
    float x = dir > 0 ? random(l + 6, lerp(l, r, 0.4)) : random(lerp(l, r, 0.6), r - 6);
    if (h.dach != null || h.typ == PULT) return;
    float fuss = h.y + 1;
    if (h.seite != null) fuss = max(h.front[1], h.seite[3]) + 1;
    float hh = random(26, 64) * HAUSGROESSE, a = random(45, 105) * HAUSGROESSE, kipp = random(-5, 5);
    int c = #17131C;
    float ox = x + kipp, oy = fuss - hh;
    linie(c, 4.2, 1, x, fuss, ox, oy);
    linie(c, 2.5, 1, ox - dir * 9, oy + 3, ox + dir * a, oy + random(2, 13));
    if (random(1) < 0.5) linie(c, 1.7, 1, ox, oy + hh * 0.45, ox + dir * a * 0.45, oy + 4);
    if (random(1) < 0.45) {
      Path2D w = new Path2D.Float();
      float ex = ox + dir * random(90, 190), ey = oy + random(15, 60);
      w.moveTo(ox, oy + 5);
      w.quadTo((ox + ex) / 2, max(oy, ey) + random(14, 34), ex, ey);
      linie(w, c, 1.1, 0.75);
    }
  }
}
