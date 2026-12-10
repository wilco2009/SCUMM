#!/usr/bin/env python3
"""scumm4v3.py: Monkey Island 1 EGA (SCUMM v4) visto con el formato de v3old, para usar las herramientas de V3 y el motor del Z80 sin cambiarlos.

Las herramientas de V3 (scumm3res.Index / Room, el modelo, pack_data3, lfl3hr, costume3...) y el motor del Z80 leen el formato de v3old.
Monkey tiene el mismo contenido en otro envoltorio (scumm4res.py), asi que aqui se traduce:
  - cada sala se SINTETIZA como un NN.LFL de v3: cabecera de 29 bytes, cajas de 18 bytes y su matriz, imagen, OBIM, OBCD, EXCD, ENCD y
    scripts locales;
  - cada recurso (script, traje, sonido) como uno de v3: u16 tamano, las 2 letras y los datos.
Lo que v3 no tiene se guarda en V3View.extra[sala]: la escala de cada caja (box_scale), el bloque SA (scale_slots) y el numero de planos
de mascara (zplanes), para la escala de actores y la mascara.

Equivalencias (ScummVM, GF_SMALL_HEADER):
  OC   = OBCD con 2 bytes mas de cabecera: id en +6 (v3 +4), x +9, y +10, ancho +11, padre +12, walk_x +13, walk_y +15, direccion y alto +17,
         nombre +18, verbos desde +19 (ScummEngine_v4::resetRoomObject, getVerbEntrypoint). Los desplazamientos de los verbos y del nombre
         cuentan desde el principio del bloque: al quitar esos 2 bytes se restan 2.
  OI   = u16 id y la imagen (franjas como en v3: drawStripEGA con GF_16COLOR).
  BM   = imagen de la sala: SMAP y detras los planos de mascara encadenados (u16), como en v3 (Gdi::getZPlanes).
  BX   = u8 n, n x 20 bytes (SIZEOF_BOX: las 4 esquinas, mascara, banderas y u16 escala) y la matriz (mismo formato que v3: getNextBox).
  EN / EX = codigo; LS = u8 id y codigo; NL / SL = sonidos y scripts que carga la sala.
  Trajes: ClassicCostumeLoader usa ptr + 0 en v4 (GF_SMALL_HEADER) y ptr - 2 en v3 (GF_OLD_BUNDLE): con la cabecera de 4 bytes de v3 los
  datos quedan a la misma distancia de la base. Scripts: el codigo va tras la cabecera en los dos.
"""
import os
import struct

import scumm4res as R4


def _v3res(tag, payload):
    return struct.pack('<H', len(payload) + 4) + tag + payload


def is_v4(directory):
    try:
        names = {f.lower() for f in os.listdir(directory)}
    except OSError:
        return False
    return '000.lfl' in names and any(f.endswith('.lec') for f in names)


def _pad_zplane(img, nstrips):
    """Algunas salas (96, la 'part1'...) acaban la imagen justo despues de la SMAP: el primer plano de mascara empieza al final y su tabla de
    desplazamientos no esta. ScummVM leeria lo que haya detras; aqui se completa con ceros (desplazamiento 0 = franja sin mascara)."""
    zp = struct.unpack_from('<H', img, 0)[0]
    need = zp + 2 + 2 * nstrips                    # (el plano empieza con un u16: la tabla de tiras va en +2)
    return img + bytes(max(0, need - len(img)))


def count_zplanes(smap):
    """Planos de mascara de una imagen (ScummEngine::initRoomSubBlocks, GF_SMALL_HEADER y GF_16COLOR: desplazamientos u16 en cadena, hasta 4)."""
    n, p = 0, 0
    off = struct.unpack_from('<H', smap, 0)[0]
    while off and n < 4 and p + off + 2 <= len(smap):
        n += 1
        p += off
        off = struct.unpack_from('<H', smap, p)[0]
    return n


