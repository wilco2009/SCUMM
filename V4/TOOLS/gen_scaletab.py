#!/usr/bin/env python3
"""gen_scaletab.py: las tablas FIJAS del escalado de actores de Monkey (M3-6 etapa 3), para el overlay F (V3/ENGINE/ovf_scale.asm): 1.792 bytes
= 7 paginas de 256 B, alineadas en el overlay (solo lectura):
  +0    T_SCALE   smallCostumeScaleTable de ScummVM (TOOLS/escala/scaletab.bin)
  +256  NIBT      pext de 4 bits: (Knib << 4 | nib) -> bits de nib que Knib conserva, juntados a la derecha
  +512  NIBT+256  popcount de un nibble (indices 0-15; el resto, ceros)
  +768  XFT       4 paginas de cambio de mitad: v & $F0, v >> 4, (v & $0F) << 4, v & $0F
Salida: V3/ENGINE/ovf_tab.bin (lo incluye ovf_scale.asm con INCBIN)."""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', '..', 'V3', 'ENGINE', 'ovf_tab.bin')


def build():
    tab = open(os.path.join(HERE, 'escala', 'scaletab.bin'), 'rb').read()
    assert len(tab) == 256
    nib = bytearray(256)
    for k in range(16):
        for v in range(16):
            out = 0
            for j in range(3, -1, -1):
                if (k >> j) & 1:
                    out = (out << 1) | ((v >> j) & 1)
            nib[k << 4 | v] = out
    pop = bytearray(256)
    for k in range(16):
        pop[k] = bin(k).count('1')
    xft = bytearray(1024)
    for v in range(256):
        xft[v] = v & 0xF0
        xft[256 + v] = v >> 4
        xft[512 + v] = (v & 0x0F) << 4
        xft[768 + v] = v & 0x0F
    return bytes(tab) + bytes(nib) + bytes(pop) + bytes(xft)


if __name__ == '__main__':
    data = build()
    assert len(data) == 1792
    old = open(OUT, 'rb').read() if os.path.exists(OUT) else None
    if old != data:
        open(OUT, 'wb').write(data)
    print('ovf_tab.bin', len(data))
