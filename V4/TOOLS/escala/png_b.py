#!/usr/bin/env python3
"""Hoja de contacto del escalado en formato B: una postura de Guybrush sin escalar y a 224, 192, 160, 128, 96, 64 y 40 (ampliada x4), con el resultado
exacto de escala_ref_b.py (el mismo que da el Z80). Sin PIL: escribe el PNG a mano.  Uso: png_b.py SALIDA.png [indice de postura]"""
import os
import struct
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import escala_ref_b as B


class Img:
    def __init__(self, w, h, color=(0, 0, 0)):
        self.w, self.h = w, h
        self.px = [[color] * w for _ in range(h)]

    def zoom(self, k):
        o = Img(self.w * k, self.h * k)
        o.px = [[self.px[y // k][x // k] for x in range(self.w * k)] for y in range(self.h * k)]
        return o

    def paste(self, im, x0, y0):
        for y in range(im.h):
            for x in range(im.w):
                self.px[y0 + y][x0 + x] = im.px[y][x]

    def save(self, path):
        raw = b''.join(bytes([0]) + bytes(v for p in row for v in p) for row in self.px)

        def chunk(t, d):
            return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xFFFFFFFF)
        sig = bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        open(path, 'wb').write(sig + chunk(b'IHDR', struct.pack('>IIBBBBB', self.w, self.h, 8, 2, 0, 0, 0))
                               + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))


def rgb(m):
    return tuple((255 if m >> 3 else 170) if (m >> bit) & 1 else (85 if m >> 3 else 0) for bit in (1, 2, 0))


def render(res, k=4):
    cwo, cho = res[0], res[1]
    im = Img(cwo * 8, cho * 8, (40, 40, 48))
    for cy in range(cho):
        for cx in range(cwo):
            base = 2 + 40 * (cy * cwo + cx)
            for r in range(8):
                for c in range(8):
                    if (res[base + 32 + r] >> (7 - c)) & 1:
                        b = res[base + 4 * r + c // 2]
                        im.px[cy * 8 + r][cx * 8 + c] = rgb((b >> 4) if c % 2 == 0 else (b & 15))
    return im.zoom(k)


def main():
    frames = B.frames_of(1)
    blob, offs = B.make_blob(frames)
    idx = int(sys.argv[2]) if len(sys.argv) > 2 else 0
    fr = B.parse_frame(blob, offs[idx])
    cells = {c[0]: c for c in fr[4]}
    out = bytearray([fr[2], fr[3]])
    for cy in range(fr[3]):
        for cx in range(fr[2]):
            if (cx | cy << 4) in cells:
                _, cell, shape = cells[cx | cy << 4]
            else:
                cell, shape = bytes(32), bytes(8)
            out += bytes(cell) + bytes(shape)
    imgs = [render(bytes(out))]
    for s in (224, 192, 160, 128, 96, 64, 40):
        res, _ = B.scale_frame(fr, s, s)
        imgs.append(render(res))
    W = sum(i.w for i in imgs) + 12 * (len(imgs) + 1)
    H = max(i.h for i in imgs) + 24
    sheet = Img(W, H, (20, 20, 28))
    x = 12
    for im in imgs:
        sheet.paste(im, x, 12)
        x += im.w + 12
    sheet.save(sys.argv[1])
    print('escrito', sys.argv[1], W, H)


if __name__ == '__main__':
    main()
