#!/usr/bin/env python3
"""Referencia en Python del escalado en FORMATO B (sprites de 4 bpp: celda de 32 bytes, 8 filas de 4 bytes, nibble alto = pixel de la izquierda,
mas 8 bytes de forma) para la prueba de coste del Z80 (ESTUDIO_ESCALA.md, seccion 8).

Genera las posturas de un traje de Monkey con costume3 (como split_blobs, sin escala) y las trocea en celdas de 4 bpp con costume2.cells4; las escala
BORRANDO columnas y filas con smallCostumeScaleTable (como escala_ref.py: mismas columnas y filas conservadas); y escribe el blob de prueba y los casos
con su resultado exacto.

Blob de prueba: byte 0 = 0, u16 en 1 = desplazamiento de la tabla del fondo de celdas, los fotogramas (s8 dx, s8 dy, u8 cw, u8 ch, u8 n, n x (pos, indice)),
la tabla de u16 y los registros del fondo: 32 bytes de pixeles y 8 de forma (40 bytes, sin banderas).
Resultado: cw', ch' y, por celda en orden de filas, 40 bytes: pixeles[32] y forma[8].

Uso:  escala_ref_b.py TRAJE [--export DIR] [escalas...]       (desde SCUMM/V4/TOOLS/escala; TRAJE = numero de traje de Monkey, 1 = Guybrush)
"""
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', '..', '..', 'V3', 'TOOLS'))
sys.path.insert(0, os.path.join(HERE, '..', '..', '..', 'V2', 'TOOLS'))
import costume3 as C3        # noqa: E402
import costume2 as C2        # noqa: E402
import lfl2gfx as L          # noqa: E402
import scumm3res as R        # noqa: E402

TAB = open(os.path.join(HERE, 'scaletab.bin'), 'rb').read()
MONKEY = os.path.join(HERE, '..', '..', 'Monkey Island')


def frames_of(cid, walk=2):
    ix = R.Index(MONKEY)
    cost = C3.load_costume(ix.resource('costume', cid))
    emap = L.default_map({})
    cls = {C3.INIT: 'init', C3.WALK: 'walk', C3.STAND: 'stand', C3.TALK_START: 'talk', C3.TALK_STOP: 'talk'}
    poses = C3.costume_poses(cost, cls, [], walk=walk)
    em = C2.emap_of(cost, emap)
    out, seen = [], set()
    for anim in sorted(poses):
        for parts in poses[anim]:
            fr = C2.cells4(parts, em)
            if fr is None:
                continue
            gx, gy, cw, ch, cells = fr
            key = (gx, gy, cw, ch, tuple((p, bytes(c), bytes(s)) for p, c, s in cells))
            if key in seen:
                continue
            seen.add(key)
            out.append(fr)
    return out


def make_blob(frames):
    body, offs, recs, rec_id = bytearray(), [], [], {}
    for gx, gy, cw, ch, cells in frames:
        offs.append(3 + len(body))
        body += struct.pack('<bbBBB', max(-128, min(127, gx)), max(-128, min(127, gy)), cw, ch, len(cells))
        for pos, cell, shape in cells:
            rec = bytes(cell) + bytes(shape)
            if rec not in rec_id:
                rec_id[rec] = len(recs)
                recs.append(rec)
            body += bytes([pos, rec_id[rec]])
    tab = 3 + len(body)
    pool_base = tab + 2 * len(recs)
    t = b''.join(struct.pack('<H', pool_base + 40 * i) for i in range(len(recs)))
    return bytes([0]) + struct.pack('<H', tab) + bytes(body) + t + b''.join(recs), offs


def parse_frame(blob, fo):
    dx, dy, cw, ch, n = struct.unpack_from('<bbBBB', blob, fo)
    tab = struct.unpack_from('<H', blob, 1)[0]
    cells = []
    for k in range(n):
        pos, idx = blob[fo + 5 + 2 * k], blob[fo + 6 + 2 * k]
        ro = struct.unpack_from('<H', blob, tab + 2 * idx)[0]
        cells.append((pos, blob[ro:ro + 32], blob[ro + 32:ro + 40]))
    return dx, dy, cw, ch, cells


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
    pix = [[0] * (cwo * 8) for _ in range(8 * cho)]      # un nibble por pixel de salida
    shp = [[0] * cwo for _ in range(8 * cho)]
    for pos, cell, shape in cells:
        cx, cy = pos & 15, pos >> 4
        n = cnt[cx]
        if not n:
            continue
        po = pref[cx]
        b = po & 7
        sh = 16 - b - n
        for i in range(8):
            orow = rowmap[cy * 8 + i]
            if orow is None:
                continue
            nibs = []
            for k in range(8):
                if (K[cx] >> (7 - k)) & 1:
                    byte = cell[4 * i + k // 2]
                    nibs.append((byte >> 4) if k % 2 == 0 else (byte & 15))
            for j, v in enumerate(nibs):
                pix[orow][po + j] = v
            M = pext(shape[i], K[cx])
            w = M << sh
            shp[orow][po >> 3] |= (w >> 8) & 255
            if (po >> 3) + 1 < cwo:
                shp[orow][(po >> 3) + 1] |= w & 255
    out = bytearray([cwo, cho])
    for cy in range(cho):
        for cx in range(cwo):
            for r in range(8):
                row = pix[cy * 8 + r]
                for q in range(4):
                    out.append((row[cx * 8 + 2 * q] << 4) | row[cx * 8 + 2 * q + 1])
            for r in range(8):
                out.append(shp[cy * 8 + r][cx])
    return bytes(out), (wout, hout)


def main():
    a = sys.argv[1:]
    exp = None
    if '--export' in a:
        i = a.index('--export')
        exp = a[i + 1]
        del a[i:i + 2]
    cid = int(a[0])
    scales = [int(x) for x in a[1:]] or [224, 192, 160, 128, 96, 64, 40]
    frames = frames_of(cid)
    blob, offs = make_blob(frames)
    print('traje %d: %d fotogramas distintos, blob de %d bytes' % (cid, len(frames), len(blob)))
    for fo, fr in zip(offs, frames):
        assert parse_frame(blob, fo)[2:4] == fr[2:4]
    if exp:
        os.makedirs(exp, exist_ok=True)
        open(os.path.join(exp, 'blob.bin'), 'wb').write(blob)
        open(os.path.join(exp, 'scaletab.bin'), 'wb').write(TAB)
        n = 0
        with open(os.path.join(exp, 'casos.txt'), 'w') as f:
            for fo, fr in zip(offs, frames):
                for s in scales:
                    res, _ = scale_frame(parse_frame(blob, fo), s, s)
                    f.write('%d %d %s\n' % (fo, s, res.hex()))
                    n += 1
        print('escrito', exp, n, 'casos')
    else:
        for fo, fr in list(zip(offs, frames))[:2]:
            for s in scales:
                res, (w, h) = scale_frame(parse_frame(blob, fo), s, s)
                print('fotograma @%d (%d x %d celdas, %d con datos) escala %3d -> %d x %d px, %d x %d celdas' % (fo, fr[2], fr[3], len(fr[4]), s, w, h, res[0], res[1]))
    return 0


if __name__ == '__main__':
    sys.exit(main())
