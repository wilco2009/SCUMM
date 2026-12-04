#!/usr/bin/env python3
"""Decodificador de trajes (costumes) de Maniac Mansion v2 (formato 0x58, 16 colores EGA) a partir del codigo de ScummVM
(engines/scumm/costume.cpp: ClassicCostumeLoader / ClassicCostumeRenderer).

Recurso (offsets desde el principio del recurso, con su cabecera de 4 bytes):
  +4 numero de animaciones   +5 formato (&0x7F; bit 7 = espejo)   +6 byte de paleta
  +7 u16 offset de los comandos de animacion (animCmds)
  +9 16 x u16 offsets de la tabla de imagenes de cada miembro (limb)
  +41 u16 por animacion: offset de sus datos (anim = direccion + fotograma * 4)
Datos de una animacion: u16 mascara de miembros (bit 15 = miembro 0); por cada bit (el bit 15 es el miembro 0): u8 j (0xFF: miembro apagado) y, si no es 0xFF, u8 extra:
  curpos = inicio = j, fin = j + (extra & 0x7F). animCmds[curpos] & 0x7F = numero de imagen del miembro (0x7B: nada).
Imagen: u16 ancho, u16 alto, s16 relX, s16 relY, s16 moveX, s16 moveY (12 bytes) y RLE por columnas: byte = color << 4 | cuenta
  (cuenta 0: la cuenta es el byte siguiente); color 0 transparente. Los miembros se dibujan en orden 0..15, acumulando moveX / -moveY.

Uso: costume2.py DIRECTORIO_LFL traje [salida.png]   (hoja de contacto: una fila por direccion/fotograma, una columna por paso de animacion)
"""
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scumm2

EGA = [(0, 0, 0), (0, 0, 170), (0, 170, 0), (0, 170, 170), (170, 0, 0), (170, 0, 170),
       (170, 85, 0), (170, 170, 170), (85, 85, 85), (85, 85, 255), (85, 255, 85),
       (85, 255, 255), (255, 85, 85), (255, 85, 255), (255, 255, 85), (255, 255, 255)]


def u16(b, o):
    return b[o] | (b[o + 1] << 8)


def s16(b, o):
    v = u16(b, o)
    return v - 0x10000 if v & 0x8000 else v


class Costume:
    def __init__(self, data):
        self.b = data
        self.num_anim = data[4]
        self.format = data[5] & 0x7F
        self.mirror = bool(data[5] & 0x80)
        if self.format != 0x58:
            raise ValueError('formato %02X sin soporte' % self.format)
        self.pal0 = data[6]             # paleta del traje: ScummVM hace _palette[hdr.palette[0]] = _palette[0] (el indice 1, el contorno, es NEGRO, no el azul del EGA)
        self.cmds = u16(data, 7)
        self.limb_tab = [u16(data, 9 + 2 * i) for i in range(16)]
        self.anim_tab = [u16(data, 41 + 2 * i) for i in range(self.num_anim + 1)]

    def anim_limbs(self, anim):
        """Miembros activos de la animacion: {miembro: (inicio, fin)} (posiciones en animCmds)."""
        b = self.b
        if anim > self.num_anim:
            return {}
        r = self.anim_tab[anim]
        if r == 0:
            return {}
        mask = u16(b, r)
        r += 2
        out = {}
        i = 0
        while mask:
            if mask & 0x8000:
                j = b[r]
                r += 1
                if j == 0xFF:
                    out[i] = None
                else:
                    extra = b[r]
                    r += 1
                    out[i] = (j, j + (extra & 0x7F), bool(extra & 0x80))
            mask = (mask << 1) & 0xFFFF
            i += 1
        return out

    def picture(self, limb, code):
        """(ancho, alto, relX, relY, moveX, moveY, pixeles[y][x]) de la imagen `code` del miembro; pixeles 0 = transparente."""
        b = self.b
        fp = self.limb_tab[limb]
        p = u16(b, fp + code * 2)
        w, h = u16(b, p), u16(b, p + 2)
        rx, ry, mx, my = s16(b, p + 4), s16(b, p + 6), s16(b, p + 8), s16(b, p + 10)
        src = p + 12
        pix = [[0] * w for _ in range(h)]
        x = y = 0
        while x < w:
            d = b[src]
            src += 1
            color, run = d >> 4, d & 15
            if run == 0:
                run = b[src]
                src += 1
            for _ in range(run):
                if x < w:
                    pix[y][x] = color
                y += 1
                if y >= h:
                    y = 0
                    x += 1
        return w, h, rx, ry, mx, my, pix

    def render(self, anim, pos=None, mirror=False):
        """Compone la animacion en el paso `pos` ({miembro: posicion en animCmds}); devuelve la lista de (x, y, pixeles) y el rectangulo."""
        limbs = anim if isinstance(anim, dict) else self.anim_limbs(anim)
        xm = ym = 0
        parts = []
        for limb in range(16):
            if limb not in limbs or limbs[limb] is None:
                continue
            start, end, high = limbs[limb]
            cur = start if pos is None else pos.get(limb, start)
            code = self.b[self.cmds + cur] & 0x7F
            if code == 0x7B:
                continue
            w, h, rx, ry, mx, my, pix = self.picture(limb, code)
            # ScummVM (BaseCostumeRenderer::drawCostume y Actor_v2::prepareDrawActorCostume): el origen es (72, 100) y en v2 la x del actor
            # se retrasa una franja (8 pixeles), dos si mira a la izquierda; al reves (espejo) la imagen se refleja alrededor de esa x
            x0, y0 = xm + rx - 72, ym + ry - 100
            xm += mx
            ym -= my
            if mirror:
                x0 = 16 - x0 - w
                pix = [row[::-1] for row in pix]
            else:
                x0 += 8
            parts.append((x0, y0, pix))
        return parts

    def merged(self, anim):
        """Miembros de una animacion de caminar o quieto sobre los de la animacion de inicio de la misma direccion (la cabeza viene de ella, como en
        ScummVM: una animacion solo cambia los miembros que nombra)."""
        limbs = dict(self.anim_limbs(8 + anim % 4))
        limbs.update(self.anim_limbs(4 + anim % 4))     # quieto
        limbs.update(self.anim_limbs(anim))
        return {k: v for k, v in limbs.items() if v}

    def steps(self, anim):
        """Posiciones de cada miembro en los pasos sucesivos de la animacion (hasta que se repiten): lista de {miembro: posicion}."""
        limbs = {k: v for k, v in (anim if isinstance(anim, dict) else self.anim_limbs(anim)).items() if v}
        cur = {k: v[0] for k, v in limbs.items()}
        seq = []
        seen = set()
        for _ in range(64):
            key = tuple(sorted(cur.items()))
            if key in seen:
                break
            seen.add(key)
            seq.append(dict(cur))
            for k, (s, e, high) in limbs.items():
                i = cur[k]
                if not high:
                    i += 1
                    if i >= e + 1 and True:
                        i = s
                elif i != e:
                    i += 1
                # los comandos 0x7C / 0x78 del siguiente paso se saltan solo con start != end (no se usan para dibujar)
                cur[k] = i
        return seq


