// The brush computes every pixel from its position on the paper, not from the
// resolution. Preview and print therefore show the same image, the print just finer.

import java.awt.Paint;
import java.awt.PaintContext;
import java.awt.Rectangle;
import java.awt.Shape;
import java.awt.geom.AffineTransform;
import java.awt.geom.Rectangle2D;
import java.awt.image.ColorModel;
import java.awt.image.Raster;
import java.awt.image.WritableRaster;

class PaintJob {
  Shape shape;
  Paint paint;
  PaintJob(Shape shape, Paint paint) {
    this.shape = shape;
    this.paint = paint;
  }
}

// Fast value noise, 0..1, without shared state (multiple threads!)
float lattice(int x, int y) {
  int h = x * 374761393 + y * 668265263;
  h = (h ^ (h >>> 13)) * 1274126177;
  return ((h ^ (h >>> 16)) & 0xFFFF) / 65535.0;
}

float valueNoise(float x, float y) {
  int xi = (int) Math.floor(x), yi = (int) Math.floor(y);
  float fx = x - xi, fy = y - yi;
  fx = fx * fx * (3 - 2 * fx);
  fy = fy * fy * (3 - 2 * fy);
  float a = lattice(xi, yi), b = lattice(xi + 1, yi);
  float c = lattice(xi, yi + 1), d = lattice(xi + 1, yi + 1);
  float top = a + (b - a) * fx, bottom = c + (d - c) * fx;
  return top + (bottom - top) * fy;
}

// fades out structures that would be finer than one pixel
float visibility(float period, float s) {
  return constrain((period * s - 1) / 2, 0, 1);
}

class Brush implements Paint {
  int a, b;                      // gradient from a to b
  float alphaA = 1, alphaB = 1;  // opacity at both ends
  float x0, y0, x1, y1;          // gradient axis
  float blotch = 0, streak = 0;
  float angle = HALF_PI;         // direction of the brush strokes
  float offset = random(1000);   // separate noise region per surface

  Brush(int a, int b, float x0, float y0, float x1, float y1) {
    this.a = a;
    this.b = b;
    this.x0 = x0;
    this.y0 = y0;
    this.x1 = x1;
    this.y1 = y1;
  }
  Brush(int a) {
    this(a, a, 0, 0, 0, 1);
  }
  Brush opacity(float alphaA, float alphaB) {
    this.alphaA = alphaA;
    this.alphaB = alphaB;
    return this;
  }
  Brush paint(float blotch, float streak, float angle) {
    this.blotch = blotch * BRUSH;
    this.streak = streak * BRUSH;
    this.angle = angle;
    return this;
  }
  public int getTransparency() {
    return java.awt.Transparency.TRANSLUCENT;
  }
  public PaintContext createContext(ColorModel cm, Rectangle r, Rectangle2D u, AffineTransform t, RenderingHints h) {
    return new BrushContext(this, t);
  }
}

class BrushContext implements PaintContext {
  Brush p;
  float s, tx, ty;
  WritableRaster raster;
  BrushContext(Brush p, AffineTransform t) {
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
    int stride = raster.getWidth();
    int[] z = ((DataBufferInt) raster.getDataBuffer()).getData();
    float gx = p.x1 - p.x0, gy = p.y1 - p.y0;
    float l2 = max(gx * gx + gy * gy, 0.0001);
    gx /= l2;
    gy /= l2;
    float co = cos(p.angle), si = sin(p.angle);
    int ar = (p.a >> 16) & 255, ag = (p.a >> 8) & 255, ab = p.a & 255;
    int br = (p.b >> 16) & 255, bg = (p.b >> 8) & 255, bb = p.b & 255;
    boolean painterly = p.blotch > 0 || p.streak > 0;
    float fine = 0.8 * visibility(1.8, s), hair = 0.55 * visibility(0.7, s);
    for (int j = 0; j < h; j++) {
      float y = (py + j + 0.5 - ty) / s;
      for (int i = 0; i < w; i++) {
        float x = (px + i + 0.5 - tx) / s;
        float t = (x - p.x0) * gx + (y - p.y0) * gy;
        float m = 1;
        if (painterly) {
          float u = x * co + y * si + p.offset * 7, v = y * co - x * si + p.offset * 3;
          float cloud = valueNoise(x / 85 + p.offset, y / 85) * 0.65 + valueNoise(x / 32, y / 32 + p.offset) * 0.35 - 0.5;
          float stroke = valueNoise(u / 95, v / 7) - 0.5;
          t += cloud * 0.9 + stroke * 0.28;
          float bristles = stroke;
          if (fine > 0) bristles += fine * (valueNoise(u / 48, v / 1.8) - 0.5);
          if (hair > 0) bristles += hair * (valueNoise(u / 26, v / 0.7) - 0.5);
          m += p.blotch * 2 * (valueNoise(x / 46 + 9, y / 46 + p.offset) - 0.5) + p.streak * 2 * bristles;
        }
        t = t < 0 ? 0 : t > 1 ? 1 : t;
        if (painterly) t = t * t * (3 - 2 * t);
        int al = (int) ((p.alphaA + (p.alphaB - p.alphaA) * t) * 255 + 0.5);
        z[j * stride + i] = al << 24
          | channel((ar + (br - ar) * t) * m) << 16
          | channel((ag + (bg - ag) * t) * m) << 8
          | channel((ab + (bb - ab) * t) * m);
      }
    }
    return raster;
  }
}

// Embossed watercolor paper (style 1) or fine canvas (style 2), lit from the top left
float paperHeight(float x, float y, int style, float s) {
  if (style == 1)
    return valueNoise(x / 5.5, y / 5.5) + 0.55 * valueNoise(x / 2.6 + 40, y / 2.6) + 0.3 * visibility(1.1, s) * valueNoise(x / 1.1, y / 1.1 + 70);
  return 0.35 * valueNoise(x / 14, y / 1.5) + 0.35 * valueNoise(x / 1.5, y / 14) + 0.3 * valueNoise(x / 3, y / 3);
}

void applyPaperTexture(int[] px, int pw, int margin, int y0, int y1, int artW, float s, int style) {
  float strength = PAPER * (style == 1 ? 0.115 : 0.06) * visibility(style == 1 ? 4 : 3, s);
  if (strength <= 0) return;
  float d = style == 1 ? 1.1 : 0.6;
  for (int j = y0; j < y1; j++) {
    int k = (margin + j) * pw + margin;
    float y = j / s;
    for (int i = 0; i < artW; i++, k++) {
      float x = i / s;
      float m = 1 + strength * (paperHeight(x + d, y + d, style, s) - paperHeight(x - d, y - d, style, s));
      int c = px[k];
      px[k] = channel(((c >> 16) & 255) * m + (m - 1) * 25) << 16
        | channel(((c >> 8) & 255) * m + (m - 1) * 25) << 8
        | channel((c & 255) * m + (m - 1) * 25);
    }
  }
}
