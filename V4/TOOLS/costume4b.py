#!/usr/bin/env python3
"""costume4b.py: M3-6 etapa 1 (V4/PLAN_M3.md). Empaqueta los trajes de Monkey para los sprites de 4 bpp (formato B), como V2/PLAN_TRAJES4.md pero con las
posturas de costume3 (andar con `walk` pasos, Guybrush con la 1.a y la 6.a imagen: costume3.WALK_PICK, quieto, inicio, hablar, especiales y el resto de
los fotogramas que define el traje).

Un traje = FONDOS de celdas compartidos por todo el traje y GRUPOS de animaciones (cada uno de 6.100 B como mucho: una pagina de la cache de datos):
  fondo   u16 desplazamiento (desde el principio del fondo) de cada celda y los registros: u8 banderas (bit 2 = 4 bpp, bit 0 forma completa, nibble alto = un
          color que la celda no usa, el transparente), 32 B de pixeles (8 filas de 4 bytes, nibble alto = pixel de la izquierda; el nibble es el codigo de Chroma del
          color del traje, como en V3: el motor aplica la paleta del actor con AQ_PT solo si no es la identidad) y 8 B de forma (1 = hay pixel)   (costume2.cell_rec4)
  grupo   u8 na, u16 desplazamiento de la tabla de fondos (al final del grupo: un u8 pagina y u16 direccion por fondo; los pone pack_data3), u16 lista de cada animacion (0 = no esta), 3 B sin uso; fotogramas: s8 dx, s8 dy, u8 cw, u8 ch, u8 n y n x (u8 cx | cy << 4, u8 fondo,
          u8 indice en el fondo); listas: u8 pasos (bit 7: una sola vez) y un u16 por paso (desplazamiento del fotograma, 0xFFFF = sin imagen)
  directorio  u8 numero de grupos y u8 numero de fondos, por animacion (4 * fotograma + direccion) el grupo que la tiene (255 = ninguno)
Salida (`--salida carpeta`): COSTnnn.D4 (directorio), COSTnnn.G4 con los grupos y COSTnnn.F4 con los fondos, cada bloque precedido de u16 con su tamano.
Comprueba cada traje volviendo a leer los bloques y comparando con costume2.cells4 de cada postura.
Uso: costume4b.py [traje ...] [--walk N] [--salida carpeta]"""
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'V3', 'TOOLS'))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'V2', 'TOOLS'))
import costume3 as C        # noqa: E402
import costume2 as C2       # noqa: E402
import scumm3res as R       # noqa: E402

GAME = os.path.join(HERE, '..', 'Monkey Island')
LIMIT = 6100


# Trajes con cuerpos pegados al fondo (gfx_patch.py): por traje, la y (relativa al actor, como gy de los fotogramas) bajo la que se quitan las celdas: solo quedan las que
# EMPIEZAN por encima (las cabezas, que siguen siendo sprites). Piratas importantes de la sala $1C (traje 24: tres miembros, 79 celdas, mas de los 78 sprites)
# Trajes de mas de 63 celdas por fotograma (H4, V4/PLAN_M3.md, decision del usuario 2026-12-06): se empaquetan a una escala menor (costume2.SCALE4) para que quepan en los 63 sprites
# (celdas por fotograma al mayor: 83 = 110 -> 50, 107 = 72 -> 44, 113 = 70 -> 42, 116 = 173 -> 51).
SCALE_COST = {83: (5, 8), 107: (3, 4), 113: (3, 4), 116: (1, 2)}

# Animaciones que van enteras al parche de fondo (gfx_patch.py, M3-8 H4): se empaquetan SIN sprites (todos los pasos "sin imagen", $FFFF) pero con su entrada en el traje: asi aq_sel sigue el
# contador de la animacion (de una sola vez: se queda en 8) y ovd_patch elige el parche por ese contador. Traje 86 (sala 53): animacion 26 = fotograma 6 mirando a 180.
NOSPR = {86: (26,)}

CUT_Y = {24: -33, 70: -26}       # (70: el hombre de la hamaca de la sala 19, 2026-12-10: la cabeza y el pecho siguen siendo sprites a 16 colores, el resto va al fondo) # 3 filas de celdas (sombrero y cara): las cabezas se animan al hablar, asi que no se pueden dejar quietas, pero 4 filas con Guybrush delante pasaban de 12 por linea
# Y por la izquierda (x relativa al actor, como gx): las celdas que empiezan a la izquierda tambien van al parche. Traje 24: la cabeza del pirata de azul (el de la izquierda,
# x -64..-35) queda fija en el fondo y solo las de los otros dos (desde x -31) son sprites (decision del usuario 2026-12-07); la columna de celdas -32 ya es del de en medio.
CUT_X = {24: -32}


