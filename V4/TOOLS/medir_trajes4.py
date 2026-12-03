#!/usr/bin/env python3
"""medir_trajes4.py: M3-6 etapa 1 (V4/PLAN_M3.md). Cuanto ocuparian los trajes de Monkey en celdas de 4 bpp (formato B: celda de 32 B + forma de 8 B) frente a las
de hoy (formato A, V4/preview_hr/cost/*.bin). Las posturas son las mismas que elige el conversor (costume3.costume_poses: andar con `walk` pasos, quieto, inicio, hablar y
los fotogramas especiales que piden los scripts, 2 pasos) y las celdas se hacen con costume2.cells4 con la identidad como emap (el nibble es el indice del color del
traje: el motor aplica la paleta del traje y la del actor).
Estimacion de B por traje: 40 B por celda distinta + 3 B por referencia (posicion + indice) + 8 B por fotograma. Uso: medir_trajes4.py [traje ...]"""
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
COST = os.path.join(HERE, '..', 'preview_hr', 'cost')
ID = {i: i for i in range(16)}


def size_a(cid):
    tot = 0
    for tag in ('', 'X', 'Y', 'Z', 'W'):
        p = os.path.join(COST, 'COST%03d%s.bin' % (cid, tag))
        if os.path.exists(p):
            tot += os.path.getsize(p)
    return tot


def size_b(cost, cls, ex, walk):
    poses = C.costume_poses(cost, cls, ex, walk, True, 2)
    cells, refs, frames = {}, 0, 0
    big = 0
    for anim, steps in poses.items():
        for parts in steps:
            fr = C2.cells4(parts, ID)
            if fr is None:
                continue
            frames += 1
            _, _, cw, ch, lst = fr
            big = max(big, len(lst))
            for pos, cell, shape in lst:
                cells[(cell, shape)] = 1
                refs += 1
    return 40 * len(cells) + 3 * refs + 8 * frames, len(cells), refs, frames, big


def main():
    only = {int(a) for a in sys.argv[1:]}
    ix = R.Index(GAME)
    by = C.frames_by_costume(C.scan_frames(ix))
    tot_a = tot_b = 0
    print('traje   formato A   formato B (walk 2)   celdas distintas   refs   fotogramas   mayor (celdas)   x')
    for cid in range(len(ix.res['costume'])):
        data = ix.resource('costume', cid)
        if not data or (only and cid not in only):
            continue
        try:
            cost = C.load_costume(data)
            cost.cid = cid
            cls, ex = C.wanted_frames(cost, by.get(cid, {}))
            b, n, refs, fr, big = size_b(cost, cls, ex, 2)
        except Exception as e:
            print('%4d  ERROR %s: %s' % (cid, type(e).__name__, e))
            continue
        a = size_a(cid)
        tot_a += a
        tot_b += b
        print('%4d  %9d  %9d  %8d  %6d  %6d  %5d   %.2f' % (cid, a, b, n, refs, fr, big, b / a if a else 0))
    print('total A %d  B %d  (x%.2f)' % (tot_a, tot_b, tot_b / tot_a if tot_a else 0))


main()
