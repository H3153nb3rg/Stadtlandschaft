// A house: the constructor picks random dimensions, buildFaces() turns them into polygons.

final int BLOCK = 0, TOP_VIEW = 1, GABLE = 2, SHED = 3;

class House {
  int id;
  int type;
  boolean mirrored, small;
  float x, y, w;         // left edge, top edge, width of the front
  float sideW, dy;       // width of the side wall, slope of its top edge
  float gableH;          // height of the gable or shed roof slope
  float bottomY = 5000;  // bottom edge, later trimmed to the visible part
  float depth;           // painting order, small = far back
  float corniceH;        // height of the cornice
  float[] wobble = new float[6];
  int color1, color2, sideColor, roofColor;
  int visibleCells = 0;  // number of visible grid cells

  float[] front, side, roof;

  House(float x, float y, float w, int type, Scene scene) {
    this.x = x;
    this.y = y;
    this.w = w;
    this.type = type;
    boolean village = scene.style == 2;
    mirrored = random(1) < (village ? 0.5 : 0.35);
    sideW = random(1) < (village ? 0.85 : 0.68) ? w * random(0.18, village ? 0.55 : 0.42) : 0;
    dy = sideW * random(-0.1, village ? 0.5 : 0.22);
    gableH = w * random(0.25, 0.55);
    corniceH = village ? 0 : random(9, 22);
    if (type == TOP_VIEW) {
      sideW = max(sideW, w * 0.2);
      dy = -sideW * random(0.35, 0.8);
    }
    if (type == GABLE) {
      sideW = w * random(0.75, 1.3);
      this.w = w * 0.72;
      dy = -this.w * random(0, 0.12);
      gableH = this.w * random(0.55, 0.95);
    }
    for (int i = 0; i < wobble.length; i++) wobble[i] = random(-1, 1) * scene.slant;
  }

  float mirrorX(float px) {
    return mirrored ? 2 * x + w + sideW - px : px;
  }

  float[] corners(float... p) {
    for (int i = 0; i < p.length; i += 2) p[i] = mirrorX(p[i]);
    return p;
  }

  void buildFaces() {
    float left = x, right = x + w, far = right + sideW;
    float leftY = y + wobble[0], rightY = y + wobble[1];
    float bottom = bottomY;
    float flare = wobble[4] * 0.8;  // walls spread slightly toward the bottom
    roof = null;
    side = null;
    if (type == GABLE) {
      float ridgeX = left + w * 0.5 + wobble[2] * 1.5, eaveY = y + gableH;
      front = corners(left, eaveY + wobble[0], ridgeX, y, right, eaveY + wobble[1], right + flare, bottom, left - flare, bottom);
      roof = corners(ridgeX, y, ridgeX + sideW, y + dy, far, eaveY + wobble[1] + dy, right, eaveY + wobble[1]);
      side = corners(right, eaveY + wobble[1], far, eaveY + wobble[1] + dy, far + flare, bottom, right + flare, bottom);
    } else {
      if (type == SHED) leftY += gableH;
      front = corners(left, leftY, right, rightY, right + flare, bottom, left - flare, bottom);
      if (sideW > 0) side = corners(right, rightY, far, rightY + dy, far + flare, bottom, right + flare, bottom);
      if (type == TOP_VIEW) roof = corners(left, leftY, left + sideW, leftY + dy, far, rightY + dy, right, rightY);
    }
  }

  float leftEdge() {
    return x;
  }
  float rightEdge() {
    return x + w + sideW;
  }

  boolean contains(float px, float py) {
    return insidePolygon(front, px, py) || insidePolygon(side, px, py) || insidePolygon(roof, px, py);
  }
}

boolean insidePolygon(float[] p, float x, float y) {
  if (p == null) return false;
  boolean inside = false;
  for (int i = 0, j = p.length - 2; i < p.length; j = i, i += 2) {
    if ((p[i + 1] > y) != (p[j + 1] > y)
      && x < (p[j] - p[i]) * (y - p[i + 1]) / (p[j + 1] - p[i + 1]) + p[i]) inside = !inside;
  }
  return inside;
}

// Quadrilateral in which windows and doors are drawn using fractions 0..1
class Quad {
  float[] e;
  Quad(float... e) {
    this.e = e;
  }
  float px(float u, float v) {
    return lerp(lerp(e[0], e[2], u), lerp(e[6], e[4], u), v);
  }
  float py(float u, float v) {
    return lerp(lerp(e[1], e[3], u), lerp(e[7], e[5], u), v);
  }
  float[] path(float... uv) {
    float[] p = new float[uv.length];
    for (int i = 0; i < uv.length; i += 2) {
      p[i] = px(uv[i], uv[i + 1]);
      p[i + 1] = py(uv[i], uv[i + 1]);
    }
    return p;
  }
  // Rectangle, optionally with a round (1) or pointed (2) arch; archH = fraction of the height
  float[] panel(float u0, float v0, float u1, float v1, int arch, float archH) {
    if (arch == 0) return path(u0, v0, u1, v0, u1, v1, u0, v1);
    int n = 14;
    float[] uv = new float[(n + 1) * 2 + 4];
    for (int i = 0; i <= n; i++) {
      float q = i / (float) n;
      float h = arch == 1 ? sin(PI * q) : 1 - pow(abs(2 * q - 1), 1.6);
      float uu = arch == 1 ? 0.5 - 0.5 * cos(PI * q) : q;
      uv[i * 2] = lerp(u0, u1, uu);
      uv[i * 2 + 1] = v0 + archH * (1 - h);
    }
    uv[n * 2 + 2] = u1;
    uv[n * 2 + 3] = v1;
    uv[n * 2 + 4] = u0;
    uv[n * 2 + 5] = v1;
    return path(uv);
  }
}
