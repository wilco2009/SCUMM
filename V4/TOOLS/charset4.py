#!/usr/bin/env python3
"""Juegos de caracteres de SCUMM v4 (Monkey Island 1 EGA): 901-904.LFL (ScummEngine_v4::loadCharset, CharsetRendererCommon::setCurID,
CharsetRendererClassic::getCharWidth / prepareDraw / drawBitsN de engines/scumm).

Formato (el recurso es el fichero sin sus 4 primeros bytes: _fontPtr = recurso + 17 = fichero + 21):
  +0 u8 bits por pixel (1, 2), +1 u8 alto de la fuente, +2 u16 numero de caracteres,
  +4 + 4 * c  u32 desplazamiento (desde _fontPtr) del caracter c (0 = no existe),
  caracter: u8 ancho, u8 alto, s8 offsX, s8 offsY y las filas de bpp bits por pixel, MSB primero, sin relleno entre filas (el bit que queda
  al acabar una fila sigue con la siguiente; solo se lee otro byte cuando se acaban los 8 bits).
El avance de un caracter es ancho + offsX (getCharWidth); la anchura de una cadena es la suma (getStringWidth sin codigos).
Uso: charset4.py DIR n texto   -> anchura y dibujo en ASCII
"""
import os
import struct
import sys


class Charset:
    def __init__(self, data):
        self.d = data
        self.f = 21 - 4 + 4 - 4       # _fontPtr = fichero + 21 (recurso + 17, y el recurso empieza en el byte 4)
        self.f = 21
        self.bpp = data[self.f]
        self.height = data[self.f + 1]
        self.nchars = struct.unpack_from('<H', data, self.f + 2)[0]

    def offs(self, c):
        return struct.unpack_from('<I', self.d, self.f + c * 4 + 4)[0] if c < self.nchars else 0

    def width(self, c):
        """getCharWidth: el avance del caracter."""
        o = self.offs(c)
        if not o:
            return 0
        p = self.f + o
        return self.d[p] + struct.unpack_from('<b', self.d, p + 2)[0]

    def glyph(self, c):
        """(ancho, alto, offsX, offsY, filas de colores) o None."""
        o = self.offs(c)
        if not o:
            return None
        p = self.f + o
        w, h, ox, oy = self.d[p], self.d[p + 1], struct.unpack_from('<b', self.d, p + 2)[0], struct.unpack_from('<b', self.d, p + 3)[0]
        src = p + 4
        bits = self.d[src]
        src += 1
        nb = 8
        rows = []
        for _ in range(h):
            row = []
            for _ in range(w):
                row.append((bits >> (8 - self.bpp)) & 0xFF)
                bits = (bits << self.bpp) & 0xFF
                nb -= self.bpp
                if nb == 0:
                    bits = self.d[src] if src < len(self.d) else 0
                    src += 1
                    nb = 8
            rows.append(row)
        return w, h, ox, oy, rows

    def string_width(self, s):
        return sum(self.width(c) for c in s)


def load(gamedir, n):
    return Charset(open(os.path.join(gamedir, '90%d.LFL' % n), 'rb').read())


if __name__ == '__main__':
    cs = load(sys.argv[1], int(sys.argv[2]))
    txt = sys.argv[3].encode('latin-1')
    print('bpp', cs.bpp, 'alto', cs.height, 'anchura', cs.string_width(txt))
    x = 0
    canvas = [[' '] * (cs.string_width(txt) + 4) for _ in range(cs.height + 4)]
    for c in txt:
        g = cs.glyph(c)
        if g:
            w, h, ox, oy, rows = g
            for y in range(h):
                for xx in range(w):
                    if rows[y][xx]:
                        canvas[y + oy][x + ox + xx] = '#'
        x += cs.width(c)
    print('\n'.join(''.join(r) for r in canvas))
