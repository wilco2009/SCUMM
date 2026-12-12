#!/usr/bin/env python3
"""estado.py: el estado del juego, descodificado (sala, camara, actores, verbos con su nombre y reparto de sprites).

    python -I estado.py                  del emulador ya arrancado con `emu.py arrancar`
    python -I estado.py --ranura 6       arranca uno propio, carga la partida, imprime y lo cierra
"""
import sys
import os

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from emu import Attached, Emu, symbols       # noqa: E402

NACT, ASIZE, NVERB, VSZ = 13, 0x40, 52, 19


def w16(b, o):
    v = b[o] | b[o + 1] << 8
    return v - 65536 if v > 32767 else v


def load_slot(e, sym, slot, wait=900):
    e.run(['POKE $%X %d $02' % (0x87C8, slot), 'WAIT %d' % wait])


def verb_name(e, sym, vid):
    e.run(['POKE $%X %d' % (sym['DBG_VERB'], vid), 'WAIT 8'])
    n = e.mem(sym['DBG_VLEN'], 1)[0]
    if n in (0, 255):
        return ''
    raw = e.mem(sym['UIBUF'], min(n, 96))
    return ''.join(chr(c) if 32 <= c < 127 else '.' for c in raw)


def state(e, sym, names=True):
    """{'sala', 'camara', 'actores': [...], 'verbos': [...], 'sprites': [...]}"""
    out = {'sala': e.mem(sym['CURROOM'], 1)[0], 'camara': [e.mem(sym['hv_cam'], 1)[0], e.mem(sym['hv_ytop'], 1)[0]]}
    a = e.mem(sym['ACTORS'], NACT * ASIZE)
    out['actores'] = []
    for n in range(NACT):
        r = a[n * ASIZE:(n + 1) * ASIZE]
        if r[0] == out['sala']:
            out['actores'].append({'actor': n, 'x': w16(r, 1), 'y': w16(r, 3), 'traje': w16(r, 5), 'mira': w16(r, 7), 'visible': r[10], 'fotograma': r[11]})
    v = e.mem(sym['VERBS'], NVERB * VSZ)
    out['verbos'] = []
    for n in range(1, NVERB):
        r = v[n * VSZ:(n + 1) * VSZ]
        if r[0] and r[5] and r[6] == 0:
            d = {'ranura': n, 'id': r[0], 'modo': r[5], 'x': w16(r, 11), 'y': w16(r, 13)}
            if names and not r[8] & 2:
                d['nombre'] = verb_name(e, sym, r[0])
            out['verbos'].append(d)
    # sprites: la lista de actores por profundidad (AL: pares y, actor) y lo que se eligio para cada uno (ASEL: +5 sprites, +6 modo)
    # el modo 2 es "no se dibuja": por estar fuera de la ventana o, si con los normales ya usados (aq_tot, 63) no le llegan, porque NO CABE
    al, sel = e.mem(sym['AL'], 2 * NACT), e.mem(sym['ASEL'], 8 * NACT)
    count, used = e.mem(sym['aq_n'], 1)[0], e.mem(sym['aq_tot'], 1)[0]
    ids = {x['actor'] for x in out['actores']}
    out['sprites'] = []
    for i in range(min(count, NACT)):
        actor = al[2 * i + 1]
        if actor in ids and sel[8 * i + 6] <= 2:
            n, mode = sel[8 * i + 5], sel[8 * i + 6]
            text = ['normales', 'extra', 'NO CABE' if used + n > 63 else 'sin dibujar'][mode]
            out['sprites'].append({'actor': actor, 'n': n, 'modo': text})
    return out


def show(s):
    print('sala %d  camara x=%d y=%d' % (s['sala'], s['camara'][0], s['camara'][1]))
    for a in s['actores']:
        print('  actor %(actor)2d  (%(x)4d,%(y)4d)  traje %(traje)3d  fotograma %(fotograma)3d  mira %(mira)3d  visible %(visible)d' % a)
    for v in s['verbos']:
        print('  verbo %(id)3d (ranura %(ranura)2d, modo %(modo)d)  (%(x)3d,%(y)3d)  ' % v + v.get('nombre', ''))
    for p in s['sprites']:
        print('  sprites: actor %(actor)2d: %(n)2d %(modo)s' % p)


def main():
    a = sys.argv[1:]
    sym = symbols()
    if a[:1] == ['--ranura']:
        e = Emu()
        e.start()
        try:
            load_slot(e, sym, int(a[1]))
            show(state(e, sym))
        finally:
            e.stop()
    else:
        show(state(Attached(), sym))


if __name__ == '__main__':
    main()
