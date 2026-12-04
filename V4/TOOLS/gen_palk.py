#!/usr/bin/env python3
"""gen_palk.py: el color que cada traje de Monkey (v4) pone en el indice 0 de su paleta de 16 colores -> V3/ENGINE/palk.bin (128 bytes, uno por traje; 0 = sin traje
o paleta identidad), que incluye el overlay E (ovle.asm, ove_setpal).

Los 115 trajes llevan la paleta del traje (pal16, ClassicCostumeRenderer::setPalette de v4: mientras el actor no tenga la suya, 0xFF, el color del indice i es pal16[i]) y
todas son la identidad con el 0 intercambiado por k (el indice 0 es transparente y el negro hay que codificarlo con otro): pal16[0] = k y pal16[k] = 0. costume4b.py mete
pal16 en los datos (los pixeles ya van con el color final) y el motor solo necesita k para traducir el indice de actorOps 11 (Actor::setPalette(i, j) cambia el color
del indice i: i -> pal16[i]). Si algun traje no fuera asi, el generador falla. Los datos son del juego: palk.bin no va al repositorio (.gitignore).
Uso: gen_palk.py [carpeta del juego] [salida]"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'V3', 'TOOLS'))
sys.path.insert(0, HERE)
import scumm3res as R       # noqa: E402
import costume3 as C        # noqa: E402


def swap_of(pal16):
    """k tal que pal16 = identidad con 0 y k intercambiados (0 si es la identidad); None si no lo es."""
    p = list(pal16[:16])
    if p == list(range(16)):
        return 0
    k = p[0]
    q = list(range(16))
    q[0], q[k] = k, 0
    return k if p == q and 0 < k < 16 else None


def table(game):
    ix = R.Index(game)
    out = bytearray(128)
    for cid in range(min(128, len(ix.res['costume']))):
        data = ix.resource('costume', cid)
        if not data:
            continue
        k = swap_of(C.Costume4(data).pal16)
        if k is None:
            raise SystemExit('traje %d: la paleta del traje no es una identidad con el 0 intercambiado' % cid)
        out[cid] = k
    return bytes(out)


def main():
    game = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', 'Monkey Island')
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, '..', '..', 'V3', 'ENGINE', 'palk.bin')
    with open(out, 'wb') as f:
        f.write(table(game))


if __name__ == '__main__':
    main()
