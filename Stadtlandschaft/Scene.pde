// Layout of the houses and all paint jobs, from back to front.
// Unit: the short side of the image is 1000 units long.

import java.awt.BasicStroke;
import java.awt.geom.Area;
import java.awt.geom.Path2D;

class Scene {
  final int style;
  final Palette pal;
  final boolean village;
  final float W, H, slant;
  ArrayList<PaintJob> jobs = new ArrayList<PaintJob>();
  ArrayList<House> houses = new ArrayList<House>();
  Area painted = new Area();  // only needed with a sky, which must not receive shadows

  final float CELL = 4;  // cell size of the grid that records which house hides which
  int cols, rows;
  int[] grid;
  ArrayList<float[]> occupied = new ArrayList<float[]>();

  Scene(int seed, int style, int palette) {
    randomSeed(seed);
    this.style = style;
    pal = PALETTES[palette];
    village = style == 2;
    float[] mm = paperMM();
    float artW = mm[0] - 2 * MARGIN_MM, artH = mm[1] - 2 * MARGIN_MM;
    float s = 1000 / min(artW, artH);
    W = artW * s;
    H = artH * s;
    slant = SLANT * (village ? 7 : 1.2);
    paintSky();
    arrangeHouses();
    assignColors();
    paintBackyard();
    for (House h : houses) paint(h);
  }

  // ---------- Layout ----------

  void arrangeHouses() {
    float g = HOUSE_SIZE;
    float rowStep = (village ? 178 : 158) * g;
    float rowY = village ? H * random(0.07, 0.11) : -rowStep * 1.25;
    for (int row = 0; rowY < H + rowStep * 0.35; row++, rowY += rowStep * random(0.88, 1.12)) {
      float x = -random(160) * g;
      while (x < W) {
        float w = (village ? random(125, 230) : random(96, 176)) * g;
        float topY = rowY + random(-0.5, 0.45) * rowStep;
        if (random(1) < 0.2) topY -= rowStep * random(0.4, 0.9);  // occasional towers
        if (village) topY = max(topY, 18);
        House h = new House(x, topY, w, type(), this);
        h.depth = rowY + random(-0.2, 0.2) * rowStep;
        houses.add(h);
        if (!village && random(1) < 0.24) {                              // small rooftop structure
          House extra = new House(x + w * random(0, 0.5), topY - random(28, 62) * g, w * random(0.3, 0.45), BLOCK, this);
          extra.small = true;
          extra.corniceH *= 0.55;
          extra.depth = h.depth - 0.01;
          houses.add(extra);
        }
        x += (h.w + h.sideW) * random(0.78, 1.02);
      }
    }
    java.util.Collections.sort(houses, new java.util.Comparator<House>() {
      public int compare(House a, House b) {
        return Float.compare(a.depth, b.depth);
      }
    }
    );
    buildGrid();
    // almost hidden houses would only add restless slivers
    for (int i = houses.size() - 1; i >= 0; i--) {
      House h = houses.get(i);
      if (h.visibleCells * CELL * CELL < (h.small ? 900 : 4200) * g * g) houses.remove(i);
    }
    float[] lowest = buildGrid();
    for (House h : houses) {
      h.bottomY = max(lowest[h.id] + 30, h.y + h.gableH + 40);
      h.buildFaces();
    }
  }

  int type() {
    float chance = random(1);
    if (!village) return chance < 0.88 ? BLOCK : TOP_VIEW;
    return chance < 0.30 ? BLOCK : chance < 0.58 ? TOP_VIEW : chance < 0.82 ? GABLE : SHED;
  }

