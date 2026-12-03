#!/usr/bin/env python3
"""dump2png.py volcado.bin salida.png [x2]: la pantalla HiRes 8x1 (bitmap en $A000, atributos en $C000, de la memoria logica del volcado de test_scumm) a PNG.
Papel = nibble alto, tinta = nibble bajo del atributo, en codigos de Chroma (el EGA con el 6 y el 12... permutados: ega2chroma es su propia inversa)."""
import os
import struct
import sys
import zlib

E2C = [0, 1, 4, 5, 2, 3, 6, 7, 8, 9, 12, 13, 10, 11, 14, 15]
EGA = [(0, 0, 0), (0, 0, 170), (0, 170, 0), (0, 170, 170), (170, 0, 0), (170, 0, 170), (170, 85, 0), (170, 170, 170),
       (85, 85, 85), (85, 85, 255), (85, 255, 85), (85, 255, 255), (255, 85, 85), (255, 85, 255), (255, 255, 85), (255, 255, 255)]


def main():
    d = open(sys.argv[1], 'rb').read()
    lg = d[65536:131072]
    scale = int(sys.argv[3]) if len(sys.argv) > 3 else 2
    W, H = 256, 192
    rows = []
    for y in range(H):
        line = []
        for c in range(32):
            b = lg[0xA000 + y * 32 + c]
            a = lg[0xC000 + y * 32 + c]
            ink, paper = EGA[E2C[a & 15]], EGA[E2C[a >> 4]]
            for bit in range(8):
                line.append(ink if (b >> (7 - bit)) & 1 else paper)
        line = [p for p in line for _ in range(scale)]
        for _ in range(scale):
            rows.append(line)
    raw = b''.join(b'\0' + bytes(c for px in r for c in px) for r in rows)

    def chunk(t, dd):
        c = struct.pack('>I', len(dd)) + t + dd
        return c + struct.pack('>I', zlib.crc32(t + dd) & 0xFFFFFFFF)
    open(sys.argv[2], 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', W * scale, H * scale, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))


main()
