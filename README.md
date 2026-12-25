# Stadtlandschaft

Generative cityscapes as high-resolution art prints, built as a Processing sketch. *Stadtlandschaft* is German for cityscape.

| Style 1: old town | Style 2: hill village |
| --- | --- |
| ![Old town](images/old-town.jpg) | ![Hill village](images/hill-village.jpg) |

## Getting started

Open `Stadtlandschaft/Stadtlandschaft.pde` in [Processing 4](https://processing.org/download) and run it. No extra libraries are needed.

| Key | Action |
| --- | --- |
| Space | new image |
| `Z` | previous image |
| `1` / `2` | old town / hill village style |
| `P` | next palette (Fiesta, Sun, Night, Pastel) |
| `S` | save print file to `Stadtlandschaft/prints` |
| `V` | save preview |
| `H` | toggle key help |

## Settings

The top of `Stadtlandschaft.pde` holds the paper format (A5 to A1, 30x40, 40x50, 50x70 or a custom size in cm), landscape orientation, dpi, white margin and bleed, plus tuning values for house size, slant, brush strokes and paper texture.

Seed, style, palette and format are part of every print file name. The same values and tuning always produce the same image. Print files are PNGs in sRGB.

## Structure

| File | Content |
| --- | --- |
| `Stadtlandschaft.pde` | settings, window, keys |
| `Scene.pde` | house layout, shadows, windows, doors, stairs, poles |
| `House.pde` | geometry of the house types |
| `Painting.pde` | brush strokes and paper texture |
| `Colors.pde` | palettes |
| `Print.pde` | formats, rendering, PNG export |
