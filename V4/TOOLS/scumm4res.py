#!/usr/bin/env python3
"""Lector de recursos de SCUMM v4 (Monkey Island 1 EGA, DOS): ScummEngine_v4 de ScummVM (engines/scumm).

Primera version (2026-12-01): indice, discos y bloques de las salas, para medir el juego (ver V4/ESTUDIO_V4.md). Todavia no decodifica
imagenes, objetos ni scripts: eso lo hara cuando se adapten las herramientas de V3.

Formato (resource_v4.cpp, resource.cpp, room.cpp):
  000.LFL     indice SIN cifrar (getEncByte: v4, sala 0 o >= 900 -> 0). Bloques u32 tamano + 2 letras:
                RN  nombres de sala: (u8 sala, 9 bytes XOR 0xFF) hasta sala 0
                0R          salas: u16 n y n x (u8 disco, u32 0); el desplazamiento del LF esta en la tabla FO del disco
                0S 0N 0C    scripts, sonidos y trajes: u16 n y n x (u8 sala, u32 desplazamiento desde el RO de su LF)
                0O  objetos globales: u16 n y n x (u24 clases, u8 dueno (4 bits bajos) / estado (4 altos))
  DISKnn.LEC  cifrado con XOR 0x69. Un bloque LE con FO (tabla de salas del disco) y un LF por sala: u16 numero de sala, el RO de la sala y
              detras los recursos globales que viven en ese disco (SC scripts, CO trajes, SO sonidos).
  RO          HD (u16 ancho, u16 alto, u16 objetos), BX (cajas: u8 n y n x 20 bytes, SIZEOF_BOX con GF_SMALL_HEADER; detras la matriz),
              SA (escalas), BM (imagen de la sala y mascaras), OI (imagen de objeto), NL/SL (sonidos y scripts que carga la sala),
              OC (codigo de objeto), EX/EN (salida y entrada), LC (numero de locales), LS (script local: u8 id y codigo).
  90x.LFL     juegos de caracteres (loadCharset de v4).
Todas las cabeceras miden 6 bytes (_resourceHeaderSize = 6, GF_SMALL_HEADER).

Uso:
  scumm4res.py DIR index      resumen del indice
  scumm4res.py DIR medir      salas (tamano, bloques), scripts, trajes y sonidos, con totales
"""
import os
import struct
import sys
from collections import Counter

KEY = 0x69


def blocks(b, p, end):
    """(tag, inicio del bloque, tamano) de los bloques entre p y end."""
    out = []
    while p + 6 <= end:
        size, tag = struct.unpack_from('<I2s', b, p)
        if size < 6 or p + size > end:
            raise ValueError('bloque roto en %d: %r %d' % (p, tag, size))
        out.append((tag.decode('latin-1'), p, size))
        p += size
    return out


