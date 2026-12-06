#!/usr/bin/env python3
"""gen_font4.py: la fuente de la interfaz de Monkey (901.LFL, charset 1: 1 bit por pixel, 8 lineas, proporcional) -> V3/ENGINE/font4.bin, que incluye el
overlay E (ovle.asm). Son los caracteres 0-127 con 9 bytes cada uno: el avance (ancho + offsX; 0 si el caracter no existe) y las 8 filas, el pixel
de la izquierda en el bit 7. Todos los glifos de 901.LFL miden 8 lineas, offsX = offsY = 0 y como mucho 8 de ancho (salvo el 15, que no se usa);
si cambiara, el generador falla. Los datos son del juego: font4.bin no va al repositorio (.gitignore).
Uso: gen_font4.py [carpeta del juego] [salida]"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import charset4


def main():
    game = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', 'Monkey Island')
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, '..', '..', 'V3', 'ENGINE', 'font4.bin')
    cs = charset4.load(game, 1)
    if cs.bpp != 1 or cs.height != 8:
        raise SystemExit('901.LFL: se esperaba 1 bpp y 8 lineas (hay %d y %d)' % (cs.bpp, cs.height))
    blob = bytearray()
    for c in range(256):
        g = cs.glyph(c)
        if g is None:
            blob += bytes(9)
            continue
        w, h, ox, oy, rows = g
        if c == 15:                              # (el unico de 10 de ancho; no se usa)
            blob += bytes(9)
            continue
        if h != 8 or ox != 0 or oy != 0 or w > 8:
            if c < 128:
                raise SystemExit('caracter %d: %dx%d offs %d,%d: no cabe en 8 filas de un byte' % (c, w, h, ox, oy))
            blob += bytes(9)                          # (los de 128-255 que no caben, vacios)
            continue
        blob.append(cs.width(c))
        for r in rows:
            v = 0
            for x, px in enumerate(r):
                if px:
                    v |= 0x80 >> x
            blob.append(v)
    with open(out, 'wb') as f:
        f.write(blob)
    print('font4.bin: %d bytes' % len(blob))
    # font4e.bin: solo los caracteres 0-136 (del 137 al 255 la fuente esta vacia): es la que lleva el overlay E (ui4w.asm), 1.071 B menos
    with open(os.path.splitext(out)[0] + 'e.bin', 'wb') as f:
        f.write(blob[:137 * 9])


main()
