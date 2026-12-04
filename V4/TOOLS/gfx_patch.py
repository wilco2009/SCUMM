#!/usr/bin/env python3
"""gfx_patch.py: parche de fondo para actores FIJOS que no caben en los sprites (M3-6, V4/PLAN_M3.md, "Piratas de la sala $1C").

Los tres piratas importantes de la sala $1C son UN actor (traje 24) con tres miembros y 79 celdas: no caben en los 63 + 15 sprites. Los
cuerpos (las celdas bajo la linea de corte YCUT) se pegan en el fondo; las cabezas siguen siendo sprites (costume4b.py quita del traje las
celdas de los cuerpos, ver CUT en costume4b.py).

Este script hace el parche: toma el ROOMnn.GFX ya hecho por lfl3hr.py, compone la postura de los cuerpos sobre el fondo (respetando la
mascara de profundidad de la sala: la mesa tapa a los piratas), reduce cada franja de 8 pixeles a 2 colores con row_spec (la misma
regla de lfl3hr.py) y escribe las franjas cambiadas al FINAL del .GFX. El motor (ovd_patch.asm, overlay D) las copia sobre las columnas de la sala
cuando aparece el actor (sala + traje de bk_tbl en ovd_act.asm); al recargar la sala vuelve el fondo limpio.

Formato (se anade tras la seccion de objetos; la cabecera +14 = u16 desplazamiento del parche, 0 = no hay):
   u8 columnas; por columna: u8 columna de la sala, u8 primera linea, u8 lineas n, n bytes de bitmap, n de atributos

Uso (desde SCUMM/V4/TOOLS): python -I gfx_patch.py [--png fichero.png] [--gfx preview_hr/gfx/ROOM28.GFX] [--dir "../Monkey Island"]
Es idempotente: si el .GFX ya lleva parche lo rehace desde el fondo limpio (lo recorta por el desplazamiento de +14).
"""
import os
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'V3', 'TOOLS'))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'V2', 'TOOLS'))
import costume3 as C        # noqa: E402
import costume2 as C2       # noqa: E402
import scumm3res as R       # noqa: E402
import lfl2gfx as L         # noqa: E402
sys.path.insert(0, HERE)
import costume4b as CB      # noqa: E402

# El caso (sala, traje, donde esta el actor y la postura de los cuerpos). Lo mide el arnes (TS_ACTLOG: x, y, elevacion, direccion, fotograma)
CASES = [
    dict(room=28, cost=24, x=440, y=132, elev=0, anim=6, ycut=CB.CUT_Y.get(24), pal=None),   # anim 6 = fotograma 1 (init), direccion 2 (la del arnes: facing 180)
]
PNG_E2C = [(0, 0, 0), (0, 0, 170), (0, 170, 0), (0, 170, 170), (170, 0, 0), (170, 0, 170), (170, 85, 0), (170, 170, 170),
           (85, 85, 85), (85, 85, 255), (85, 255, 85), (85, 255, 255), (255, 85, 85), (255, 85, 255), (255, 255, 85), (255, 255, 255)]
E2C = [0, 1, 4, 5, 2, 3, 6, 7, 8, 9, 12, 13, 10, 11, 14, 15]
CHROMA_RGB = [PNG_E2C[E2C[i]] for i in range(16)]


def write_png(path, rows, scale=2):
    h, w = len(rows), len(rows[0])
    raw = bytearray()
    for r in rows:
        line = bytearray()
        for c in r:
            line += bytes(CHROMA_RGB[c]) * scale
        for _ in range(scale):
            raw += b'\0' + line

    def chunk(t, d):
        return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xFFFFFFFF)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w * scale, h * scale, 8, 2, 0, 0, 0)) +
                           chunk(b'IDAT', zlib.compress(bytes(raw))) + chunk(b'IEND', b''))


