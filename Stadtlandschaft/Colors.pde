// Palettes. Each house color is a pair: the wall is painted as a blend from the first to the second.

class Palette {
  String name;
  int[][] walls;
  int[] glass, frames, doors;
  int skyTop, skyBottom;
  Palette(String name, int[][] walls, int[] glass, int[] frames, int[] doors, int skyTop, int skyBottom) {
    this.name = name;
    this.walls = walls;
    this.glass = glass;
    this.frames = frames;
    this.doors = doors;
    this.skyTop = skyTop;
    this.skyBottom = skyBottom;
  }
}

Palette[] PALETTES = {
  new Palette("Fiesta", new int[][] {
    { #F0641E, #D93A18 }, { #EE5A1C, #F28A22 }, { #DE2A1E, #B81A24 }, { #F7A51E, #EE7A1A },
    { #FAC81E, #F2A01C }, { #F7E6B4, #EFCB86 }, { #F0ECE6, #C9CCD2 }, { #9AD4E6, #4FA3CC },
    { #6DBADB, #2E83BC }, { #2A76B4, #174A8C }, { #1D4C94, #14295C }, { #18264A, #0E1428 },
    { #1C1C28, #101018 }, { #1F8A92, #125A68 }, { #35AE86, #1C7F78 }, { #F28CB8, #E0609C },
    { #E23A56, #C01F40 }, { #F4AC66, #EE7E3C }, { #F26A1C, #E2451A }, { #F9B62A, #F08420 },
    { #E8432A, #C4241E }
    }, new int[] { #A9BDBE, #7F9DA8, #3E626A, #24434A, #5FA9C4, #B9B4B4 },
    new int[] { #E9DFC8, #CFC6B4, #F3EEE2, #B5603A },
    new int[] { #7E3218, #2E86C4, #A32A1C, #24406E, #C9C2B8 }, #7FB6D2, #CFE4EA),
  new Palette("Sun", new int[][] {
    { #F8B21C, #F08A1A }, { #FBD02A, #F3A81E }, { #F79A2C, #EE6A1E }, { #EE4A1E, #C9201C },
    { #D3201C, #8E1218 }, { #F6C27A, #EFA04C }, { #C6D534, #8FBF3A }, { #9CC83C, #4FA24A },
    { #46B8BE, #238A9C }, { #3A8CC4, #1F5C9E }, { #2A56A8, #2B3A80 }, { #A8308A, #6E2070 },
    { #F07AB4, #DC4C94 }, { #F1E8D2, #CFD0BE }, { #A9D0C6, #6FB0AE },
    { #F9A31E, #F0701C }, { #E8481E, #B81C1C }, { #FAC024, #F4901E }
    }, new int[] { #55607A, #2C2F4E, #6D86B6, #3A2434, #7C8794, #2A3850 },
    new int[] { #84747A, #B0651E, #6A5A66, #D07A24 },
    new int[] { #7A3C1C, #4A7FB4, #3A1E28, #A8561E }, #5FA8CE, #CBE3E8),
  new Palette("Night", new int[][] {
    { #22386E, #141F46 }, { #2C5690, #1A3260 }, { #1A2142, #0E1228 }, { #3C2C66, #221A44 },
    { #6A2C68, #3C1A48 }, { #1F6474, #123E52 }, { #A8324C, #64203E }, { #D8642E, #8E3436 },
    { #3E7A9C, #234E74 }, { #54608C, #2E3860 }, { #8E94B4, #565E88 }
    }, new int[] { #FFD36A, #FBB648, #F8E3A0, #2A3A5C, #1C2744, #FFC85A },
    new int[] { #A79AA0, #5C5470, #D8B888 },
    new int[] { #E89A3C, #2A1C34, #6A2A30 }, #101A40, #4A4A80),
  new Palette("Pastel", new int[][] {
    { #F4C6B4, #E8A08E }, { #F8E2B0, #EFC88C }, { #CFE3D2, #9CC4B0 }, { #BFDCE6, #8DB8CE },
    { #F2EEE4, #D6D0C8 }, { #E6B8C8, #CC8CA8 }, { #C8BEDC, #9C90C0 }, { #E8A078, #D07C5C },
    { #7FA8B8, #557F98 }, { #5C6A88, #3E4A68 }, { #B8C48C, #90A468 }
    }, new int[] { #8FA6B0, #64808E, #B8C8CC, #4A6070 },
    new int[] { #FAF4E8, #D8CCBC, #A88C7C },
    new int[] { #9C6048, #6A88A0, #C07868 }, #A8CCDC, #EAF0EC)
};

int channel(float v) {
  return v < 0 ? 0 : v > 255 ? 255 : (int) v;
}

int mix(int a, int b, float t) {
  float r = ((a >> 16) & 255) * (1 - t) + ((b >> 16) & 255) * t;
  float g = ((a >> 8) & 255) * (1 - t) + ((b >> 8) & 255) * t;
  float bl = (a & 255) * (1 - t) + (b & 255) * t;
  return 0xFF000000 | channel(r) << 16 | channel(g) << 8 | channel(bl);
}

// Shadows of cold colors shift toward violet blue, those of yellow and orange toward rust red.
// This keeps the shaded sides colorful instead of gray.
int darker(int c, float t) {
  float warmth = constrain((((c >> 16) & 255) - (c & 255) - 50) / 130.0, 0, 1);
  return mix(c, mix(#170F2A, #6E1606, warmth * (1 - 0.45 * t)), t);
}

int lighter(int c, float t) {
  return mix(c, #FFF3D8, t);
}

float colorDistance(int a, int b) {
  float r = ((a >> 16) & 255) - ((b >> 16) & 255);
  float g = ((a >> 8) & 255) - ((b >> 8) & 255);
  float bl = (a & 255) - (b & 255);
  return sqrt(r * r * 0.5 + g * g + bl * bl * 0.4);
}

int pick(int[] list) {
  return list[(int) random(list.length)];
}