  // Stores the frontmost house per cell; returns the lowest visible y per house
  float[] buildGrid() {
    cols = ceil(W / CELL);
    rows = ceil(H / CELL);
    grid = new int[cols * rows];
    java.util.Arrays.fill(grid, -1);
    for (int n = 0; n < houses.size(); n++) {
      House h = houses.get(n);
      h.id = n;
      h.visibleCells = 0;
      h.buildFaces();
      int i0 = max(0, (int) ((h.leftEdge() - 20) / CELL)), i1 = min(cols - 1, (int) ((h.rightEdge() + 20) / CELL));
      int j0 = max(0, (int) ((h.y - 200) / CELL));
      for (int j = j0; j < rows; j++) for (int i = i0; i <= i1; i++)
        if (h.contains((i + 0.5) * CELL, (j + 0.5) * CELL)) grid[j * cols + i] = n;
    }
    float[] lowest = new float[houses.size()];
    for (int j = 0; j < rows; j++) for (int i = 0; i < cols; i++) {
      int n = grid[j * cols + i];
      if (n < 0) continue;
      houses.get(n).visibleCells++;
      lowest[n] = (j + 1) * CELL;
    }
    return lowest;
  }

  int houseAt(float x, float y) {
    int i = (int) Math.floor(x / CELL), j = (int) Math.floor(y / CELL);
    return i < 0 || j < 0 || i >= cols || j >= rows ? -2 : grid[j * cols + i];
  }

  // Is the rectangle entirely on the visible part of the wall?
  boolean isFree(House h, float[] wall, float x0, float y0, float x1, float y1) {
    for (int j = 0; j <= 8; j++) for (int i = 0; i <= 5; i++) {
      float x = lerp(x0, x1, i / 5.0), y = lerp(y0, y1, j / 8.0);
      if (!insidePolygon(wall, x, y)) return false;
      int n = houseAt(x, y);
      if (n != h.id && n != -2) return false;
    }
    for (float[] r : occupied)
      if (x0 < r[2] && x1 > r[0] && y0 < r[3] && y1 > r[1]) return false;
    return true;
  }

  // Neighbors should clearly differ in color
  void assignColors() {
    for (House h : houses) {
      int[] best = null;
      float bestScore = -1;
      for (int attempt = 0; attempt < 7; attempt++) {
        int[] pair = pal.walls[(int) random(pal.walls.length)];
        float score = 400;
        for (House other : houses) {
          if (other == h) break;
          boolean near = other.leftEdge() < h.rightEdge() + 30 && other.rightEdge() > h.leftEdge() - 30
            && abs(other.y - h.y) < 330 * HOUSE_SIZE;
          if (near) score = min(score, colorDistance(other.color1, pair[0]));
        }
        score = min(score, 110) + random(30);
        if (score > bestScore) {
          bestScore = score;
          best = pair;
        }
      }
      float tone = random(-0.10, 0.10);
      h.color1 = tone > 0 ? lighter(best[0], tone) : darker(best[0], -tone);
      h.color2 = best[1];
      int[] guest = pal.walls[(int) random(pal.walls.length)];  // sometimes a related color bleeds in
      if (random(1) < 0.5 && colorDistance(guest[0], best[1]) < 95) h.color2 = guest[0];
      boolean onRight = !h.mirrored;
      h.sideColor = random(1) < 0.8 ? darker(best[1], onRight ? random(0.38, 0.66) : random(0.18, 0.42))
        : darker(pick(pal.walls[(int) random(pal.walls.length)]), onRight ? 0.4 : 0.15);
      h.roofColor = h.type == GABLE ? darker(pick(pal.walls[(int) random(pal.walls.length)]), 0.22)
        : random(1) < 0.7 ? lighter(best[0], 0.25) : darker(best[1], 0.3);
    }
  }

  // ---------- Painting ----------

  // Polygon drawn with a slightly shaky hand; shared corners stay aligned
  Path2D path(float[] p) {
    Path2D w = new Path2D.Float();
    float amp = village ? 1.5 : 0.8;
    for (int i = 0; i < p.length; i += 2) {
      int j = (i + 2) % p.length;
      int n = max(1, (int) (dist(p[i], p[i + 1], p[j], p[j + 1]) / 14));
      for (int q = 0; q < n; q++) {
        float x = lerp(p[i], p[j], q / (float) n), y = lerp(p[i + 1], p[j + 1], q / (float) n);
        float wx = x + (valueNoise(x / 38, y / 38) - 0.5) * 2 * amp;
        float wy = y + (valueNoise(x / 38 + 50, y / 38) - 0.5) * 2 * amp;
        if (i == 0 && q == 0) w.moveTo(wx, wy);
        else w.lineTo(wx, wy);
      }
    }
    w.closePath();
    return w;
  }

