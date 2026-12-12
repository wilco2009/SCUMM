#!/usr/bin/env python3
"""gfx_patch.py: parche de fondo para actores FIJOS que no caben en los sprites (M3-6, V4/PLAN_M3.md, "Piratas de la sala $1C").

Los tres piratas importantes de la sala $1C son UN actor (traje 24) con tres miembros y 79 celdas: no caben en los 63 + 15 sprites. Los
cuerpos (las celdas bajo la linea de corte YCUT) se pegan en el fondo; las cabezas siguen siendo sprites (costume4b.py quita del traje las
celdas de los cuerpos, ver CUT en costume4b.py).

Este script hace el parche: toma el ROOMnn.GFX ya hecho por lfl3hr.py, compone la postura de los cuerpos sobre el fondo (respetando la
mascara de profundidad de la sala: la mesa tapa a los piratas), reduce cada franja de 8 pixeles a 2 colores con row_spec (la misma
regla de lfl3hr.py) y escribe las franjas cambiadas al FINAL del .GFX. El motor (ovd_patch.asm, overlay D) las copia sobre las columnas de la sala
cuando aparece el actor (sala + traje de bk_tbl en ovd_act.asm); al recargar la sala vuelve el fondo limpio.

Formato (se anade tras la seccion de objetos; la cabecera +14 = u16 desplazamiento de la tabla, 0 = no hay), ver ovd_patch.asm:
   tabla: u8 n; n x (traje, fotograma (255 = cualquiera), contador minimo, contador maximo, grupo, u16 desplazamiento del parche)
   parche: u8 columnas; por columna: u8 columna de la sala, u8 primera linea, u8 lineas n, n bytes de bitmap, n de atributos
Cada caso (CASES) es un actor fijo de una sala; sus posturas son parches de un grupo que cubren todos la union de la region (uno sustituye al anterior).

Uso (desde SCUMM/V4/TOOLS): python -I gfx_patch.py [--png carpeta] [--gfxdir preview_hr/gfx] [--dir "../Monkey Island"] [--room N]
Es idempotente: si el .GFX ya lleva parches los rehace desde el fondo limpio (lo recorta por el desplazamiento de +14).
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

# Los casos. Cada uno es un actor FIJO de una sala (posicion y orientacion medidas con el arnes y los scripts de la sala) cuyo traje no cabe en los sprites. `poses`: las
# posturas que se pintan en el fondo; cada una es un parche (la tabla de ovd_patch.asm: traje, fotograma, contador min-max, grupo, desplazamiento). Los parches de un mismo
# `group` cubren la UNION de la region de todas sus posturas, cada uno compuesto con el fondo limpio, asi que uno sustituye al anterior sin deshacer.
#   frame: el fotograma que pide el script (animateActor); la animacion es frame * 4 + direccion antigua (dir)
#   step: la postura (paso) de la animacion; cmin-cmax: contadores de la animacion (ACCNT, ovd_act.asm aq_sel) en los que se pinta. step None = el unico paso; counters None = lo calcula
#         counter_range (el reparto de aq_sel de los pasos de la animacion) o todos (255 = cualquiera si la animacion no tiene pasos)
CASES = [
    # piratas importantes de la sala $1C (traje 24): cuerpos en el fondo, cabezas con sprites (costume4b.CUT_Y); posicion y orientacion medidas con TS_ACTLOG
    dict(room=28, cost=24, x=440, y=132, elev=0, dir=2, cut=True,
         poses=[dict(frame=255, anim=6, step=0, group=0, counters=(0, 255))]),
    # M3-8 H4, traje 86 (actor 8 de la sala 53, room-53-local-203: putActor 8 en (280, 116), animateActor 6 = fotograma 6 mirando a 180 = animacion 26, de una sola vez, 6 pasos).
    # Decision del usuario 2026-12-06: las posturas 1, 5 y 6 de V4/H4_trajes/traje86.png (pasos 0, 4 y 5) repartidas por igual en el tiempo total de la animacion
    # (contadores 0-8 de aq_sel; la ultima se queda): 0-2, 3-5 y 6 en adelante. Las 2, 3 y 4 no se dibujan.
    dict(room=53, cost=86, x=280, y=116, elev=0, dir=2, cut=False,
         poses=[dict(frame=6, anim=26, step=0, group=0, counters=(0, 2)), dict(frame=6, anim=26, step=4, group=0, counters=(3, 5)),
                dict(frame=6, anim=26, step=5, group=0, counters=(6, 255))]),
    # Humo del caldero de la sala 29 (traje 76, actor 12: room-29-local-205, putActor 12 en (334, 106), elevacion en la variable 100 (5 en la partida), animateActor 6 =
    # animacion 26, 2 pasos en bucle, 39 sprites). Con Guybrush, el actor 4 y la adivina (actor 3) pasa de 63 + 15 y la adivina no salia. Decision del usuario 2026-12-07:
    # el humo, fijo en el fondo (paso 0). hide: grupo + 128, el motor no lo dibuja con sprites en esta sala (en las 39 y 76 el traje 76 sigue con sprites).
    dict(room=29, cost=76, x=334, y=106, elev=5, dir=2, cut=False, hide=True,
         poses=[dict(frame=6, anim=26, step=0, group=0, counters=(0, 255))]),
    # Puertas de la sala 37 (traje 16, actores 3 y 4; room-37-local-201, decision del usuario 2026-12-10: pintadas en el fondo aunque no se deslicen). El script las pone en (376, 100)
    # y las desliza (verja: fotogramas 6 y 7, 28 vueltas; puerta blindada: fotograma 8, 20 vueltas; hojas de sierra: fotogramas 9 y 10, 16 vueltas). Aqui: la puerta cerrada la primera
    # mitad del tiempo (contador = vueltas) y despues el fondo limpio de golpe (`clean`). Cada actor es un grupo (3: 0, 4: 1). Pesan 84-90 celdas cada una y no caben en los sprites.
    # La puertecita del loro (fotograma 11, actor 5, 16 celdas) sigue con sprites: su apertura la hace el script 205 moviendola.
    dict(room=37, cost=16, x=376, y=100, elev=0, dir=2, cut=False, hide=True, poses=[
        dict(frame=6, anim=26, step=0, group=0, counters=(0, 13)), dict(frame=6, anim=26, clean=True, group=0, counters=(14, 255))]),
    dict(room=37, cost=16, x=376, y=100, elev=0, dir=2, cut=False, hide=True, poses=[
        dict(frame=7, anim=30, step=0, group=1, counters=(0, 13)), dict(frame=7, anim=30, clean=True, group=1, counters=(14, 255))]),
    dict(room=37, cost=16, x=376, y=100, elev=0, dir=2, cut=False, hide=True, poses=[
        dict(frame=8, anim=34, step=0, group=0, counters=(0, 9)), dict(frame=8, anim=34, clean=True, group=0, counters=(10, 255))]),
    dict(room=37, cost=16, x=376, y=100, elev=0, dir=2, cut=False, hide=True, poses=[
        dict(frame=9, anim=38, step=0, group=0, counters=(0, 7)), dict(frame=9, anim=38, clean=True, group=0, counters=(8, 255))]),
    dict(room=37, cost=16, x=376, y=100, elev=0, dir=2, cut=False, hide=True, poses=[
        dict(frame=10, anim=42, step=0, group=1, counters=(0, 7)), dict(frame=10, anim=42, clean=True, group=1, counters=(8, 255))]),
    # Barco de Stan del muelle (sala 83, traje 49, actor 9: room-83-local-200, putActor 9 en (155, 63), animateActor 6, 7 y 8 = animacion 26, 30 y 34, escala 100 %; no se mueve).
    # Pide 54 celdas y con Guybrush y Stan pasaba de los sprites: el barco, el actor de mas atras, no salia (partida 1 del usuario, 2026-12-10). Fijo en el fondo, paso 0 de cada fotograma.
    dict(room=83, cost=49, x=155, y=63, elev=0, dir=2, cut=False, hide=True, poses=[
        dict(frame=6, anim=26, step=0, group=0, counters=(0, 255)), dict(frame=7, anim=30, step=0, group=0, counters=(0, 255)),
        dict(frame=8, anim=34, step=0, group=0, counters=(0, 255))]),
    # Novia de la boda (sala 45, traje 11, actor 2 en (140, 105)): con LeChuck, Elaine y Guybrush pasaba de los 63 + 15 sprites desde que cae el vestido y no salia (partida 5 del usuario,
    # 2026-12-12). Decision del usuario: los dos monos fijos en el fondo unos segundos (fotogramas 8 y 9) y despues fuera (el 10: se marchan). En el 6 y el 7, el vestido quieto.
    dict(room=45, cost=11, x=140, y=105, elev=0, dir=2, cut=False, hide=True, wactor=6.0, nomask=True, lift=-28, poses=[
        dict(frame=6, anim=26, step=0, group=0, counters=(0, 255)), dict(frame=7, anim=30, step=0, group=0, counters=(0, 255)),
        dict(frame=8, anim=34, step=1, group=0, counters=(0, 255)), dict(frame=9, anim=38, step=0, group=0, counters=(0, 255), dy=-15),
        dict(frame=10, anim=42, clean=True, group=0, counters=(0, 255))]),
]
# Hombre de la hamaca de la sala 19 ($13), actor 5 (traje 70, fijo en (231, 118) mirando a 180; room-19-local-200/204), decision del usuario 2026-12-10: pintado en el fondo (con los otros dos
# tripulantes y Guybrush no cabia en los sprites y no salia). Los otros dos (trajes 69 y 71) siguen con sprites: en el fondo (2 colores por franja de 8 pixeles) salian mutilados (prueba del
# usuario 2026-12-10). La cabeza y el pecho (las celdas sobre CUT_Y de costume4b.py) siguen siendo sprites a 16 colores: en el fondo, con 2 colores por franja, perdian el pelo y el contorno. Todos los fotogramas del traje, el paso 0 (sin las animaciones de dos pasos); un solo grupo: los parches se sustituyen entre si.
CASES.append(dict(room=19, cost=70, x=231, y=118, elev=0, dir=2, cut=True, wactor=6.0, poses=[
    dict(frame=f, anim=f * 4 + 2, step=0, group=0, counters=(0, 255)) for f in (1, 3, 5, 6, 7, 8, 9, 10, 11)]))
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


def counter_step(c, n, once):
    """El paso que dibuja aq_sel (ovd_act.asm) con el contador c de una animacion de n pasos."""
    if once and c >= 8:
        return n - 1
    return ((c * n) >> 3) % n


def counter_ranges(n, once):
    """{paso: (contador minimo, maximo)} de los contadores 0-255; el ultimo paso de una animacion de una sola vez llega a 255."""
    out = {}
    for c in range(256):
        st = counter_step(c, n, once) if (once or c < 256) else 0
        lo, hi = out.get(st, (c, c))
        out[st] = (min(lo, c), max(hi, c))
    for st, (lo, hi) in out.items():
        if hi - lo + 1 != sum(1 for c in range(256) if counter_step(c, n, once) == st):
            raise SystemExit('el paso %d no tiene contadores contiguos' % st)
    return out


def case_poses(ix, by, case):
    """Las posturas (partes) de cada pose del caso, con los pasos que empaqueta el conversor (costume_poses: especiales con cover_steps), y la paleta del traje."""
    cost = C.load_costume(ix.resource('costume', case['cost']))
    cost.cid = case['cost']
    info = by.get(case['cost'], {})
    cls, ex = C.wanted_frames(cost, info)
    frames = {p['anim'] // 4 for p in case['poses'] if not p.get('clean')}
    special = list(ex) + [f for f in sorted(frames) if f not in cls and f not in ex]
    allp = C.costume_poses(cost, cls, special, 2, True, 2)
    return cost, allp


def pose_pixels(cost, parts, emap, pal):
    pix = {}
    for px, py, p in parts:
        for y, row in enumerate(p):
            for x, c in enumerate(row):
                if c:
                    pix[(px + x, py + y)] = emap[c]
    if pal and any(pal):       # la paleta del actor (ovd_pal.asm aq_ptab): AQ_PT[k] = ega2chroma[P[ega2chroma[k]]]
        P = []
        for j in range(8):
            P += [(pal[j] & 15) ^ (2 * j), (pal[j] >> 4) ^ (2 * j + 1)]
        pix = {p: E2C[P[E2C[c]]] for p, c in pix.items()}
    return pix


def row_spec_w(row, w):
    """Como L.row_spec, pero cada pixel pesa w[k] en el error: los del actor pesan mas que los del fondo, asi sus colores (la ropa, el libro) se conservan aunque en la franja
    abunde el fondo (decision del usuario 2026-12-10, el hombre de la hamaca de la sala 19)."""
    present = sorted(set(row))
    if len(present) == 1:
        c = present[0]
        return (c,) * 8, (0, c, c)
    best = None
    for i, a in enumerate(present):
        for b in present[i:]:
            err = 0
            bits = 0
            for k, p in enumerate(row):
                da, db = L.cdist(p, a), L.cdist(p, b)
                if db < da:
                    err += db * w[k]
                    bits |= 1 << k
                else:
                    err += da * w[k]
            if best is None or err < best[0]:
                best = (err, bits, a, b)
    _, bits, a, b = best
    return tuple(b if (bits >> k) & 1 else a for k in range(8)), (bits, a, b)


def strips_of(img, after, k, y0, y1, b, h, cpp, actor=None, weight=1.0):
    """Las franjas (bitmap, atributo) de la columna k, lineas y0..y1 de la imagen `after`; las que no cambian respecto al fondo limpio se dejan como estaban."""
    bm, at = bytearray(), bytearray()
    for y in range(y0, y1 + 1):
        row = after[y][k * 8:k * 8 + 8]
        off = 256 + (k // cpp) * 8192 + (k % cpp) * 2 * h
        if row == img[y][k * 8:k * 8 + 8]:
            bm.append(b[off + y])
            at.append(b[off + h + y])
            continue
        if actor is not None:
            render, (bits, pa, pb) = row_spec_w(tuple(row), [weight if (k * 8 + x, y) in actor else 1.0 for x in range(8)])
        else:
            render, (bits, pa, pb) = L.row_spec(tuple(row))
        byte = 0
        for x in range(8):
            if (bits >> x) & 1:
                byte |= 0x80 >> x
        if pa == pb:
            byte = 0
        bm.append(byte)
        at.append((pa << 4) | pb)
    return bm, at


def patch_room(room, gfx, gdir, png=None):
    b0 = open(gfx, 'rb').read()
    b = b0[:clean_end(b0)]
    cols, h, nobj, sec, cpp, img = read_gfx(b)
    ix = R.Index(gdir)
    by = C.frames_by_costume(C.scan_frames(ix))
    rm = R.Room(ix, room)
    planes = rm.mask_planes()
    mask = [rm.room_mask(p) for p in range(1, planes + 1)]
    L.COLW.clear()
    entries = []          # (traje, fotograma, cmin, cmax, grupo, bytes del parche)
    groups = {}
    for case in [c for c in CASES if c['room'] == room]:
        cost, allp = case_poses(ix, by, case)
        emap = CB.cost_emap(cost)
        built = []
        for pose in case['poses']:
            if pose.get('clean'):          # el fondo limpio (deshace el parche anterior del grupo)
                built.append((pose, pose['counters'], [r[:] for r in img], None, 1.0))
                continue
            steps = allp.get(pose['anim'])
            if not steps:
                raise SystemExit('el traje %d no tiene la animacion %d' % (case['cost'], pose['anim']))
            if pose['step'] >= len(steps):
                raise SystemExit('la animacion %d del traje %d tiene %d pasos' % (pose['anim'], case['cost'], len(steps)))
            parts = steps[pose['step']]
            pix = pose_pixels(cost, parts, emap, case.get('pal'))
            if case.get('lift') is not None:     # lo negro por encima de esa y (relativa al actor) pasa a gris oscuro: contra la puerta (negra) no se veia
                pix = {p: 8 if c == 0 and p[1] < case['lift'] else c for p, c in pix.items()}
            kept = None
            if case['cut']:      # el parche lleva lo que los sprites NO llevan: las celdas que costume4b.cut_cells quita
                gx, gy, cw, ch, cells = C2.cells4(parts, emap)
                kept = {c[0] for c in CB.cut_cells(case['cost'], gx, gy, cells, None)}
                print('celdas de la postura: %d, sprites: %d' % (len(cells), len(kept)))
            after = [r[:] for r in img]
            for (px, py), c in pix.items():
                if kept is not None and (((px - gx) // 8) | (((py - gy) // 8) << 4)) in kept:
                    continue
                X, Y = case['x'] + px, case['y'] - case['elev'] + py + pose.get('dy', 0)
                if not (0 <= X < cols * 8 and 0 <= Y < h):
                    continue
                if not case.get('nomask') and any(m[Y][X // 8] >> (7 - X % 8) & 1 for m in mask):
                    continue                      # la mascara de la sala tapa al actor
                after[Y][X] = c
            if pose.get('counters'):
                cr = pose['counters']
            else:
                n, once = len(steps), bool(getattr(steps, 'once', False))
                cr = counter_ranges(n, once).get(pose['step'])
                if cr is None:
                    raise SystemExit('ningun contador da el paso %d de la animacion %d' % (pose['step'], pose['anim']))
            actor = {(case['x'] + px, case['y'] - case['elev'] + py + pose.get('dy', 0)) for (px, py) in pix} if case.get('wactor') else None     # los pixeles del actor, en la sala
            built.append((pose, cr, after, actor, case.get('wactor', 1.0)))
        # la union de la region del grupo: por columna, de la primera a la ultima linea tocada por alguna postura
        for pose, cr, after, pix, wt in built:
            g = groups.setdefault((case['room'], case['cost'], pose['group']), [])
            g.append((case, pose, cr, after, pix, wt))
    out_entries = []
    for key, items in sorted(groups.items(), key=lambda kv: kv[0][2]):
        reg = {}
        for case, pose, cr, after, pix, wt in items:
            for Y in range(h):
                for k in range(cols):
                    if after[Y][k * 8:k * 8 + 8] != img[Y][k * 8:k * 8 + 8]:
                        lo, hi = reg.get(k, (Y, Y))
                        reg[k] = (min(lo, Y), max(hi, Y))
        if not reg:
            raise SystemExit('el grupo %s no cambia nada' % (key,))
        for case, pose, cr, after, pix, wt in items:
            data = bytearray([len(reg)])
            for k in sorted(reg):
                y0, y1 = reg[k]
                bm, at = strips_of(img, after, k, y0, y1, b, h, cpp, pix, wt)
                data += bytes([k, y0, y1 - y0 + 1]) + bm + at
            out_entries.append((case['cost'], pose['frame'], cr[0], cr[1], pose['group'] | (128 if case.get('hide') else 0), bytes(data)))
            if png:
                os.makedirs(png, exist_ok=True)
                write_png(os.path.join(png, 'patch_room%02d_cost%d_f%d_s%s.png' % (room, case['cost'], pose['frame'], pose.get('step', 'clean'))),
                          [[after[y][x] for x in range(cols * 8)] for y in range(h)], 1)
    n = len(out_entries)
    if n > 32:
        raise SystemExit('mas de 32 parches en la sala %d (pt_tab de ovd_patch.asm: sitio hasta HR_OBJREC)' % room)
    nb = bytearray(b)
    tab_off = len(nb)
    struct.pack_into('<H', nb, 14, tab_off)
    tab = bytearray([n])
    pos = tab_off + 1 + 7 * n
    body = bytearray()
    for cost, frame, cmin, cmax, grp, data in out_entries:
        tab += bytes([cost, frame, cmin, cmax, grp]) + struct.pack('<H', pos + len(body))
        body += data
    nb += tab + body
    open(gfx, 'wb').write(nb)
    print('sala %d: %d parches, %d bytes (el .GFX pasa de %d a %d B)' % (room, n, len(tab) + len(body), len(b), len(nb)))
    for cost, frame, cmin, cmax, grp, data in out_entries:
        print('   traje %d fotograma %d contador %d-%d grupo %d: %d columnas, %d B' % (cost, frame, cmin, cmax, grp, data[0], len(data)))
    return len(nb)


def main():
    gfxdir = os.path.join(HERE, '..', 'preview_hr', 'gfx')
    gdir = os.path.join(HERE, '..', 'Monkey Island')
    png = None
    only = None
    a = sys.argv[1:]
    while a:
        k = a.pop(0)
        if k == '--png':
            png = a.pop(0)
        elif k == '--gfxdir':
            gfxdir = a.pop(0)
        elif k == '--dir':
            gdir = a.pop(0)
        elif k == '--room':
            only = int(a.pop(0))
        else:
            raise SystemExit('opcion desconocida: ' + k)
    for room in sorted({c['room'] for c in CASES}):
        if only is None or room == only:
            patch_room(room, os.path.join(gfxdir, 'ROOM%02d.GFX' % room), gdir, png)


if __name__ == '__main__':
    main()