MAX_ROW = 12            # sprites por linea del hardware
_DYN = {}


def pixmap(parts, emap):
    """Los pixeles de una postura (x, y relativos al actor) -> codigo de Chroma (emap, con la paleta del traje: pal16 en gfx_patch.py)."""
    pix = {}
    for px, py, p in parts:
        for y, row in enumerate(p):
            for x, c in enumerate(row):
                if c:
                    pix[(px + x, py + y)] = emap[c]
    return pix


def dyn_of(cost, poses, emap):
    """Por direccion (clave % 4) los pixeles que NO son iguales en todas las posturas de esa direccion (la boca de los piratas): solo esos necesitan sprites; el
    resto es estatico y va al parche de fondo (gfx_patch.py). Una direccion con una sola postura no tiene: se corta por altura (CUT_Y)."""
    cid = cost.cid
    if cid not in _DYN:
        out = {}
        for d in range(4):
            maps = [pixmap(parts, emap) for k, steps in poses.items() if k % 4 == d for parts in steps]
            if len(maps) < 2:
                continue
            allp = set().union(*[set(m) for m in maps])
            out[d] = {p for p in allp if len({m.get(p) for m in maps}) > 1}
        _DYN[cid] = out
    return _DYN[cid]


def cut_cells(cid, gx, gy, cells, dyn=None):
    """Las celdas que se quedan como sprites. Con `dyn` (los pixeles que cambian entre posturas): las que contienen alguno. Sin el: las que empiezan por encima de
    la linea de corte (CUT_Y). En los dos casos, en una fila con mas de MAX_ROW (limite por linea del hardware) sobran las de la izquierda (van al parche)."""
    y = CUT_Y.get(cid)
    if y is None:
        return cells
    if dyn:
        keep = [c for c in cells if any((gx + (c[0] & 15) * 8 + i, gy + (c[0] >> 4) * 8 + j) in dyn for i in range(8) for j in range(8))]
    else:
        keep = [c for c in cells if gy + (c[0] >> 4) * 8 < y]
    x = CUT_X.get(cid)
    if x is not None:
        keep = [c for c in keep if gx + (c[0] & 15) * 8 >= x]
    rows = {}
    for c in keep:
        rows.setdefault(c[0] >> 4, []).append(c)
    drop = set()
    for r, cs in rows.items():
        cs = sorted(cs, key=lambda c: c[0] & 15)
        for c in cs[:max(0, len(cs) - MAX_ROW)]:
            drop.add(c[0])
    return [c for c in keep if c[0] not in drop]


REST = True             # tambien los fotogramas que define el traje y ningun script pide con un valor literal (la cadena de costume3)


def poses_of(cost, info, walk):
    cls, ex = C.wanted_frames(cost, info)
    rest = [f for f in C.all_frames(cost) if f not in cls and f not in ex] if REST else []
    return C.costume_poses(cost, cls, ex + rest, walk, True, 2), cls


def cost_emap(cost):
    """Indice de color del traje -> codigo de Chroma, con la paleta del traje (pal16: ClassicCostumeRenderer::setPalette de v4 usa pal16[i] mientras el actor no tenga la
    suya, y todos los actores de Monkey empiezan asi); la del actor (actorOps 11) la pone el motor encima con AQ_PT (ovd_pal.asm), por el color final: ove_setpal traduce
    el indice del script con pal16 (gen_palk.py). Los pixeles con indice 0 no se dibujan (transparentes), asi que pal16[0] no cuenta."""
    emap = C.L.default_map({})
    return [emap[cost.pal16[c] & 15] for c in range(16)]


def trans_of(poses, emap):
    """Un unico color transparente para todo el traje: el menor codigo que ningun pixel del traje usa. Los fotogramas escalados llevan un solo transparente (el de su primera
    celda) y si cada celda eligiera el suyo, el negro (codigo 0) de las demas celdas se volvia transparente. Ningun traje de Monkey usa los 16 codigos."""
    used = set()
    for steps in poses.values():
        for parts in steps:
            for px, py, p in parts:
                used.update(emap[c] for row in p for c in row if c)
    free = [v for v in range(16) if v not in used]
    if not free:
        raise ValueError('el traje usa los 16 codigos: no hay color transparente comun')
    return free[0]