SCALE = (3, 4)        # factor de escala de los personajes (numerador, denominador)
MIRROR_OLD_DIR = (True, False)   # anim % 4 == 0 (izquierda) se dibuja en espejo y 1 (derecha) tal cual (_drawActorToRight = direccion != 0 de ScummVM)


def emap_of(cost, emap):
    """Indice de pixel del traje -> codigo Chroma, con el indice de la paleta del traje (pal0) como negro (el color 0 del EGA)."""
    m = list(emap)
    if cost.pal0:
        m[cost.pal0] = emap[0]
    return m


def cells_of(parts, emap):
    """Compone las partes y las trocea en celdas de 8x8: (dx, dy, cw, ch, [celdas]); celda = (pix[8], mascara[8], color[8]) para un sprite
    de la placa (tinta en el nibble alto del color, papel en el bajo; pix 1 = tinta; mascara 1 = opaco)."""
    x0, y0, x1, y1 = bounds(parts)
    if x1 <= x0 or y1 <= y0:
        return None
    full = [[0] * (x1 - x0) for _ in range(y1 - y0)]
    for px, py, pix in parts:
        for y, row in enumerate(pix):
            for x, c in enumerate(row):
                if c:
                    full[py + y - y0][px + x - x0] = c
    # escalado a SCALE (con 64 sprites hay que repartir ~21 por personaje: tres personajes caben): cada pixel nuevo toma el color mas frecuente de su bloque
    # de origen si al menos la mitad de este es opaco
    num, den = SCALE
    sx0, sx1 = (x0 * num) // den, -((-x1 * num) // den)
    sy0, sy1 = (y0 * num) // den, -((-y1 * num) // den)
    gx, gy = sx0, sy0                     # los sprites se colocan en cualquier pixel: la rejilla parte de la esquina de la imagen
    cw, ch = (sx1 - gx + 7) // 8, (sy1 - gy + 7) // 8
    canvas = [[0] * (cw * 8) for _ in range(ch * 8)]
    for Y in range(sy0, sy1):
        ya, yb = -((-Y * den) // num), -((-(Y + 1) * den) // num)
        for X in range(sx0, sx1):
            xa, xb = -((-X * den) // num), -((-(X + 1) * den) // num)
            cnt, tot = {}, 0
            for yy in range(max(ya, y0), min(max(yb, ya + 1), y1)):
                for xx in range(max(xa, x0), min(max(xb, xa + 1), x1)):
                    tot += 1
                    c = full[yy - y0][xx - x0]
                    if c:
                        cnt[c] = cnt.get(c, 0) + 1
            if tot and sum(cnt.values()) * 2 >= tot:
                canvas[Y - gy][X - gx] = max(cnt, key=lambda c: cnt[c])
    rgb = lambda m: tuple((255 if m >> 3 else 170) if (m >> bit) & 1 else (85 if m >> 3 else 0) for bit in (1, 2, 0))
    cells = []
    for cy in range(ch):
        for cx in range(cw):
            pix, mask, col = [], [], []
            for y in range(8):
                row = canvas[cy * 8 + y][cx * 8:cx * 8 + 8]
                cnt = {}
                for c in row:
                    if c:
                        cnt[emap[c]] = cnt.get(emap[c], 0) + 1
                order = sorted(cnt, key=lambda m: -cnt[m])
                ink = order[0] if order else 0
                paper = order[1] if len(order) > 1 else ink
                p = m = 0
                for c in row:
                    p <<= 1
                    m <<= 1
                    if c:
                        m |= 1
                        k = emap[c]
                        if k == ink or (k != paper and sum((a - b) ** 2 for a, b in zip(rgb(k), rgb(ink))) <= sum((a - b) ** 2 for a, b in zip(rgb(k), rgb(paper)))):
                            p |= 1
                pix.append(p)
                mask.append(m)
                col.append((ink << 4) | paper)
            if any(mask):
                cells.append((cx | (cy << 4), pix, mask, col))
    return gx, gy, cw, ch, cells


def overlay_frames(cost):
    """Fotogramas del traje que el motor puede dejar puestos encima de la pose de reposo (animateActor con un fotograma que no es caminar, parado, inicio
    ni hablar): el 3 y del 6 en adelante. En ScummVM cada animacion solo cambia los miembros que nombra y los demas siguen como estaban (el pelo y el
    sombrero del vendedor de la Phone Company son el miembro 7 del fotograma 6, que el script de la sala pone al entrar)."""
    return [f for f in (3,) + tuple(range(6, cost.num_anim // 4 + 1)) if 4 * f <= cost.num_anim]


def overlay_wanted(cost):
    """Los fotogramas de overlay que son un detalle del personaje (nombran uno o dos miembros y al menos uno se dibuja: el pelo y el sombrero, una cara...)
    y no una pose entera: sin ellos el personaje sale a medias, asi que el traje se hace mas pequeno (escala menor, menos poses) hasta que quepan."""
    out = []
    for f in overlay_frames(cost):
        n = [len([v for v in cost.anim_limbs(4 * f + dr).values() if v is not None]) for dr in range(4) if 4 * f + dr <= cost.num_anim]
        if n and max(n) <= 2 and max(n) >= 1:
            out.append(f)
    return out


def costume_blob(cost, emap, talk=True, two=True, walk=2, ovl=0, ext=(0, 0)):
    """Datos de un traje para el Z80. Cabecera: u8 numero de animaciones, u16 offset de la tabla del fondo de celdas y, por animacion, u16 offset de
    su lista (0: no existe). La lista: u8 pasos y, por paso, u16 offset del fotograma. Fotograma: s8 dx, s8 dy, u8 cw, u8 ch, u8 n y n referencias
    (u8 cx | cy << 4, u8 indice en el fondo). El fondo de celdas (comun a todos los fotogramas del traje: una celda repetida se guarda una vez):
    tabla de u16 offsets y, por celda, u8 banderas (bit 0: mascara completa, no se guarda; bit 1: color uniforme, un solo byte), pix[8], [mascara[8]], color (1 u 8 bytes).
    `walk` = poses de caminar por direccion como mucho (se reparten por igual entre los pasos del original).
    `ovl` = cuantos fotogramas de overlay_frames() se incluyen (los primeros) o la lista de los que se incluyen: la pose de reposo con los miembros de ese fotograma encima; van en el
    numero de animacion 4 * fotograma + direccion (el motor la usa si el actor tiene ese fotograma puesto y esta parado)."""
    # 0-3 caminar (quieto = la primera pose); 4-7 hablando (cabeza de inicio + quieto + TALK_START = anim 20 + dir; segunda pose con TALK_STOP), si el traje lo tiene
    na = 8 if talk and cost.num_anim >= 20 else min(cost.num_anim + 1, 4)
    ofr = list(ovl) if isinstance(ovl, (list, tuple)) else overlay_frames(cost)[:ovl]
    if ofr:
        na = max(na, 4 * max(ofr) + 4)
    head_len = 3 + 2 * na + 3                          # tras las listas de animaciones: pagina y direccion del traje 'caminando con overlay' (walk_overlay_blob; pagina 0: no hay)
    body = bytearray()
    frames = {}
    pool, pool_idx = bytearray(), {}
    pool_off = []
    lists = {}
    sticky = set()                                     # fotogramas de overlay (animacion 4 * fotograma + direccion) que ni caminar ni inicio tocan
    rest_key = {}
    for anim in range(min(na, 8)):
        if anim >= 4:
            if 16 + anim > cost.num_anim:
                continue
            base_l = dict(cost.anim_limbs(8 + anim % 4))      # cabeza de inicio + quieto
            base_l.update(cost.anim_limbs(anim))
            poses = []
            for extra in ((16 + anim, 12 + anim) if two else (16 + anim,)):   # TALK_START (boca abierta) y TALK_STOP (cerrada): dos poses que se alternan; si no caben, solo la abierta
                limbs = dict(base_l)
                limbs.update(cost.anim_limbs(extra))
                limbs = {k: v for k, v in limbs.items() if v}
                if limbs:
                    seq = cost.steps(limbs)
                    if seq:
                        poses.append((limbs, seq[0]))
        else:
            limbs = cost.merged(anim)
            seq = cost.steps(limbs) if limbs else []
            if len(seq) > walk:
                seq = [seq[i * len(seq) // walk] for i in range(walk)]      # las poses de caminar, repartidas por igual
            poses = [(limbs, pos) for pos in seq]
        if not poses:
            continue
        mir = MIRROR_OLD_DIR[anim % 4] if anim % 4 < 2 else False
        offs = []
        for limbs, pos in poses:
            parts = cost.render(limbs, pos, mirror=mir)
            fr = cells_of(parts, emap_of(cost, emap))
            if fr is None:
                offs.append(0xFFFF)
                continue
            gx, gy, cw, ch, cells = fr
            key = (gx, gy, cw, ch, tuple((p, tuple(a), tuple(m), tuple(c)) for p, a, m, c in cells))
            if anim < 4 and not offs:
                rest_key[anim] = key
            if key not in frames:
                frames[key] = len(body)
                body += struct.pack('<bbBBB', max(-128, min(127, gx)), max(-128, min(127, gy)), cw, ch, len(cells))
                for p, pix, mask, col in cells:
                    full = all(m == 0xFF for m in mask)
                    uni = len(set(col)) == 1
                    rec = bytes([(1 if full else 0) | (2 if uni else 0)]) + bytes(pix) + (b'' if full else bytes(mask)) + (bytes(col[:1]) if uni else bytes(col))
                    if rec not in pool_idx:
                        pool_idx[rec] = len(pool_off)
                        pool_off.append(len(pool))
                        pool += rec
                    body += bytes([p, pool_idx[rec]])
            offs.append(frames[key])
        lists[anim] = offs
    for f in ofr:                                      # los fotogramas de overlay: reposo + talk stop + los miembros del fotograma
        for dr in range(4):
            anim = 4 * f + dr
            if anim > cost.num_anim or dr not in lists:
                continue
            limbs = dict(cost.merged(dr))
            if 16 + dr <= cost.num_anim:
                limbs.update(cost.anim_limbs(16 + dr))
            limbs.update(cost.anim_limbs(anim))
            limbs = {k: v for k, v in limbs.items() if v}
            seq = cost.steps(limbs) if limbs else []
            if not seq:
                continue
            fr = cells_of(cost.render(limbs, seq[0], mirror=MIRROR_OLD_DIR[dr] if dr < 2 else False), emap_of(cost, emap))
            if fr is None:
                continue
            gx, gy, cw, ch, cells = fr
            key = (gx, gy, cw, ch, tuple((p, tuple(a), tuple(m), tuple(c)) for p, a, m, c in cells))
            if key == rest_key.get(dr):                # igual que el reposo: no hace falta (el motor usa el reposo)
                continue
            if key not in frames:
                frames[key] = len(body)
                body += struct.pack('<bbBBB', max(-128, min(127, gx)), max(-128, min(127, gy)), cw, ch, len(cells))
                for p, pix, mask, col in cells:
                    full = all(m == 0xFF for m in mask)
                    uni = len(set(col)) == 1
                    rec = bytes([(1 if full else 0) | (2 if uni else 0)]) + bytes(pix) + (b'' if full else bytes(mask)) + (bytes(col[:1]) if uni else bytes(col))
                    if rec not in pool_idx:
                        pool_idx[rec] = len(pool_off)
                        pool_off.append(len(pool))
                        pool += rec
                    body += bytes([p, pool_idx[rec]])
            lists[anim] = [frames[key]]
            if overlay_kept(cost, anim, dr):
                sticky.add(anim)
    assert len(pool_off) <= 256, 'mas de 256 celdas distintas en un traje'
    body_base = head_len
    lst = bytearray()
    lists_base = body_base + len(body)
    head = bytearray(head_len)
    head[0] = na
    head[3 + 2 * na] = ext[0]
    struct.pack_into('<H', head, 4 + 2 * na, ext[1])
    for anim, offs in lists.items():
        struct.pack_into('<H', head, 3 + 2 * anim, lists_base + len(lst))
        lst.append(len(offs) | (0x80 if anim in sticky else 0))      # bit 7: overlay que caminar e inicio no quitan (el motor lo conserva)
        for o in offs:
            lst += struct.pack('<H', o if o == 0xFFFF else body_base + o)
    tab_base = lists_base + len(lst)
    pool_base = tab_base + 2 * len(pool_off)
    struct.pack_into('<H', head, 1, tab_base)
    tab = b''.join(struct.pack('<H', pool_base + o) for o in pool_off)
    return bytes(head) + bytes(body) + bytes(lst) + tab + bytes(pool)


def overlay_weight(cost, f):
    """Lo que cambia a la vista el fotograma de overlay f: la superficie de las imagenes de los miembros que nombra (el casco pesa mucho mas que una boca).
    Sirve para decidir cuales meter primero cuando no caben todos."""
    best = 0
    for dr in range(4):
        if 4 * f + dr > cost.num_anim:
            continue
        w = 0
        for limb, v in cost.anim_limbs(4 * f + dr).items():
            if v is None:
                continue
            code = cost.b[cost.cmds + v[0]] & 0x7F
            if code != 0x7B:
                pw, ph = cost.picture(limb, code)[:2]
                w += pw * ph
        best = max(best, w)
    return best


def overlay_kept(cost, anim, dr):
    """True si el fotograma de overlay `anim` (4 * fotograma + direccion dr) sigue puesto tras caminar y tras el inicio, como en ScummVM, donde cada
    animacion solo cambia los miembros que nombra: caminar (animacion dr) no nombra ninguno de los miembros que dibuja y el inicio
    (8 + dr) no les pone otra cosa (la cabeza de inicio del curandero es la misma que la de su mascara)."""
    own = {k: v for k, v in cost.anim_limbs(anim).items() if v is not None}      # los que dibuja (los que apaga, como la cabeza bajo la mascara, no cuentan:
    if not own or set(own) & set(cost.anim_limbs(dr)):                           # si caminar o el inicio los vuelven a encender, lo puesto sigue encima)
        return False
    init = cost.anim_limbs(8 + dr)
    return all(init[k] == v for k, v in own.items() if k in init)


def sticky_overlays(cost):
    """Fotogramas de overlay (animacion 4 * fotograma + direccion) que ni caminar ni inicio quitan: miembros que ellos no tocan (el casco, el sombrero)."""
    out = []
    for f in overlay_frames(cost):
        for dr in range(4):
            anim = 4 * f + dr
            if anim > cost.num_anim:
                continue
            if overlay_kept(cost, anim, dr):
                out.append((f, dr))
    return out


def walk_overlay_blob(cost, emap, f, dr0, walk=4):
    """Las poses de CAMINAR de un fotograma de overlay que se conserva al caminar (sticky_overlays): las de caminar con los miembros del fotograma f puestos
    (el casco de Melissa en Marte), de una direccion. Datos aparte (otra pagina); mismo formato que costume_blob con la direccion como animacion 0-3. None si no hay."""
    wanted = [(f, dr0)] if not f else [(f, dr) for g, dr in sticky_overlays(cost) if (g, dr) == (f, dr0)]       # f = 0: la caminata sola de esa direccion
    if not wanted:
        return None
    na = 4
    head_len = 3 + 2 * na + 3
    body, frm, pool, pool_idx, pool_off, lists = bytearray(), {}, bytearray(), {}, [], {}
    for f, dr in wanted:
        anim = dr
        limbs = dict(cost.merged(dr))
        if f:
            limbs.update(cost.anim_limbs(4 * f + dr))
        limbs = {k: v for k, v in limbs.items() if v}
        seq = cost.steps(limbs) if limbs else []
        if len(seq) > walk:
            seq = [seq[i * len(seq) // walk] for i in range(walk)]
        offs = []
        for pos in seq:
            fr = cells_of(cost.render(limbs, pos, mirror=MIRROR_OLD_DIR[dr] if dr < 2 else False), emap_of(cost, emap))
            if fr is None:
                offs.append(0xFFFF)
                continue
            gx, gy, cw, ch, cells = fr
            key = (gx, gy, cw, ch, tuple((p, tuple(a), tuple(m), tuple(c)) for p, a, m, c in cells))
            if key not in frm:
                frm[key] = len(body)
                body += struct.pack('<bbBBB', max(-128, min(127, gx)), max(-128, min(127, gy)), cw, ch, len(cells))
                for p, pix, mask, col in cells:
                    full = all(m == 0xFF for m in mask)
                    uni = len(set(col)) == 1
                    rec = bytes([(1 if full else 0) | (2 if uni else 0)]) + bytes(pix) + (b'' if full else bytes(mask)) + (bytes(col[:1]) if uni else bytes(col))
                    if rec not in pool_idx:
                        pool_idx[rec] = len(pool_off)
                        pool_off.append(len(pool))
                        pool += rec
                    body += bytes([p, pool_idx[rec]])
            offs.append(frm[key])
        if offs:
            lists[anim] = offs
    if not lists:
        return None
    assert len(pool_off) <= 256, 'mas de 256 celdas distintas en un traje'
    lst = bytearray()
    head = bytearray(head_len)
    head[0] = na
    lists_base = head_len + len(body)
    for anim, offs in lists.items():
        struct.pack_into('<H', head, 3 + 2 * anim, lists_base + len(lst))
        lst.append(len(offs))
        for o in offs:
            lst += struct.pack('<H', o if o == 0xFFFF else head_len + o)
    tab_base = lists_base + len(lst)
    pool_base = tab_base + 2 * len(pool_off)
    struct.pack_into('<H', head, 1, tab_base)
    tab = b''.join(struct.pack('<H', pool_base + o) for o in pool_off)
    return bytes(head) + bytes(body) + bytes(lst) + tab + bytes(pool)


SCALE4 = (1, 1)       # escala de los trajes de 4 bpp: 1/1; pack_data la cambia para un traje concreto (escala4_N en [trajes] del perfil)


def cells4(parts, emap):
    """Referencia del compositor del Z80 (PLAN_TRAJES4.md): compone las partes (Costume.render) sin escala y las trocea en celdas de 8x8 del formato B.
    Devuelve (dx, dy, cw, ch, [(cx | cy << 4, celda de 32 bytes, forma de 8 bytes)]): celda = 8 filas de 4 bytes, nibble alto = pixel de la izquierda,
    nibble = codigo Chroma (emap; 0 tambien es un color, el negro); forma = 1 donde hay pixel. Las celdas sin ningun pixel no salen."""
    x0, y0, x1, y1 = bounds(parts)
    if x1 <= x0 or y1 <= y0:
        return None
    cw, ch = (x1 - x0 + 7) // 8, (y1 - y0 + 7) // 8
    full = [[None] * (cw * 8) for _ in range(ch * 8)]
    for px, py, pix in parts:
        for y, row in enumerate(pix):
            for x, c in enumerate(row):
                if c:
                    full[py + y - y0][px + x - x0] = emap[c]
    num, den = SCALE4
    if (num, den) != (1, 1):             # escala solo para un traje concreto (escala4_N del perfil): cada pixel nuevo toma el color mas frecuente de su bloque de origen si al menos la mitad es opaco
        sx0, sx1 = (x0 * num) // den, -((-x1 * num) // den)
        sy0, sy1 = (y0 * num) // den, -((-y1 * num) // den)
        cw, ch = (sx1 - sx0 + 7) // 8, (sy1 - sy0 + 7) // 8
        sc = [[None] * (cw * 8) for _ in range(ch * 8)]
        for Y in range(sy0, sy1):
            ya, yb = -((-Y * den) // num), -((-(Y + 1) * den) // num)
            for X in range(sx0, sx1):
                xa, xb = -((-X * den) // num), -((-(X + 1) * den) // num)
                cnt, tot = {}, 0
                for yy in range(max(ya, y0), min(max(yb, ya + 1), y1)):
                    for xx in range(max(xa, x0), min(max(xb, xa + 1), x1)):
                        tot += 1
                        c = full[yy - y0][xx - x0] if (yy - y0) < len(full) and (xx - x0) < len(full[0]) else None
                        if c is not None:
                            cnt[c] = cnt.get(c, 0) + 1
                if tot and sum(cnt.values()) * 2 >= tot:
                    sc[Y - sy0][X - sx0] = max(cnt, key=lambda c: cnt[c])
        full, x0, y0 = sc, sx0, sy0
    cells = []
    for cy in range(ch):
        for cx in range(cw):
            cell, shape = bytearray(32), bytearray(8)
            for y in range(8):
                row = full[cy * 8 + y][cx * 8:cx * 8 + 8]
                for k, c in enumerate(row):
                    if c is not None:
                        shape[y] |= 0x80 >> k
                        cell[4 * y + k // 2] |= c << (4 if k % 2 == 0 else 0)
            if any(shape):
                cells.append((cx | (cy << 4), bytes(cell), bytes(shape)))
    return x0, y0, cw, ch, cells


WALK_OVL = 128         # clave de las poses de caminar con el overlay f puesto: WALK_OVL + 4 * f + direccion (PLAN_TRAJES4.md)
WALK_OVL_STEPS = 99   # pasos de caminar con overlay que se guardan (los de caminar sin overlay van todos)
ONESHOT_MAX = 8        # pasos como mucho de una animacion de una sola vez de un overlay parado
ACD_RMAX = 39         # referencias por fotograma como mucho (el bufer AC_RB del Z80)
CELL4 = 4             # bandera de celda de 4 bpp en el fondo de celdas: 32 bytes de pixeles y 8 de forma


def overlay_combos(cost):
    """Complementos que se suman (las gafas y el sombrero de Zak: script 150, animateActor 1 con Var[164], Var[167] y 68). En ScummVM cada
    animacion solo cambia los miembros que nombra, asi que varios fotogramas de overlay seguidos se suman; el Z80 guarda uno solo (AC_OVF).
    Complementos = miembros que no nombran caminar, parado, inicio ni hablar (animaciones 0-23); fotogramas de complemento = los de overlay que
    solo nombran complementos. Se recorren los estados (miembro -> imagen, por direccion) que salen de ponerlos en cualquier orden; los que no
    son el de un fotograma solo reciben un fotograma virtual (desde num_anim // 4 + 1; poses en las claves 4 * v + dir y WALK_OVL + 4 * v + dir).
    Devuelve ({v: [miembros por direccion]}, [(actual, fotograma, nuevo)]): las transiciones cuyo resultado no es el del fotograma solo
    (el Z80 las busca en ac_setfr; si no esta, AC_OVF = fotograma, como antes)."""
    base = set()
    for a in range(min(24, cost.num_anim + 1)):
        base |= set(cost.anim_limbs(a))
    named = {}
    for f in overlay_frames(cost):
        n = set()
        for dr in range(4):
            if 4 * f + dr <= cost.num_anim:
                n |= set(cost.anim_limbs(4 * f + dr))
        if n and not n & base:
            named[f] = n
    if not named:
        return {}, []

    def apply(sig, f):
        out = []
        for dr in range(4):
            d = dict(sig[dr])
            if 4 * f + dr <= cost.num_anim:
                d.update(cost.anim_limbs(4 * f + dr))
            out.append(frozenset((k, v) for k, v in d.items() if v is not None))
        return tuple(out)

    empty = tuple(frozenset() for _ in range(4))
    ids = {empty: 0}
    for f in named:                                     # el estado de cada fotograma solo: su propio numero (el primero, si dos dan lo mismo)
        ids.setdefault(apply(empty, f), f)
    own = {f: ids[apply(empty, f)] for f in named}
    virt, todo, trans = {}, [empty] + [apply(empty, f) for f in named], []
    nxt = cost.num_anim // 4 + 1
    seen = set()
    while todo:
        sig = todo.pop(0)
        if sig in seen:
            continue
        seen.add(sig)
        for f in named:
            t = apply(sig, f)
            if t not in ids:
                ids[t] = nxt
                virt[nxt] = [dict(t[dr]) for dr in range(4)]
                nxt += 1
            if ids[t] != own[f]:
                trans.append((ids[sig], f, ids[t]))
            todo.append(t)
    assert 4 * (nxt - 1) + 3 < WALK_OVL, 'demasiadas combinaciones de complementos'
    return virt, trans


def poses4(cost):
    """Las poses de un traje para los sprites de 4 bpp, por clave: {clave: [(miembros, posicion, espejo), ...]}. 0-3 caminar (todos los pasos;
    parado = el primero), 4-7 hablar (boca abierta y cerrada), 4 * f + dir el overlay f parado (sobre reposo + TALK_STOP, como costume_blob),
    WALK_OVL + 4 * f + dir caminar con el overlay f (solo si se conserva al caminar: overlay_kept)."""
    out = {}
    wanted = overlay_wanted(cost)
    for dr in range(4):
        mir = MIRROR_OLD_DIR[dr] if dr < 2 else False
        m = {k: v for k, v in cost.merged(dr).items() if v}
        if m:                                               # sin caminar ni parado (la planta de Maniac, traje 19: solo los fotogramas 3 y 4) siguen hablar y los overlays
            out[dr] = [(m, p, mir) for p in cost.steps(m)]
        if 16 + dr <= cost.num_anim:
            base = dict(cost.anim_limbs(8 + dr))
            base.update(cost.anim_limbs(4 + dr))
            tl = []
            for extra in (16 + dr, 12 + dr):
                l = dict(base)
                l.update(cost.anim_limbs(extra))
                l = {k: v for k, v in l.items() if v}
                if l:
                    tl.append((l, cost.steps(l)[0], mir))
            if tl:
                out[4 + dr] = tl
        for f in overlay_frames(cost):
            anim = 4 * f + dr
            if anim > cost.num_anim or not cost.anim_limbs(anim):
                continue
            l = dict(cost.merged(dr))
            if 16 + dr <= cost.num_anim:
                l.update(cost.anim_limbs(16 + dr))
            l.update(cost.anim_limbs(anim))
            l = {k: v for k, v in l.items() if v}
            if l:
                seq = cost.steps(l)
                own = [v for v in cost.anim_limbs(anim).values() if v]
                if 1 < len(seq) <= ONESHOT_MAX and any(v[2] and v[0] < v[1] for v in own):
                    out[anim] = [(l, p, mir) for p in seq]       # animacion de una sola vez (el miembro se para en su ultima imagen: los indigenas que se agachan): todos sus pasos, el motor los recorre y se queda en el ultimo
                else:
                    out[anim] = [(l, seq[0], mir)]
            if overlay_kept(cost, anim, dr) and f in wanted:    # caminar con el overlay: solo los detalles (sombrero, casco, mascara), no las poses enteras
                l = dict(cost.merged(dr))
                l.update(cost.anim_limbs(anim))
                l = {k: v for k, v in l.items() if v}
                if l:
                    seq = cost.steps(l)
                    if len(seq) > WALK_OVL_STEPS:                   # caminar con overlay: como mucho WALK_OVL_STEPS pasos, repartidos (si no, no cabe en 255 paginas)
                        seq = [seq[i * len(seq) // WALK_OVL_STEPS] for i in range(WALK_OVL_STEPS)]
                    out[WALK_OVL + anim] = [(l, p, mir) for p in seq]
    for v, per in overlay_combos(cost)[0].items():          # combinaciones de complementos (overlay_combos): se conservan al caminar (no nombran sus miembros)
        for dr in range(4):
            if dr not in out:
                continue
            mir = MIRROR_OLD_DIR[dr] if dr < 2 else False
            l = dict(cost.merged(dr))
            if 16 + dr <= cost.num_anim:
                l.update(cost.anim_limbs(16 + dr))
            l.update(per[dr])
            l = {k: x for k, x in l.items() if x}
            out[4 * v + dr] = [(l, cost.steps(l)[0], mir)]
            l = dict(cost.merged(dr))
            l.update(per[dr])
            l = {k: x for k, x in l.items() if x}
            out[WALK_OVL + 4 * v + dr] = [(l, p, mir) for p in cost.steps(l)]
    assert cost.num_anim < WALK_OVL and max(out, default=0) < 256, 'claves de animacion fuera de rango'
    return out


def cell_rec4(pix, shape, tr=None):
    """Registro de una celda de 4 bpp: banderas (CELL4; bit 0 forma completa; nibble alto = color transparente, uno que la celda no use: el 0 es
    el negro), 32 bytes de pixeles y 8 de forma."""
    used = {(pix[4 * y + k // 2] >> (4 if k % 2 == 0 else 0)) & 15 for y in range(8) for k in range(8) if shape[y] & (0x80 >> k)}
    if tr is None:
        tr = next((v for v in range(16) if v not in used), 0)
    return bytes([CELL4 | (1 if bytes(shape) == bytes([255] * 8) else 0) | (tr << 4)]) + bytes(pix) + bytes(shape)


def keys_blob4(keyframes, keys, cell_at):
    """Sub-bloque de animaciones (misma cabecera que costume_blob, sin fondo de celdas): na, u16 0, u16 lista por animacion, 3 bytes sin uso.
    Fotograma: s8 dx, s8 dy, u8 cw, u8 ch, u8 n y n x (u8 cx | cy << 4, u8 fondo, u8 indice en el fondo). Lista: u8 pasos | bit 7 (overlay que
    se conserva) y u16 por paso."""
    na = max(keys) + 1
    head_len = 3 + 2 * na + 3
    body, frames, lists = bytearray(), {}, {}
    for key in keys:
        offs = []
        for fr in keyframes[key][1]:
            if fr is None:
                offs.append(0xFFFF)
                continue
            gx, gy, cw, ch, refs = fr
            fk = (gx, gy, cw, ch, tuple(refs))
            if fk not in frames:
                frames[fk] = len(body)
                body += struct.pack('<bbBBB', gx, gy, cw, ch, len(refs))
                for p, gid in refs:
                    body += bytes([p]) + bytes(cell_at[gid])
            offs.append(frames[fk])
        lists[key] = offs
    lst = bytearray()
    head = bytearray(head_len)
    head[0] = na
    lists_base = head_len + len(body)
    for key, offs in lists.items():
        struct.pack_into('<H', head, 3 + 2 * key, lists_base + len(lst))
        lst.append(len(offs) | (0x80 if keyframes[key][0] else 0))
        for o in offs:
            lst += struct.pack('<H', o if o == 0xFFFF else head_len + o)
    return bytes(head) + bytes(body) + bytes(lst)


def costume4(cost, emap, limit=6100):
    """Un traje entero para los sprites de 4 bpp (PLAN_TRAJES4.md): sub-bloques de animaciones y fondos de celdas compartidos por todo el traje,
    cada bloque de `limit` bytes como mucho, por orden de uso (caminar y parado, hablar, overlays parados, caminar con overlay). Devuelve
    ([(claves, bytes)], [bytes de cada fondo]). Fondo: u16 offset de cada celda (desde el principio del fondo) y los registros (cell_rec4)."""
    em = emap_of(cost, emap)
    poses = poses4(cost)
    virt = overlay_combos(cost)[0]
    order = [k for k in range(4) if k in poses] + [k for k in range(4, 8) if k in poses] + \
        sorted(k for k in poses if 8 <= k < WALK_OVL) + sorted(k for k in poses if k >= WALK_OVL)
    recs, rec_id, keyframes = [], {}, {}
    for key in order:
        frs = []
        for limbs, pos, mir in poses[key]:
            fr = cells4(cost.render(limbs, pos, mirror=mir), em)
            if fr is None:
                frs.append(None)
                continue
            gx, gy, cw, ch, cells = fr
            assert -128 <= gx <= 127 and -128 <= gy <= 127, 'fotograma fuera de s8'
            assert len(cells) <= ACD_RMAX, 'demasiadas celdas en un fotograma'
            refs = []
            for p, pix, shape in cells:
                rec = cell_rec4(pix, shape)
                if rec not in rec_id:
                    rec_id[rec] = len(recs)
                    recs.append(rec)
                refs.append((p, rec_id[rec]))
            frs.append((gx, gy, cw, ch, refs))
        sticky = 8 <= key < WALK_OVL and (key // 4 in virt or overlay_kept(cost, key, key % 4))
        keyframes[key] = (sticky, frs)
    pools, cell_at, cur, size = [], {}, [], 0                     # fondos de celdas, en orden de primer uso
    for gid, rec in enumerate(recs):
        if cur and (size + 2 + len(rec) > limit or len(cur) >= 256):
            pools.append(cur)
            cur, size = [], 0
        cell_at[gid] = (len(pools), len(cur))
        cur.append(rec)
        size += 2 + len(rec)
    if cur:
        pools.append(cur)
    assert len(pools) <= 255, 'demasiados fondos de celdas'
    pool_blobs = []
    for pr in pools:
        tab, off = bytearray(), 2 * len(pr)
        for rec in pr:
            tab += struct.pack('<H', off)
            off += len(rec)
        pool_blobs.append(bytes(tab) + b''.join(pr))
    groups, cur = [], []
    for k in order:
        if cur and len(keys_blob4(keyframes, cur + [k], cell_at)) > limit:
            groups.append(cur)
            cur = []
        cur.append(k)
        assert len(keys_blob4(keyframes, cur, cell_at)) <= limit, 'la animacion %d no cabe en una pagina' % k
    if cur:
        groups.append(cur)
    return [(g, keys_blob4(keyframes, g, cell_at)) for g in groups], pool_blobs


def bounds(parts):
    xs = [x for x, y, p in parts] + [x + len(p[0]) for x, y, p in parts if p]
    ys = [y for x, y, p in parts] + [y + len(p) for x, y, p in parts]
    return (min(xs), min(ys), max(xs), max(ys)) if xs else (0, 0, 0, 0)


def paint(parts, canvas, ox, oy):
    for x0, y0, pix in parts:
        for y, row in enumerate(pix):
            for x, c in enumerate(row):
                if c:
                    X, Y = ox + x0 + x, oy + y0 + y
                    if 0 <= Y < len(canvas) and 0 <= X < len(canvas[0]):
                        canvas[Y][X] = EGA[c]


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 1
    d = sys.argv[1]
    cid = int(sys.argv[2])
    ix = scumm2.Index(d)
    cost = Costume(scumm2.resource(d, ix, 'costume', cid))
    print('traje %d: %d animaciones, formato %02X, espejo %s' % (cid, cost.num_anim, cost.format, cost.mirror))
    cell = 56
    rows = []
    for anim in range(cost.num_anim + 1):
        seq = cost.steps(anim)
        rows.append((anim, seq))
    cols = max((len(s) for a, s in rows), default=1)
    cols = min(cols, 8)
    W, H = cell * max(cols, 1), cell * len(rows)
    canvas = [[(40, 40, 40)] * W for _ in range(H)]
    for r, (anim, seq) in enumerate(rows):
        for c, pos in enumerate(seq[:cols]):
            parts = cost.render(anim, pos)
            paint(parts, canvas, c * cell + cell // 2, r * cell + cell - 8)
    if len(sys.argv) > 4 and sys.argv[4] == 'blob':
        import lfl2gfx as L
        emap = L.default_map({})
        blob = costume_blob(cost, emap)
        print('blob', len(blob), 'bytes')
        return 0
    out = sys.argv[3] if len(sys.argv) > 3 else 'costume%02d.png' % cid
    import lfl2gfx
    lfl2gfx.write_png(out, canvas)
    print('escrito', out)
    return 0


if __name__ == '__main__':
    sys.exit(main())