class Index:
    TYPES = {'0R': 'room', '0S': 'script', '0N': 'sound', '0C': 'costume'}

    def __init__(self, directory):
        self.dir = directory
        b = open(self.path('000.LFL'), 'rb').read()
        self.res = {}
        self.room_names = {}
        for tag, p, size in blocks(b, 0, len(b)):
            q = p + 6
            if tag == 'RN':
                while b[q]:
                    self.room_names[b[q]] = bytes(x ^ 0xFF for x in b[q + 1:q + 10]).split(b'\0')[0].decode('latin-1')
                    q += 10
            elif tag in self.TYPES:
                n = struct.unpack_from('<H', b, q)[0]
                q += 2
                self.res[self.TYPES[tag]] = [struct.unpack_from('<BI', b, q + 5 * i) for i in range(n)]
            elif tag == '0O':
                n = struct.unpack_from('<H', b, q)[0]
                q += 2
                self.classes = [b[q + 4 * i] | b[q + 4 * i + 1] << 8 | b[q + 4 * i + 2] << 16 for i in range(n)]
                self.owner = [b[q + 4 * i + 3] & 15 for i in range(n)]
                self.state = [b[q + 4 * i + 3] >> 4 for i in range(n)]
        self.disks = {}
        self.fo = {}

    def path(self, name):
        for f in os.listdir(self.dir):
            if f.lower() == name.lower():
                return os.path.join(self.dir, f)
        raise FileNotFoundError(name)

    def disk(self, n):
        if n not in self.disks:
            self.disks[n] = bytes(x ^ KEY for x in open(self.path('DISK%02d.LEC' % n), 'rb').read())
        return self.disks[n]

    def valid(self, kind):
        """ids con recurso: (id, disco/sala, desplazamiento)."""
        return [(i, r, o) for i, (r, o) in enumerate(self.res[kind]) if r and o != 0xFFFFFFFF]

    def room_lf(self, room):
        """(datos del disco, inicio del LF) de una sala: 0R solo da el disco (desplazamiento 0); el del LF esta en la tabla FO del disco
        (readRoomsOffsets: GF_SMALL_HEADER, byte 12 del fichero: u8 n y n x (u8 sala, u32 desplazamiento))."""
        disk = self.res['room'][room][0]
        d = self.disk(disk)
        if disk not in self.fo:
            self.fo[disk] = {d[13 + 5 * i]: struct.unpack_from('<I', d, 14 + 5 * i)[0] for i in range(d[12])}
        return d, self.fo[disk][room]

    def resource(self, kind, i):
        """Bytes del bloque (con su cabecera) de un script, traje o sonido. 0S/0C/0N dan la SALA y el desplazamiento desde el RO de su LF
        (LF + 8: tras la cabecera y el numero de sala)."""
        room, off = self.res[kind][i]
        d, lf = self.room_lf(room)
        p = lf + 8 + off
        size = struct.unpack_from('<I', d, p)[0]
        return d[p:p + size]

    def room(self, room):
        d, lf = self.room_lf(room)
        size, tag = struct.unpack_from('<I2s', d, lf)
        assert tag == b'LF', (room, tag)
        assert struct.unpack_from('<H', d, lf + 6)[0] == room
        rsize, rtag = struct.unpack_from('<I2s', d, lf + 8)
        assert rtag == b'RO', (room, rtag)
        ro = ('RO', lf + 8, rsize)
        sub = blocks(d, ro[1] + 6, ro[1] + ro[2])
        hd = [x for x in sub if x[0] == 'HD'][0]
        w, h, nobj = struct.unpack_from('<HHH', d, hd[1] + 6)
        return dict(width=w, height=h, objects=nobj, size=ro[2], blocks=Counter(t for t, _, _ in sub),
                    bytes={t: sum(s for tt, _, s in sub if tt == t) for t in set(t for t, _, _ in sub)})


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 1
    ix = Index(sys.argv[1])
    cmd = sys.argv[2]
    if cmd == 'index':
        for k in ('room', 'script', 'sound', 'costume'):
            v = ix.valid(k)
            print('%-8s %4d entradas, %4d validas (ids %d-%d)' % (k, len(ix.res[k]), len(v), v[0][0], v[-1][0]))
        print('objetos globales: %d' % len(ix.classes))
        print('discos: %s' % sorted(set(r for r, o in ix.res['room'] if r)))
        return 0
    if cmd == 'medir':
        rooms = [i for i, _, _ in ix.valid('room')]
        tot = Counter()
        hs, ws = Counter(), []
        print('| Sala | Nombre | Ancho x alto | Objetos | RO (B) | BM (B) | Locales |')
        print('|---|---|---|---|---|---|---|')
        for r in rooms:
            x = ix.room(r)
            for t, s in x['bytes'].items():
                tot[t] += s
            hs[x['height']] += 1
            ws.append(x['width'])
            print('| %d | %s | %dx%d | %d | %d | %d | %d |' % (r, ix.room_names.get(r, ''), x['width'], x['height'], x['objects'], x['size'],
                                                         x['bytes'].get('BM', 0), x['blocks'].get('LS', 0)))
        print()
        print('salas: %d; altos: %s; ancho maximo %d' % (len(rooms), dict(hs), max(ws)))
        print('bytes por bloque de sala: %s' % dict(tot.most_common()))
        for k in ('script', 'costume', 'sound'):
            sz = [len(ix.resource(k, i)) for i, _, _ in ix.valid(k)]
            print('%-8s %4d, %8d B (mayor %d)' % (k, len(sz), sum(sz), max(sz)))
        return 0
    print(__doc__)
    return 1


if __name__ == '__main__':
    sys.exit(main())