class V3View:
    """Indice de Monkey con la interfaz de scumm3res.Index: file, resource, rooms, res, classes, owner, state, num_objects y game."""

    TYPES = ('room', 'costume', 'script', 'sound')

    def __init__(self, directory, game, on_game):
        self.v4 = R4.Index(directory)
        self.dir = directory
        self.classes, self.owner, self.state = self.v4.classes, self.v4.owner, self.v4.state
        self.num_objects = len(self.classes)
        self.res = {}
        for k in ('costume', 'script', 'sound'):
            self.res[k] = [((r, o) if (r and o != 0xFFFFFFFF) else (0, None)) for r, o in self.v4.res[k]]
        self.res['room'] = [((i, 0) if r else (0, None)) for i, (r, o) in enumerate(self.v4.res['room'])]
        self._files = {}
        self.extra = {}
        self.game = game
        for f in on_game:
            f(game)

    def rooms(self):
        return [r for r in range(len(self.res['room'])) if self.res['room'][r][1] is not None and self.file(r) is not None]

    def resource(self, kind, i):
        if kind == 'room':
            return self.file(i)
        if i >= len(self.res[kind]) or self.res[kind][i][1] is None:
            return None
        b = self.v4.resource(kind, i)
        if kind == 'costume':
            return b                                 # tal cual: costume3.Costume4 lo lee con la cabecera de 6 bytes (ptr + 0 en ScummVM)
        if kind == 'sound':
            return self._wa(b)
        body = b[6:]
        if kind == 'script' and i == 65 and body[76:80] == b'\xe8\x00\xf4\x01':
            # El script 65 funde la jarra de grog (celda del pirata, sala 31): var232 = 500 y baja 1/2/3/5 por vuelta segun la sala. Con la velocidad
            # de esta placa no da tiempo a cruzar el pueblo hasta la celda; decision del usuario 2026-12-10: x6 (500 -> 3000, prueba del usuario 2026-12-10: con 700 no lo veia cambiar)
            body = body[:78] + struct.pack('<H', 3000) + body[80:]
        return _v3res(b[4:6], body)

    @staticmethod
    def _wa(so):
        """El bloque WA (PC speaker / PCjr, Player_V2) de un SO, con su cabecera de 6 bytes, como lo carga readSoundResourceSmallHeader con
        PCjr; None si no lo hay (los 19 de musica Roland del disco 9). Los desplazamientos de Player_V2 cuentan desde el principio del bloque
        (_header_len = 6 sin GF_OLD_BUNDLE): sound3vgm.py lo lee con esa cabecera."""
        p = 6
        while p + 6 <= len(so):
            size, tag = struct.unpack_from('<I2s', so, p)
            if size < 6 or p + size > len(so):
                return None
            if tag == b'WA':
                return so[p:p + size]
            p += size
        return None

    def file(self, num):
        if num not in self._files:
            ok = 0 < num < len(self.res['room']) and self.res['room'][num][1] is not None
            self._files[num] = self._synth(num) if ok else None
        return self._files[num]

    def _synth(self, num):
        d, lf = self.v4.room_lf(num)
        size, tag = struct.unpack_from('<I2s', d, lf)
        assert tag == b'LF', (num, tag)
        rsize, rtag = struct.unpack_from('<I2s', d, lf + 8)
        assert rtag == b'RO', (num, rtag)
        sub = R4.blocks(d, lf + 14, lf + 8 + rsize)

        def get(t):
            return [d[p:p + s] for tt, p, s in sub if tt == t]
        hd = get('HD')[0]
        w, h, nobj = struct.unpack_from('<HHH', hd, 6)
        if h == 0 or not get('BM'):
            return None                              # 'fighting' y 'roland': sin imagen
        ocs = get('OC')
        ois = {struct.unpack_from('<H', oi, 6)[0]: oi for oi in get('OI')}
        bx = get('BX')
        bm = get('BM')[0]
        ex = (get('EX') or [None])[0]
        en = (get('EN') or [None])[0]
        nl = (get('NL') or [bytes(6)])[0][6:]
        sl = (get('SL') or [bytes(6)])[0][6:]
        sounds = [x for x in nl if x]
        scripts = [x for x in sl if x]
        locs = [(ls[6], ls[7:]) for ls in get('LS')]
        n = len(ocs)
        hdr_len = 29 + 4 * n + len(sounds) + len(scripts) + 3 * len(locs) + 1
        body = bytearray()

        def pos():
            return hdr_len + len(body)
        box_off = 0
        scales = []
        if bx and len(bx[0]) > 7 and bx[0][6]:
            b = bx[0]
            nb = b[6]
            box_off = pos()
            body.append(nb)
            for k in range(nb):
                q = 7 + 20 * k
                body += b[q:q + 18]
                scales.append(struct.unpack_from('<H', b, q + 18)[0])
            body += b[7 + 20 * nb:]
        image_off = pos()
        body += _pad_zplane(bm[6:], w // 8)
        obim, obcd = [], []
        for oc in ocs:
            oi = ois.get(struct.unpack_from('<H', oc, 6)[0])
            if oi is not None and len(oi) > 8:
                obim.append(pos())
                body += _pad_zplane(oi[8:], oc[11])
            else:
                obim.append(0)
        for oc in ocs:
            blk = bytearray(struct.pack('<H', len(oc) - 2) + oc[4:6] + oc[6:])
            blk[16] = (oc[18] - 2) & 0xFF            # el nombre
            p = 17
            while blk[p]:
                struct.pack_into('<H', blk, p + 1, struct.unpack_from('<H', blk, p + 1)[0] - 2)
                p += 3
            obcd.append(pos())
            body += blk
        excd_off = encd_off = 0
        if ex is not None:
            excd_off = pos()
            body += ex[6:]
        if en is not None:
            encd_off = pos()
            body += en[6:]
        loc_offs = []
        for sid, code in locs:
            loc_offs.append((sid, pos()))
            body += code
        total = hdr_len + len(body)
        if total > 0xFFFF:
            raise ValueError('sala %d: %d bytes (no cabe en los u16 de v3)' % (num, total))
        hdr = bytearray(29)
        struct.pack_into('<HHHHHH', hdr, 0, total, 0, w, h, 0, image_off)
        hdr[20] = n
        struct.pack_into('<H', hdr, 0x15, box_off)
        hdr[23], hdr[24] = len(sounds), len(scripts)
        struct.pack_into('<HH', hdr, 0x19, excd_off, encd_off)
        for o in obim + obcd:
            hdr += struct.pack('<H', o)
        hdr += bytes(sounds) + bytes(scripts)
        for sid, o in loc_offs:
            hdr += struct.pack('<BH', sid, o)
        hdr.append(0)
        assert len(hdr) == hdr_len
        self.extra[num] = dict(box_scale=scales, scale_slots=(get('SA') or [b''])[0][6:], zplanes=count_zplanes(bm[6:]))
        return bytes(hdr + body)