def read_gfx(b):
    cols, h, nobj, sec, cpp = struct.unpack_from('<HBBHB', b, 6)
    img = [[0] * (cols * 8) for _ in range(h)]
    for k in range(cols):
        off = 256 + (k // cpp) * 8192 + (k % cpp) * 2 * h
        for y in range(h):
            byte, att = b[off + y], b[off + h + y]
            paper, ink = att >> 4, att & 15
            for x in range(8):
                img[y][k * 8 + x] = ink if (byte >> (7 - x)) & 1 else paper
    return cols, h, nobj, sec, cpp, img


def clean_end(b):
    """Fin del .GFX sin parche: el final de los datos de los objetos (o de las columnas si no hay)."""
    cols, h, nobj, sec, cpp = struct.unpack_from('<HBBHB', b, 6)
    patch = struct.unpack_from('<H', b, 14)[0]
    return patch if patch else len(b)


def poses_parts(cost, case):
    cls, ex = C.wanted_frames(cost, case['by'])
    return C.costume_poses(cost, cls, ex, 2, True, 2)[case['anim']][0]


def compose(cost, case, emap):
    cls, ex = C.wanted_frames(cost, case['by'])
    poses = C.costume_poses(cost, cls, ex, 2, True, 2)
    parts = poses[case['anim']][0]
    x0, y0, x1, y1 = C2.bounds(parts)
    pix = {}
    for px, py, p in parts:
        for y, row in enumerate(p):
            for x, c in enumerate(row):
                if c:
                    pix[(px + x, py + y)] = emap[c]
    return pix


def main():
    gfx = os.path.join(HERE, '..', 'preview_hr', 'gfx', 'ROOM28.GFX')
    gdir = os.path.join(HERE, '..', 'Monkey Island')
    png = None
    a = sys.argv[1:]
    while a:
        k = a.pop(0)
        if k == '--png':
            png = a.pop(0)
        elif k == '--gfx':
            gfx = a.pop(0)
        elif k == '--dir':
            gdir = a.pop(0)
        elif k == '--anim':
            CASES[0]['anim'] = int(a.pop(0))
        elif k == '--pal':           # los 8 bytes de ACTPAL del actor (arnes, TS_ACTLOG, linea PAL): byte j = (P[2j] xor 2j) | (P[2j+1] xor 2j+1) << 4
            CASES[0]['pal'] = [int(v, 16) for v in a.pop(0).split(',')]
        elif k == '--ycut':
            CASES[0]['ycut'] = int(a.pop(0))
        elif k == '--at':
            CASES[0]['x'], CASES[0]['y'] = [int(v) for v in a.pop(0).split(',')]
    b0 = open(gfx, 'rb').read()
    b = b0[:clean_end(b0)]
    cols, h, nobj, sec, cpp, img = read_gfx(b)
    ix = R.Index(gdir)
    by = C.frames_by_costume(C.scan_frames(ix))
    patch_cols = {}
    after = [r[:] for r in img]
    for case in CASES:
        cost = C.load_costume(ix.resource('costume', case['cost']))
        cost.cid = case['cost']
        case['by'] = by.get(case['cost'], {})
        if case['anim'] is None:
            raise SystemExit('falta --anim (fotograma * 4 + direccion)')
        emap = CB.cost_emap(cost)
        pix = compose(cost, case, emap)
        # la paleta del traje (pal16, ClassicCostumeRenderer::setPalette v4): indice -> color EGA; el motor lo aplica al dibujar las cabezas, asi que los cuerpos igual
        inv = {emap[i]: i for i in range(16)}
        pix = {p: emap[cost.pal16[inv[c]] & 15] for p, c in pix.items()}
        if case['pal'] and any(case['pal']):       # la paleta del actor (ovd_pal.asm aq_ptab): AQ_PT[k] = ega2chroma[P[ega2chroma[k]]]
            P = []
            for j in range(8):
                P += [(case['pal'][j] & 15) ^ (2 * j), (case['pal'][j] >> 4) ^ (2 * j + 1)]
            pix = {p: E2C[P[E2C[c]]] for p, c in pix.items()}
        room = R.Room(ix, case['room'])
        planes = room.mask_planes()
        mask = [room.room_mask(p) for p in range(1, planes + 1)]
        # el parche lleva lo que la postura de los sprites NO lleva: las celdas de la rejilla del fotograma que costume4b.cut_cells quita (los cuerpos y, en las filas
        # con mas de 12 celdas, la de la izquierda)
        fr = C2.cells4(poses_parts(cost, case), emap)
        gx, gy, cw, ch, cells = fr
        cls, ex = C.wanted_frames(cost, case['by'])
        allposes = C.costume_poses(cost, cls, ex, 2, True, 2)
        dyn = None
        kept = {c[0] for c in CB.cut_cells(case['cost'], gx, gy, cells, dyn)}
        print('celdas de la postura: %d, sprites: %d' % (len(cells), len(kept)))
        for (px, py), c in pix.items():
            if (((px - gx) // 8) | (((py - gy) // 8) << 4)) in kept:
                continue
            X, Y = case['x'] + px, case['y'] - case['elev'] + py
            if not (0 <= X < cols * 8 and 0 <= Y < h):
                continue
            if any(m[Y][X // 8] >> (7 - X % 8) & 1 for m in mask):
                continue                      # la mascara de la sala tapa al actor (la mesa)
            after[Y][X] = c
    # reduccion a 2 colores por franja y recogida de las franjas que cambian
    L.COLW.clear()
    changed = {}
    for Y in range(h):
        for k in range(cols):
            row = after[Y][k * 8:k * 8 + 8]
            if row == img[Y][k * 8:k * 8 + 8]:
                continue
            render, (bits, pa, pb) = L.row_spec(tuple(row))
            byte = 0
            for x in range(8):
                if (bits >> x) & 1:
                    byte |= 0x80 >> x
            if pa == pb:
                byte = 0
            changed[(k, Y)] = (byte, (pa << 4) | pb, render)
    if not changed:
        raise SystemExit('el parche no cambia nada')
    ks = sorted({k for k, _ in changed})
    out = bytearray([len(ks)])
    for k in ks:
        ys = [y for kk, y in changed if kk == k]
        y0, y1 = min(ys), max(ys)
        n = y1 - y0 + 1
        bm, at = bytearray(), bytearray()
        for y in range(y0, y1 + 1):
            if (k, y) in changed:
                bm.append(changed[(k, y)][0])
                at.append(changed[(k, y)][1])
            else:                              # una linea sin cambios dentro del trozo: la original
                row = img[y][k * 8:k * 8 + 8]
                off = 256 + (k // cpp) * 8192 + (k % cpp) * 2 * h
                bm.append(b[off + y])
                at.append(b[off + h + y])
        out += bytes([k, y0, n]) + bm + at
    nb = bytearray(b)
    struct.pack_into('<H', nb, 14, len(nb))
    nb += out
    open(gfx, 'wb').write(nb)
    print('parche: %d columnas, %d bytes (el .GFX pasa de %d a %d B)' % (len(ks), len(out), len(b), len(nb)))
    if png:
        pre = [[after[y][x] for x in range(cols * 8)] for y in range(h)]
        write_png(png, pre)


if __name__ == '__main__':
    main()