def pack(cost, info, walk=4):
    """Devuelve (grupos [(claves, bytes)], fondos [bytes], directorio bytes, poses, referencias {clave: [fotograma o None]})."""
    emap = cost_emap(cost)
    poses, cls = poses_of(cost, info, walk)
    cost.tr = trans_of(poses, emap)
    order = sorted(poses, key=lambda k: (0 if k // 4 in (C.STAND, C.WALK) else 1 if k // 4 in cls else 2, k))   # andar y quieto primero
    recs, rec_id, frames = [], {}, {}
    for key in order:
        frs = []
        for parts in poses[key]:
            fr = None if key in NOSPR.get(cost.cid, ()) else C2.cells4(parts, emap)
            if fr is None:
                frs.append(None)
                continue
            gx, gy, cw, ch, cells = fr
            cells = cut_cells(cost.cid, gx, gy, cells, None)
            refs = []
            for p, pix, shape in cells:
                rec = C2.cell_rec4(pix, shape, cost.tr)
                if rec not in rec_id:
                    rec_id[rec] = len(recs)
                    recs.append(rec)
                refs.append((p, rec_id[rec]))
            frs.append((max(-128, min(127, gx)), max(-128, min(127, gy)), cw, ch, refs))
        frames[key] = (bool(getattr(poses[key], 'once', False)), frs)
    pools, cell_at, cur, size = [], {}, [], 0
    for gid, rec in enumerate(recs):
        if cur and (size + 2 + len(rec) > LIMIT or len(cur) >= 256):
            pools.append(cur)
            cur, size = [], 0
        cell_at[gid] = (len(pools), len(cur))
        cur.append(rec)
        size += 2 + len(rec)
    if cur:
        pools.append(cur)
    pool_blobs = []
    for pr in pools:
        tab, off = bytearray(), 2 * len(pr)
        for rec in pr:
            tab += struct.pack('<H', off)
            off += len(rec)
        pool_blobs.append(bytes(tab) + b''.join(pr))
    groups, cur = [], []
    for k in order:
        if cur and len(group_blob(frames, cur + [k], cell_at, len(pool_blobs))) > LIMIT:
            groups.append(cur)
            cur = []
        cur.append(k)
        if len(group_blob(frames, cur, cell_at, len(pool_blobs))) > LIMIT:
            raise ValueError('la animacion %d no cabe en un grupo (%d B)' % (k, len(group_blob(frames, cur, cell_at, len(pool_blobs)))))
    if cur:
        groups.append(cur)
    na = max(order) + 1 if order else 0
    dirb = bytearray([len(groups), len(pool_blobs)]) + bytearray([255] * na)
    for gi, g in enumerate(groups):
        for k in g:
            dirb[2 + k] = gi
    return [(g, group_blob(frames, g, cell_at, len(pool_blobs))) for g in groups], pool_blobs, bytes(dirb), poses, frames, cell_at, pools


def group_blob(frames, keys, cell_at, nfondos=0):
    na = max(keys) + 1
    head_len = 3 + 2 * na + 3
    body, fr_off, lists = bytearray(), {}, {}
    for key in keys:
        offs = []
        for fr in frames[key][1]:
            if fr is None:
                offs.append(0xFFFF)
                continue
            gx, gy, cw, ch, refs = fr
            fk = (gx, gy, cw, ch, tuple(refs))
            if fk not in fr_off:
                fr_off[fk] = len(body)
                body += struct.pack('<bbBBB', gx, gy, cw, ch, len(refs))
                for p, gid in refs:
                    body += bytes([p]) + bytes(cell_at[gid])
            offs.append(fr_off[fk])
        lists[key] = offs
    lst, head = bytearray(), bytearray(head_len)
    head[0] = na
    lists_base = head_len + len(body)
    for key, offs in lists.items():
        struct.pack_into('<H', head, 3 + 2 * key, lists_base + len(lst))
        lst.append(len(offs) | (0x80 if frames[key][0] else 0))
        for o in offs:
            lst += struct.pack('<H', o if o == 0xFFFF else head_len + o)
    struct.pack_into('<H', head, 1, lists_base + len(lst))        # desplazamiento de la tabla de fondos: nfondos x (u8 pagina, u16 direccion), a ceros aqui y rellena pack_data3
    return bytes(head) + bytes(body) + bytes(lst) + bytes(3 * nfondos)


def verify(cost, groups, pool_blobs, directory, poses):
    """Vuelve a leer los bloques y compara con costume2.cells4 de cada postura."""
    emap = cost_emap(cost)
    byk = {}
    for gi, (keys, blob) in enumerate(groups):
        for k in keys:
            byk[k] = blob
    bad = 0
    for key, steps in poses.items():
        blob = byk[key]
        if key in NOSPR.get(cost.cid, ()):
            lo = struct.unpack_from('<H', blob, 3 + 2 * key)[0]
            n = blob[lo] & 0x7F
            bad += sum(struct.unpack_from('<H', blob, lo + 1 + 2 * s)[0] != 0xFFFF for s in range(n)) + (n != len(steps))
            continue
        lo = struct.unpack_from('<H', blob, 3 + 2 * key)[0]
        n = blob[lo] & 0x7F
        for s in range(n):
            off = struct.unpack_from('<H', blob, lo + 1 + 2 * s)[0]
            fr = C2.cells4(steps[s], emap)
            if off == 0xFFFF:
                bad += fr is not None
                continue
            gx, gy, cw, ch, cnt = struct.unpack_from('<bbBBB', blob, off)
            if fr is not None:
                fr = (fr[0], fr[1], fr[2], fr[3], cut_cells(cost.cid, fr[0], fr[1], fr[4], None))
            if fr is None or (gx, gy, cw, ch, len(fr[4])) != (max(-128, min(127, fr[0])), max(-128, min(127, fr[1])), fr[2], fr[3], cnt):
                bad += 1
                continue
            for j, (p, cell, shape) in enumerate(fr[4]):
                q = off + 5 + 3 * j
                pool, idx = blob[q + 1], blob[q + 2]
                pb = pool_blobs[pool]
                ro = struct.unpack_from('<H', pb, 2 * idx)[0]
                rec = pb[ro:ro + 41]
                if blob[q] != p or rec != C2.cell_rec4(cell, shape, cost.tr):
                    bad += 1
    return bad


def main():
    args = sys.argv[1:]
    walk, out, only = 4, None, set()
    i = 0
    while i < len(args):
        if args[i] == '--walk':
            walk = int(args[i + 1])
            i += 2
        elif args[i] == '--sin-resto':
            global REST
            REST = False
            i += 1
        elif args[i] == '--salida':
            out = args[i + 1]
            i += 2
        else:
            only.add(int(args[i]))
            i += 1
    ix = R.Index(GAME)
    by = C.frames_by_costume(C.scan_frames(ix))
    emap = C.L.default_map({})
    tot = [0, 0, 0, 0]
    print('traje  grupos  fondos  celdas distintas  bytes grupos  bytes fondos  directorio  error')
    for cid in range(len(ix.res['costume'])):
        data = ix.resource('costume', cid)
        if not data or (only and cid not in only):
            continue
        C2.SCALE4 = SCALE_COST.get(cid, (1, 1))
        try:
            cost = C.load_costume(data)
            cost.cid = cid
            groups, pools, dirb, poses, frames, cell_at, plist = pack(cost, by.get(cid, {}), walk)
        except Exception as e:
            print('%4d  ERROR %s: %s' % (cid, type(e).__name__, e))
            C2.SCALE4 = (1, 1)
            continue
        bad = verify(cost, groups, pools, dirb, poses)
        C2.SCALE4 = (1, 1)
        gb, pb = sum(len(b) for _, b in groups), sum(len(b) for b in pools)
        ncell = sum(len(p) for p in plist)
        tot[0] += gb
        tot[1] += pb
        tot[2] += len(dirb)
        tot[3] += bad
        print('%4d  %5d  %5d  %9d  %9d  %9d  %9d  %s' % (cid, len(groups), len(pools), ncell, gb, pb, len(dirb), 'MAL %d' % bad if bad else 'ok'))
        if out:
            os.makedirs(out, exist_ok=True)
            for ext, blobs in (('D4', [dirb]), ('G4', [b for _, b in groups]), ('F4', pools)):
                with open(os.path.join(out, 'COST%03d.%s' % (cid, ext)), 'wb') as f:
                    for b in blobs:
                        f.write(struct.pack('<H', len(b)) + b)
    print('total: grupos %d B, fondos %d B, directorios %d B = %d B; errores de lectura %d' % (tot[0], tot[1], tot[2], tot[0] + tot[1] + tot[2], tot[3]))


if __name__ == '__main__':
    main()
