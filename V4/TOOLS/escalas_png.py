#!/usr/bin/env python3
"""escalas_png.py: una postura del ego (traje 1) a varias escalas: fila de arriba lo que deja el Z80 (overlay F), fila de abajo la referencia (escala_ref_b, tablas de ScummVM).
Uso: escalas_png.py salida.png [fotograma] [escala ...]   (TS_PROBEPAL opcional). Escala 255 = sin escalar."""
import os, subprocess, sys, zlib, struct
HERE = os.path.dirname(os.path.abspath(__file__))
out = sys.argv[1]
fr = int(sys.argv[2]) if len(sys.argv) > 2 else 1
scales = [int(v) for v in sys.argv[3:]] or [255, 224, 192, 160, 128, 96, 64, 32]
ENG = os.path.join(HERE, '..', '..', 'V3', 'ENGINE')
EGA = [(0, 0, 0), (0, 0, 170), (0, 170, 0), (0, 170, 170), (170, 0, 0), (170, 0, 170), (170, 85, 0), (170, 170, 170),
       (85, 85, 85), (85, 85, 255), (85, 255, 85), (85, 255, 255), (255, 85, 85), (255, 85, 255), (255, 255, 85), (255, 255, 255)]
E2C = [0, 1, 4, 5, 2, 3, 6, 7, 8, 9, 12, 13, 10, 11, 14, 15]
DIRS = [3, 2]                     # angulo 0 (derecha) y 180 (izquierda)
tdir = os.path.join(ENG, 'test')
ANGS = {0: 270, 1: 90, 2: 180, 3: 0}


def render(sprites, W=64, H=80, ox=32, oy=0):
    """sprites (x, y, tr, mask, cell) -> imagen W x H (fondo gris azulado); x,y de sprite - 32 + origen de dibujo."""
    img = [[(40, 40, 60)] * W for _ in range(H)]
    for x, y, tr, mask, cell in sprites:
        m = bytes.fromhex(mask)
        c = bytes.fromhex(cell)
        for r in range(8):
            for col in range(8):
                if not (m[r] >> (7 - col)) & 1:
                    continue
                b = c[r * 4 + col // 2]
                n = (b >> 4) if col % 2 == 0 else (b & 15)
                if n == tr:
                    continue
                px, py = x - 32 + col - 160 + ox, y - 32 + r - 100 + oy
                if 0 <= px < W and 0 <= py < H:
                    img[py][px] = EGA[E2C[n]]
    return img


def png(rows, path, z=4):
    h, w = len(rows), len(rows[0])
    raw = b''.join(b'\x00' + b''.join(bytes(p) * 1 for p in sum(([px] * z for px in row), [])) for row in rows for _ in range(z))
    def ch(t, d):
        c = struct.pack('>I', len(d)) + t + d
        return c + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + ch(b'IHDR', struct.pack('>IIBBBBB', w * z, h * z, 8, 2, 0, 0, 0)) + ch(b'IDAT', zlib.compress(raw)) + ch(b'IEND', b''))


def main():
    cols_z80, cols_ref = [], []
    for sc in scales:
        env = dict(os.environ, TS_PROBESC='%d,%d' % (sc, sc))
        # referencia: test_scale.expected con esa escala
        r = subprocess.run([sys.executable, '-I', os.path.join(HERE, '_escalas_one.py'), str(fr), str(sc)], capture_output=True, text=True, env=env)
        if r.returncode:
            print(r.stderr[-800:]); sys.exit(1)
        z80, ref = eval(r.stdout)
        cols_z80.append(z80)
        cols_ref.append(ref)
    W, H = 60, 70
    rows = []
    for name, cols in (('z80', cols_z80), ('ref', cols_ref)):
        for d in range(len(DIRS)):
            band = [[(0, 0, 0)] * 0 for _ in range(H)]
            for k, sc in enumerate(scales):
                im = render(cols[k][d], W, H, 30, 55)
                for y in range(H):
                    band[y] += im[y] + [(255, 255, 255)]
            rows += band + [[(255, 255, 255)] * len(band[0])]
    png(rows, out, 3)
    print('escalas', scales, '-> filas: Z80 dcha, Z80 izda, ref dcha, ref izda')


main()