  void fillShape(Shape s, Paint f) {
    jobs.add(new PaintJob(s, f));
  }

  void fillShape(float[] p, Paint f) {
    fillShape(path(p), f);
  }

  void drawLine(Shape s, int lineColor, float thickness, float alpha) {
    BasicStroke st = new BasicStroke(thickness, BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND);
    fillShape(st.createStrokedShape(s), new Brush(lineColor).opacity(alpha, alpha));
  }

  void drawLine(int lineColor, float thickness, float alpha, float... p) {
    Path2D w = new Path2D.Float();
    w.moveTo(p[0], p[1]);
    for (int i = 2; i < p.length; i += 2) w.lineTo(p[i], p[i + 1]);
    drawLine(w, lineColor, thickness, alpha);
  }

  // Dark alley below the skyline, so no sky shows through between crooked walls
  void paintBackyard() {
    int[] topY = new int[cols];
    for (int i = 0; i < cols; i++)
      while (topY[i] < rows && grid[topY[i] * cols + i] < 0) topY[i]++;
    Path2D w = new Path2D.Float();
    w.moveTo(-5, H + 5);
    for (int i = 0; i < cols; i++) {
      float y = (max(topY[i], max(topY[max(i - 1, 0)], topY[min(i + 1, cols - 1)])) + 3) * CELL;
      w.lineTo(i == 0 ? -5 : i * CELL, y);
      w.lineTo(i == cols - 1 ? W + 5 : (i + 1) * CELL, y);
    }
    w.lineTo(W + 5, H + 5);
    w.closePath();
    fillShape(w, new Brush(#241A30));
  }

  void paintSky() {
    if (!village) {
      fillShape(new Rectangle2D.Float(-5, -5, W + 10, H + 10), new Brush(#241A30));
      return;
    }
    float horizon = H * 0.32;
    fillShape(new Rectangle2D.Float(-5, -5, W + 10, H + 10),
      new Brush(pal.skyTop, pal.skyBottom, 0, -horizon * 0.1, W * 0.12, horizon).paint(0.05, 0.02, 0.35));
  }

  void paint(House h) {
    occupied.clear();
    castShadows(h);
    paintWall(h, h.side, h.sideColor, darker(h.sideColor, 0.3), true);
    if (h.roof != null) {
      fillShape(h.roof, new Brush(h.roofColor, darker(h.roofColor, 0.28), h.roof[0], h.roof[1], h.roof[4], h.roof[5])
        .paint(0.05, 0.07, 0.1));
      drawEdge(h.roof);
    }
    paintWall(h, h.front, h.color1, h.color2, false);
    if (h.corniceH > 0) drawCornice(h);
    placeWindows(h);
    if (village && random(1) < 0.4) drawStonework(h);
    if (random(1) < (village ? 0.05 : 0.34)) drawMast(h);
  }

  void castShadows(House h) {
    float left = h.leftEdge(), right = h.rightEdge(), bottom = h.bottomY;
    float reach = random(45, 95) * (h.small ? 0.4 : 1);
    float top = h.mirrored || h.side == null ? h.front[1] : h.side[3];
    if (h.type == GABLE || h.type == SHED) top = h.y + h.gableH;
    // cast shadow to the right, with a slanted top edge
    shadowPatch(new float[] { right - 6, top + 4, right + reach, top + reach * 1.1, right + reach, bottom, right - 6, bottom },
      new Brush(#120C24, #120C24, right, 0, right + reach, 0).opacity(0.62, 0.05));
    // soft darkness around the house separates it from the background
    shadowPatch(new float[] { left, h.y - 60, right, h.y - 60, right, h.y + h.gableH, left, h.y + h.gableH },
      new Brush(#120C24, #120C24, 0, h.y + 6, 0, h.y - 60).opacity(0.34, 0));
    shadowPatch(new float[] { left - 26, h.y + 10, left + 8, h.y + 10, left + 8, bottom, left - 26, bottom },
      new Brush(#120C24, #120C24, left, 0, left - 26, 0).opacity(0.30, 0));
    if (village) {
      painted.add(toArea(h.front));
      if (h.side != null) painted.add(toArea(h.side));
      if (h.roof != null) painted.add(toArea(h.roof));
    }
  }

  Area toArea(float[] p) {
    Path2D w = new Path2D.Float();
    w.moveTo(p[0], p[1]);
    for (int i = 2; i < p.length; i += 2) w.lineTo(p[i], p[i + 1]);
    w.closePath();
    return new Area(w);
  }

  void shadowPatch(float[] p, Paint f) {
    if (!village) {
      fillShape(p, f);
      return;
    }
    Area a = toArea(p);
    a.intersect(painted);
    if (!a.isEmpty()) fillShape(a, f);
  }

  void paintWall(House h, float[] p, int c1, int c2, boolean side) {
    if (p == null) return;
    float left = p[0], right = p[0], top = p[1], bottom = h.bottomY;
    for (int i = 0; i < p.length; i += 2) {
      left = min(left, p[i]);
      right = max(right, p[i]);
      top = min(top, p[i + 1]);
    }
    float reach = random(190, 380) * HOUSE_SIZE;
    fillShape(p, new Brush(c1, c2, left, top, left + (right - left) * random(-0.4, 0.8), top + reach).paint(0.055, 0.055, HALF_PI + random(-0.08, 0.08)));

    // cubist color patches: the same wall, shifted by one tone
    Area wallArea = null;
    int patches = side ? (random(1) < 0.4 ? 1 : 0) : (int) random(village ? 3 : 2, village ? 6 : 5);
    for (int i = 0; i < patches; i++) {
      if (wallArea == null) wallArea = new Area(path(p));
      float pw = (right - left) * random(0.3, 0.75), ph = random(50, 190) * HOUSE_SIZE;
      float x = random(1) < 0.5 ? left - 3 : right + 3 - pw, y = top + random(-10, 260) * HOUSE_SIZE;
      int c = random(1) < 0.55 ? lighter(c1, random(0.12, 0.34)) : random(1) < 0.5 ? c2 : darker(c2, 0.2);
      float skew = random(1) < 0.3 ? random(-0.5, 0.5) * pw : 0;
      Area patch = new Area(path(new float[] { x, y, x + pw, y + skew, x + pw, y + ph, x, y + ph }));
      patch.intersect(wallArea);
      if (patch.isEmpty()) continue;
      boolean sideways = random(1) < 0.5;
      fillShape(patch, new Brush(c, c, x, y, sideways ? x + pw : x, sideways ? y : y + ph)
        .opacity(random(0.45, 0.8), random(0, 0.2)).paint(0.04, 0.05, sideways ? 0 : HALF_PI));
    }
    // joints between the floors
    if (!village && !side && !h.small) {
      float slope = (p[3] - p[1]) / (p[2] - p[0]);
      for (float y = top + random(75, 125); y < bottom; y += random(75, 125))
        drawLine(darker(c2, 0.5), 0.9, 0.38, left + 1, y, right - 1, y + slope * (right - left));
    }
    drawEdge(p);
  }

  void drawEdge(float[] p) {
    Path2D w = path(p);
    if (village) {
      drawLine(w, #1C1226, 3.4, 0.16);
      drawLine(w, #1C1226, 1.3, 0.8);
    } else drawLine(w, #140F20, 0.9, 0.4);
  }

  // contrasting cornice with rounded corners, across front and side
  void drawCornice(House h) {
    float overhang = h.small ? 2 : 4, ch = h.corniceH;
    boolean sameTone = random(1) < 0.6;
    int tint = sameTone ? lighter(h.color1, 0.05) : random(1) < 0.5 ? darker(h.color2, 0.22) : darker(h.color1, 0.12);
    if (h.side != null) {
      float[] side = h.side;
      float dir = side[2] > side[0] ? 1 : -1;
      int sideTint = darker(h.sideColor, 0.12);
      fillShape(new float[] { side[0], side[1] - 2, side[2] + dir * overhang * 0.6, side[3] - 2, side[2] + dir * overhang * 0.6, side[3] + ch * 0.85, side[0], side[1] + ch },
        new Brush(sideTint, darker(sideTint, 0.2), side[0], side[1], side[2], side[3]).paint(0.03, 0.04, 0));
    }
    float left = min(h.front[0], h.front[2]) - overhang, right = max(h.front[0], h.front[2]) + overhang;
    float leftY = h.front[0] < h.front[2] ? h.front[1] : h.front[3], rightY = h.front[0] < h.front[2] ? h.front[3] : h.front[1];
    // shadow of the cornice on the wall
    fillShape(new float[] { left + overhang, leftY + ch - 1, right - overhang, rightY + ch - 1, right - overhang, rightY + ch + 9, left + overhang, leftY + ch + 9 },
      new Brush(#120C24, #120C24, 0, h.y + ch, 0, h.y + ch + 9).opacity(0.26, 0));
    float bevel = 6;
    float[] cornice = { left, leftY + bevel, left + 1.8, leftY + 1.8, left + bevel, leftY - 2, right - bevel, rightY - 2, right - 1.8, rightY + 1.8, right, rightY + bevel, right, rightY + ch, left, leftY + ch };
    fillShape(cornice, new Brush(tint, mix(tint, h.color2, 0.55), left, 0, right, ch).paint(0.04, 0.05, 0));
    drawLine(lighter(tint, 0.6), 1.3, 0.55, left + bevel, leftY - 0.8, right - bevel, rightY - 0.8);
    drawLine(darker(tint, 0.6), 1.2, 0.6, left + 1, leftY + ch, right - 1, rightY + ch);
  }

  // ---------- Windows, doors, stairs ----------

  void placeWindows(House h) {
    float g = HOUSE_SIZE;
    float left = min(h.front[0], h.front[2]), right = max(h.front[0], h.front[2]);
    if (h.type == GABLE) {
      left = min(h.front[0], h.front[4]);
      right = max(h.front[0], h.front[4]);
    }
    float slope = h.type == SHED || h.type == GABLE ? 0 : (h.front[3] - h.front[1]) / (h.front[2] - h.front[0]);
    float top = h.y + h.corniceH + (h.type == GABLE || h.type == SHED ? h.gableH : 0);

    if (h.small) {
      if (random(1) < 0.6) tryWindow(h, h.front, (left + right) / 2, top + 9, (right - left) * 0.3, 24 * g, slope, 0);
      return;
    }
    if (random(1) < (village ? 0.38 : 0.26)) placeDoor(h, left, right, village && random(1) < 0.45);

    // a house keeps its window size, the arrangement varies per floor
    float winW = (village ? random(34, 50) : random(23, 34)) * g, winH = (village ? random(40, 62) : random(44, 64)) * g;
    if (random(1) < 0.14) {
      winW = random(56, 74) * g;
      winH = random(32, 42) * g;
    }
    int arch = !village && random(1) < 0.24 ? 1 : !village && random(1) < 0.06 ? 2 : 0;
    int columns = right - left > winW * 3.6 && random(1) < 0.62 ? 2 : 1;
    float center = random(0.36, 0.64);
    float y = top + random(18, 34) * g;
    int placed = 0;
    for (int floorNo = 0; y < min(h.bottomY, H) && floorNo < 7; floorNo++) {
      if (floorNo == 0 || random(1) < (village ? 0.8 : 0.66)) {
        int count = floorNo > 0 && random(1) < 0.3 ? 3 - columns : columns;
        if (right - left < winW * 3) count = 1;
        for (int i = 0; i < count; i++) {
          float x = lerp(left, right, count == 1 ? center : i == 0 ? 0.28 : 0.72);
          if (tryWindow(h, h.front, x, y, winW, winH, slope, arch)) placed++;
        }
      }
      y += winH + random(30, 62) * g;
    }
    // wall still empty but visible enough: add a window at a free spot
    for (int attempt = 0; attempt < 26 && placed == 0; attempt++) {
      float m = attempt < 13 ? 1 : 0.72;
      if (tryWindow(h, h.front, random(left + winW * 0.7, max(left + winW * 0.7, right - winW * 0.7)), random(top + 14, min(h.bottomY, H)), winW * m, winH * m, slope, arch)) placed++;
    }
    if (h.side != null && h.sideW > 52 * g && random(1) < 0.65) {
      float sideSlope = (h.side[3] - h.side[1]) / (h.side[2] - h.side[0]);
      float sideWinW = min(winW, h.sideW * 0.42);
      for (int attempt = 0, done = 0; attempt < 8 && done < 1; attempt++)
        if (tryWindow(h, h.side, (h.side[0] + h.side[2]) / 2, max(h.side[1], h.side[3]) + h.corniceH + random(16, 150) * g, sideWinW, winH, sideSlope, arch)) done++;
    }
  }

  boolean tryWindow(House h, float[] wall, float midX, float y, float w, float ht, float slope, int arch) {
    if (!isFree(h, wall, midX - w / 2 - 6, y - 6 - abs(slope) * w / 2, midX + w / 2 + 6, y + ht + 9 + abs(slope) * w / 2)) return false;
    occupied.add(new float[] { midX - w / 2 - 9, y - 9, midX + w / 2 + 9, y + ht + 12 });
    drawWindow(makeQuad(midX, y, w, ht, slope), w, ht, arch);
    return true;
  }

  Quad makeQuad(float midX, float y, float w, float ht, float slope) {
    float jitter = SLANT * (village ? 2.6 : 0.5), d = slope * w / 2;
    return new Quad(midX - w / 2 + random(-jitter, jitter), y - d + random(-jitter, jitter), midX + w / 2 + random(-jitter, jitter), y + d + random(-jitter, jitter),
      midX + w / 2 + random(-jitter, jitter), y + ht + d + random(-jitter, jitter), midX - w / 2 + random(-jitter, jitter), y + ht - d + random(-jitter, jitter));
  }

  void drawWindow(Quad q, float w, float ht, int arch) {
    int frameColor = pick(pal.frames), glass1 = pick(pal.glass), glass2 = pick(pal.glass);
    if (glass2 == glass1) glass2 = darker(glass1, 0.35);
    float archH = arch == 0 ? 0 : min(0.5, w * (arch == 1 ? 0.5 : 0.95) / ht);
    float ru = (village ? 4.6 : 2.6) / w, rv = (village ? 4.6 : 2.6) / ht;
    float[] outer = q.panel(0, 0, 1, 1, arch, archH);
    float[] inner = q.panel(ru, rv, 1 - ru, 1 - rv, arch, archH);
    Path2D outerPath = path(outer), innerPath = path(inner);
    if (village) drawLine(outerPath, #1C1226, 3.4, 0.55);
    fillShape(outerPath, new Brush(frameColor, darker(frameColor, 0.28), q.px(0, 0), q.py(0, 0), q.px(1, 1), q.py(1, 1)).paint(0.05, 0.06, 0));
    fillShape(innerPath, new Brush(glass1, darker(glass1, 0.25), q.px(0, 0), q.py(0, 0), q.px(0.6, 1), q.py(0.6, 1)).paint(0.08, 0.08, 0.6));
    // reflection: second glass panel with a slanted edge
    float topCut = random(0.2, 0.8), bottomCut = random(0.2, 0.8);
    Area reflection = new Area(path(q.path(topCut, 0, 1, 0, 1, 1, bottomCut, 1)));
    reflection.intersect(new Area(innerPath));
    fillShape(reflection, new Brush(glass2, glass1, q.px(1, 0), q.py(1, 0), q.px(0, 1), q.py(0, 1)).opacity(0.85, 0.5).paint(0.06, 0.08, 0.6));
    // the reveal casts a shadow into the window at the top and left
    Area reveal = new Area(innerPath);
    AffineTransform shift = AffineTransform.getTranslateInstance(2.6, 3.4);
    reveal.subtract(new Area(shift.createTransformedShape(innerPath)));
    fillShape(reveal, new Brush(#120C24).opacity(0.55, 0.55));
    drawLine(innerPath, #1C1226, village ? 1.3 : 0.8, village ? 0.85 : 0.6);
    if (random(1) < 0.25 && arch == 0) drawLine(frameColor, village ? 3 : 1.8, 1, q.px(0.5, rv), q.py(0.5, rv), q.px(0.5, 1 - rv), q.py(0.5, 1 - rv));
    if (!village) {
      float overhang = 3.5 / w, v0 = 1 - 1 / ht, v1 = 1 + 5 / ht;
      int sill = random(1) < 0.5 ? frameColor : darker(frameColor, 0.3);
      fillShape(q.path(0, v1, 1, v1, 1, v1 + 5 / ht, 0, v1 + 5 / ht), new Brush(#120C24).opacity(0.25, 0.25));
      fillShape(q.path(-overhang, v0, 1 + overhang, v0, 1 + overhang, v1, -overhang, v1), new Brush(sill, darker(sill, 0.3), 0, q.py(0, v0), 0, q.py(0, v1)));
    }
  }

  // A door or stairs go where the wall disappears behind the house in front
  void placeDoor(House h, float left, float right, boolean stairs) {
    float g = HOUSE_SIZE;
    float w = (stairs ? random(58, 84) : random(32, 46)) * g, ht = (stairs ? random(52, 80) : random(72, 100)) * g;
    if (w > (right - left) * 0.7) return;
    float x = random(left + w * 0.65, right - w * 0.65);
    float footY = h.y + h.gableH;
    for (float y = footY; y < H; y += CELL)
      if (houseAt(x, y) == h.id || houseAt(x - w * 0.4, y) == h.id || houseAt(x + w * 0.4, y) == h.id) footY = y;
    // extend the lower edge until no gap to the front roofline remains
    float topY = footY - ht;
    if (footY > H - 8 || !isFree(h, h.front, x - w / 2 - 5, topY - 6, x + w / 2 + 5, topY + ht * 0.72)) return;
    occupied.add(new float[] { x - w / 2 - 10, topY - 12, x + w / 2 + 10, H });
    if (stairs) drawStairs(x, topY, w, ht + 14);
    else drawDoor(x, topY, w, ht + 14);
  }

  void drawDoor(float x, float y, float w, float ht) {
    int doorColor = pick(pal.doors), frameColor = random(1) < 0.5 ? pick(pal.frames) : darker(doorColor, 0.35);
    int arch = random(1) < 0.25 ? 1 : 0;
    float archH = arch == 0 ? 0 : w * 0.5 / ht;
    Quad q = makeQuad(x, y, w, ht, 0);
    float ru = 3.6 / w, rv = 3.6 / ht;
    Path2D outerPath = path(q.panel(0, 0, 1, 1, arch, archH)), innerPath = path(q.panel(ru, rv, 1 - ru, 1, arch, archH));
    if (village) drawLine(outerPath, #1C1226, 3, 0.55);
    fillShape(outerPath, new Brush(frameColor, darker(frameColor, 0.25), 0, y, 0, y + ht).paint(0.05, 0.06, HALF_PI));
    fillShape(innerPath, new Brush(doorColor, darker(doorColor, 0.45), x - w / 2, y, x + w / 3, y + ht).paint(0.07, 0.09, HALF_PI));
    drawLine(innerPath, #1C1226, 1.1, 0.7);
    if (arch == 0) {
      drawLine(darker(doorColor, 0.55), 1.1, 0.7, q.px(0.27, 0.13), q.py(0.27, 0.13), q.px(0.73, 0.13), q.py(0.73, 0.13),
        q.px(0.73, 0.45), q.py(0.73, 0.45), q.px(0.27, 0.45), q.py(0.27, 0.45), q.px(0.27, 0.13), q.py(0.27, 0.13));
      drawLine(lighter(doorColor, 0.6), 2.6, 0.9, q.px(0.82, 0.56), q.py(0.82, 0.56), q.px(0.82, 0.58), q.py(0.82, 0.58));
    }
  }

  void drawStairs(float x, float y, float w, float ht) {
    int tint = pick(pal.walls[(int) random(pal.walls.length)]);
    int n = max(4, round(ht / 13));
    float stepH = ht / n, drift = random(-0.35, 0.35) * w;
    for (int i = 0; i < n; i++) {
      float f = i / (float) n, midX = x + drift * (0.5 - f), halfW = w * (0.36 + 0.14 * f);
      float stepY = y + i * stepH;
      float[] step = { midX - halfW, stepY, midX + halfW, stepY, midX + halfW, stepY + stepH + 1, midX - halfW, stepY + stepH + 1 };
      fillShape(step, new Brush(darker(tint, 0.45), darker(tint, 0.6), midX - halfW, 0, midX + halfW, 0).paint(0.04, 0.06, 0));
      fillShape(new float[] { midX - halfW - 2, stepY, midX + halfW + 2, stepY, midX + halfW + 2, stepY + stepH * 0.5, midX - halfW - 2, stepY + stepH * 0.5 },
        new Brush(lighter(tint, 0.25), tint, midX - halfW, 0, midX + halfW, 0).paint(0.04, 0.06, 0));
      drawLine(#1C1226, 1, 0.7, midX - halfW - 2, stepY + stepH * 0.5, midX + halfW + 2, stepY + stepH * 0.5);
    }
  }

  // a few exposed stones
  void drawStonework(House h) {
    float left = min(h.front[0], h.front[2]), right = max(h.front[0], h.front[2]);
    float x = random(left + 8, lerp(left, right, 0.55)), y = h.y + h.gableH + random(20, 170);
    for (int i = 0; i < 4; i++) {
      float w = random(26, 52), ht = random(17, 27), stoneX = x + (i % 2) * random(8, 20);
      if (!isFree(h, h.front, stoneX, y, stoneX + w, y + ht)) return;
      drawLine(path(new float[] { stoneX, y, stoneX + w, y, stoneX + w, y + ht, stoneX, y + ht }), darker(h.color2, 0.6), 1.1, 0.6);
      y += ht;
    }
  }

  // Poles, arms and sagging wires on the roofs
  void drawMast(House h) {
    float left = h.leftEdge(), right = h.rightEdge(), dir = random(1) < 0.5 ? -1 : 1;
    float x = dir > 0 ? random(left + 6, lerp(left, right, 0.4)) : random(lerp(left, right, 0.6), right - 6);
    if (h.roof != null || h.type == SHED) return;
    float footY = h.y + 1;
    if (h.side != null) footY = max(h.front[1], h.side[3]) + 1;
    float ht = random(26, 64) * HOUSE_SIZE, arm = random(45, 105) * HOUSE_SIZE, lean = random(-5, 5);
    int c = #17131C;
    float topX = x + lean, topY = footY - ht;
    drawLine(c, 4.2, 1, x, footY, topX, topY);
    drawLine(c, 2.5, 1, topX - dir * 9, topY + 3, topX + dir * arm, topY + random(2, 13));
    if (random(1) < 0.5) drawLine(c, 1.7, 1, topX, topY + ht * 0.45, topX + dir * arm * 0.45, topY + 4);
    if (random(1) < 0.45) {
      Path2D wire = new Path2D.Float();
      float endX = topX + dir * random(90, 190), endY = topY + random(15, 60);
      wire.moveTo(topX, topY + 5);
      wire.quadTo((topX + endX) / 2, max(topY, endY) + random(14, 34), endX, endY);
      drawLine(wire, c, 1.1, 0.75);
    }
  }
}
