// Paper formats, rendering at any resolution, PNG with embedded dpi value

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

// Final file size in mm, including bleed
float[] paperMM() {
  float w = 297, h = 420;
  if (FORMAT.equals("A5")) { w = 148; h = 210; }
  else if (FORMAT.equals("A4")) { w = 210; h = 297; }
  else if (FORMAT.equals("A3")) { w = 297; h = 420; }
  else if (FORMAT.equals("A2")) { w = 420; h = 594; }
  else if (FORMAT.equals("A1")) { w = 594; h = 841; }
  else if (FORMAT.indexOf('x') > 0) {
    String[] t = split(FORMAT, 'x');
    w = parseFloat(t[0]) * 10;
    h = parseFloat(t[1]) * 10;
  } else println("Unknown format " + FORMAT + ", using A3");
  w += 2 * BLEED_MM;
  h += 2 * BLEED_MM;
  return LANDSCAPE ? new float[] { h, w } : new float[] { w, h };
}

String imageId() {
  return "s" + SEED + "_style" + STYLE + "_" + PALETTES[PALETTE].name + "_" + FORMAT + (LANDSCAPE ? "_landscape" : "");
}

// runs via thread() so the window stays responsive
void savePrint() {
  try {
    Scene sc = scene;
    String name = "prints/city_" + imageId() + "_" + DPI + "dpi.png";
    float[] mm = paperMM();
    int t0 = millis();
    BufferedImage img = renderScene(sc, round(mm[0] / 25.4 * DPI), round(mm[1] / 25.4 * DPI));
    File target = new File(sketchPath(name));
    target.getParentFile().mkdirs();
    writePng(img, target, DPI);
    println("Saved: " + target + "  (" + img.getWidth() + " x " + img.getHeight()
      + " px, " + (millis() - t0) / 1000 + " s)");
  }
  catch (OutOfMemoryError e) {
    println("Out of memory: raise the maximum memory in File > Preferences, or lower DPI.");
  }
  catch (Exception e) {
    println("Saving failed: " + e);
  }
  saving = false;
}

// Draws the scene in horizontal strips, one per processor core.
BufferedImage renderScene(final Scene sc, final int pw, final int ph) {
  final BufferedImage img = new BufferedImage(pw, ph, BufferedImage.TYPE_INT_RGB);
  final int[] px = ((DataBufferInt) img.getRaster().getDataBuffer()).getData();
  java.util.Arrays.fill(px, 0xFFFFFF);
  final int margin = round(MARGIN_MM / paperMM()[0] * pw);
  final int artW = pw - 2 * margin, artH = ph - 2 * margin;
  final float s = artW / sc.W;
  int n = constrain(Runtime.getRuntime().availableProcessors(), 1, 8);
  Thread[] threads = new Thread[n];
  for (int i = 0; i < n; i++) {
    final int y0 = (int) ((long) artH * i / n), y1 = (int) ((long) artH * (i + 1) / n);
    threads[i] = new Thread() {
      public void run() {
        if (y1 <= y0) return;
        BufferedImage strip = img.getSubimage(margin, margin + y0, artW, y1 - y0);
        Graphics2D g = strip.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_STROKE_CONTROL, RenderingHints.VALUE_STROKE_PURE);
        g.translate(0, -y0);
        g.scale(s, s);
        for (PaintJob a : sc.jobs) {
          g.setPaint(a.paint);
          g.fill(a.shape);
        }
        g.dispose();
        applyPaperTexture(px, pw, margin, y0, y1, artW, s, sc.style);
      }
    };
    threads[i].start();
  }
  try {
    for (Thread f : threads) f.join();
  }
  catch (InterruptedException e) {
    println("Rendering interrupted");
  }
  return img;
}

void writePng(BufferedImage img, File target, int dpi) throws IOException {
  ImageWriter writer = ImageIO.getImageWritersByFormatName("png").next();
  ImageWriteParam param = writer.getDefaultWriteParam();
  IIOMetadata meta = writer.getDefaultImageMetadata(ImageTypeSpecifier.createFromRenderedImage(img), param);
  String perMeter = str(round(dpi / 0.0254));
  IIOMetadataNode phys = new IIOMetadataNode("pHYs");
  phys.setAttribute("pixelsPerUnitXAxis", perMeter);
  phys.setAttribute("pixelsPerUnitYAxis", perMeter);
  phys.setAttribute("unitSpecifier", "meter");
  IIOMetadataNode root = new IIOMetadataNode("javax_imageio_png_1.0");
  root.appendChild(phys);
  meta.mergeTree("javax_imageio_png_1.0", root);
  target.delete();
  ImageOutputStream out = ImageIO.createImageOutputStream(target);
  try {
    writer.setOutput(out);
    writer.write(null, new IIOImage(img, null, meta), param);
  }
  finally {
    out.close();
    writer.dispose();
  }
}
