#!/usr/bin/env python3
"""Erzeugt das App-Symbol (Sucher-Rahmen mit Punkt, Bernstein auf Graphit) für alle Plattformen. Nur Standardbibliothek."""
import struct, zlib, pathlib

BG, FG = (0x19, 0x19, 0x1B), (0xE8, 0xA3, 0x3D)

def rbox(x, y, cx, cy, hw, hh, r):
    dx, dy = abs(x - cx) - (hw - r), abs(y - cy) - (hh - r)
    return (max(dx, 0) ** 2 + max(dy, 0) ** 2) ** 0.5 + min(max(dx, dy), 0) - r

def png(size, rand=0.0, radius=0.0, inhalt=1.0):
    """rand: freier Rand ums Quadrat; radius: Eckenrundung; inhalt: Größe der Zeichnung (alles relativ)."""
    rows = bytearray()
    aa = 1.0 / size
    s = inhalt * (1 - 2 * rand)
    aussen, dicke, laenge = 0.30 * s, 0.062 * s, 0.17 * s
    for j in range(size):
        rows.append(0)
        y = (j + 0.5) / size
        for i in range(size):
            x = (i + 0.5) / size
            a = min(max(0.5 - rbox(x, y, .5, .5, .5 - rand, .5 - rand, radius) / aa, 0), 1)
            d = rbox(x, y, .5, .5, 0.085 * s, 0.085 * s, 0.085 * s)  # Punkt
            # vier Sucher-Ecken
            for sx in (-1, 1):
                for sy in (-1, 1):
                    ex, ey = .5 + sx * aussen, .5 + sy * aussen
                    d = min(d,
                            rbox(x, y, ex - sx * laenge / 2, ey - sy * dicke / 2, laenge / 2, dicke / 2, dicke / 2),
                            rbox(x, y, ex - sx * dicke / 2, ey - sy * laenge / 2, dicke / 2, laenge / 2, dicke / 2))
            f = min(max(0.5 - d / aa, 0), 1)
            rows += bytes(round(BG[k] + (FG[k] - BG[k]) * f) for k in range(3)) + bytes((round(a * 255),))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b""))

def schreibe(pfad, daten):
    pathlib.Path(pfad).write_bytes(daten)

def ico(groessen):
    bilder = [png(g, radius=0.18) for g in groessen]
    kopf, offset = struct.pack("<HHH", 0, 1, len(groessen)), 6 + 16 * len(groessen)
    for g, b in zip(groessen, bilder):
        kopf += struct.pack("<BBBBHHII", g % 256, g % 256, 0, 0, 1, 32, len(b), offset)
        offset += len(b)
    return kopf + b"".join(bilder)

if __name__ == "__main__":
    for g in (192, 512):
        schreibe(f"web/icons/Icon-{g}.png", png(g))                      # iOS rundet selbst
        schreibe(f"web/icons/Icon-maskable-{g}.png", png(g, inhalt=0.8))
    schreibe("web/favicon.png", png(64, radius=0.18))
    for g in (16, 32, 64, 128, 256, 512, 1024):                          # macOS: Rand und Rundung selbst
        schreibe(f"macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_{g}.png", png(g, rand=0.098, radius=0.18))
    schreibe("windows/runner/resources/app_icon.ico", ico((16, 32, 48, 256)))
    for name, g in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
        schreibe(f"android/app/src/main/res/mipmap-{name}/ic_launcher.png", png(g, radius=0.18))
    print("Symbole erzeugt")
