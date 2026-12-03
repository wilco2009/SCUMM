#!/usr/bin/env python3
"""Referencia en Python del escalado de una postura de traje (prueba de coste del Z80, ESTUDIO_ESCALA.md).

Lee un blob de traje de SCUMM (formato de costume2.costume_blob: fotogramas de celdas de 8x8 con pixel, mascara y color por fila) y lo escala
como ScummVM, BORRANDO columnas y filas segun smallCostumeScaleTable (costume.cpp): una columna c se conserva si tabla[(xi0 + c) & 255] < escalaX;
una fila r, si tabla[(yi0 + r) & 255] < escalaY. Las celdas de salida se rellenan juntando los bits conservados de cada fila (pext).
Color de una fila de celda de salida: el de la celda de origen (con algun pixel opaco en esa fila) cuyo punto medio de bits cae en ella (la ultima).

Salida (igual que el Z80): cw', ch' y, por celda en orden de filas, 24 bytes: color[8], pixel[8], mascara[8].

Uso:  escala_ref.py BLOB.bin [escalas...]      imprime las posturas y, con --export DIR, escribe los casos de prueba para el arnes.
"""
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TAB = open(os.path.join(HERE, 'scaletab.bin'), 'rb').read()


def parse_blob(b):
    """Devuelve {offset del fotograma: (dx, dy, cw, ch, [(pos, pix[8], mask[8], col[8], idx)])} y la tabla del fondo."""
    na = b[0]
    tab = struct.unpack_from('<H', b, 1)[0]
    offs = [struct.unpack_from('<H', b, 3 + 2 * a)[0] for a in range(na)]
    frames = {}
    for o in offs:
        if not o:
            continue
        ns = b[o] & 0x7F
        for s in range(ns):
            fo = struct.unpack_from('<H', b, o + 1 + 2 * s)[0]
            if fo == 0xFFFF or fo in frames:
                continue
            dx, dy, cw, ch, n = struct.unpack_from('<bbBBB', b, fo)
            cells = []
            for k in range(n):
                pos, idx = b[fo + 5 + 2 * k], b[fo + 6 + 2 * k]
                ro = struct.unpack_from('<H', b, tab + 2 * idx)[0]
                fl = b[ro]
                pix = list(b[ro + 1:ro + 9])
                p = ro + 9
                if fl & 1:
                    mask = [0xFF] * 8
                else:
                    mask = list(b[p:p + 8])
                    p += 8
                col = [b[p]] * 8 if fl & 2 else list(b[p:p + 8])
                cells.append((pos, pix, mask, col, idx))
            frames[fo] = (dx, dy, cw, ch, cells)
    return frames


def pext(v, k):
    out = 0
    for j in range(7, -1, -1):
        if (k >> j) & 1:
            out = (out << 1) | ((v >> j) & 1)
    return out


def scale_frame(fr, sx, sy, xi0=0, yi0=0):
    dx, dy, cw, ch, cells = fr
    keepx = [1 if TAB[(xi0 + c) & 255] < sx else 0 for c in range(8 * cw)]
    keepy = [1 if TAB[(yi0 + r) & 255] < sy else 0 for r in range(8 * ch)]
    K = [sum(keepx[8 * cx + j] << (7 - j) for j in range(8)) for cx in range(cw)]
    cnt = [bin(k).count('1') for k in K]
    pref = [0]
    for c in cnt:
        pref.append(pref[-1] + c)
    wout, rowmap, hout = pref[cw], [], 0
    for r in range(8 * ch):
        if keepy[r]:
            rowmap.append(hout)
            hout += 1
        else:
            rowmap.append(None)
    cwo, cho = (wout + 7) // 8, (hout + 7) // 8
    pixo = [[0] * cwo for _ in range(8 * cho)]
    masko = [[0] * cwo for _ in range(8 * cho)]
    colo = [[0] * cwo for _ in range(8 * cho)]
    for pos, pix, mask, col, _ in cells:
        cx, cy = pos & 15, pos >> 4
        n = cnt[cx]
        if not n:
            continue
        po = pref[cx]
        b = po & 7
        sh = 16 - b - n
        mid = (po + (n >> 1)) >> 3
        for i in range(8):
            orow = rowmap[cy * 8 + i]
            if orow is None:
                continue
            P, M = pext(pix[i], K[cx]), pext(mask[i], K[cx])
            for arr, v in ((pixo, P), (masko, M)):
                w = v << sh
                arr[orow][po >> 3] |= (w >> 8) & 255
                if (po >> 3) + 1 < cwo:
                    arr[orow][(po >> 3) + 1] |= w & 255
            if M:
                colo[orow][mid] = col[i]
    out = bytearray([cwo, cho])
    for cy in range(cho):
        for cx in range(cwo):
            out += bytes(colo[cy * 8 + r][cx] for r in range(8))
            out += bytes(pixo[cy * 8 + r][cx] for r in range(8))
            out += bytes(masko[cy * 8 + r][cx] for r in range(8))
    return bytes(out), (wout, hout)


def main():
    a = sys.argv[1:]
    exp = None
    if '--export' in a:
        i = a.index('--export')
        exp = a[i + 1]
        del a[i:i + 2]
    blob = open(a[0], 'rb').read()
    scales = [int(x) for x in a[1:]] or [224, 192, 160, 128, 96, 64, 40]
    frames = parse_blob(blob)
    print('%d fotogramas distintos' % len(frames))
    cases = []
    for fo, fr in sorted(frames.items()):
        for s in scales:
            res, (w, h) = scale_frame(fr, s, s)
            cases.append((fo, s, res))
    if exp:
        os.makedirs(exp, exist_ok=True)
        open(os.path.join(exp, 'blob.bin'), 'wb').write(blob)
        open(os.path.join(exp, 'scaletab.bin'), 'wb').write(TAB)
        with open(os.path.join(exp, 'casos.txt'), 'w') as f:
            for fo, s, res in cases:
                f.write('%d %d %s\n' % (fo, s, res.hex()))
        print('escrito', exp, len(cases), 'casos')
    else:
        for fo, fr in sorted(frames.items())[:3]:
            for s in scales:
                res, (w, h) = scale_frame(fr, s, s)
                print('fotograma @%d (%d x %d celdas, %d con datos) escala %3d -> %d x %d px, %d x %d celdas' % (fo, fr[2], fr[3], len(fr[4]), s, w, h, res[0], res[1]))
    return 0


if __name__ == '__main__':
    sys.exit(main())
