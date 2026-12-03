#!/usr/bin/env python3
"""Maqueta de la interfaz de Monkey (verbos, frase e inventario) como la dibujaria ScummVM: fuente 901.LFL (charset4.py), cada verbo en su (left, top)
en pixeles, color del verbo. Arranca el modelo hasta el fotograma N y vuelca la zona de abajo (lineas 144-199) a un PNG (320 x 56, ampliado x2).
Uso: preview_ui4.py fotograma salida.png"""
import os
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'V3', 'TOOLS'))
sys.path.insert(0, HERE)
import charset4
import vmmodel3 as M

GAME = os.path.join(HERE, '..', 'Monkey Island')
EGA = [(0, 0, 0), (0, 0, 170), (0, 170, 0), (0, 170, 170), (170, 0, 0), (170, 0, 170), (170, 85, 0), (170, 170, 170),
       (85, 85, 85), (85, 85, 255), (85, 255, 85), (85, 255, 255), (255, 85, 85), (255, 85, 255), (255, 255, 85), (255, 255, 255)]


def png(path, w, h, rows):
    raw = b''.join(b'\0' + bytes(c for px in r for c in px) for r in rows)
    def chunk(t, d):
        c = struct.pack('>I', len(d)) + t + d
        return c + struct.pack('>I', zlib.crc32(t + d) & 0xFFFFFFFF)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))


def main():
    frames = int(sys.argv[1])
    out = sys.argv[2]
    w = M.World(GAME)
    vm = M.VM(w, seed=1, protection=False, sound_mode='timed')
    import random
    rng = random.Random(1)
    nxt = 30
    vm.run_script(1, False, False, [0] * M.NUM_LOCAL)
    for _ in range(frames):
        nxt -= 1
        if nxt <= 0:
            x, y = M.random_click(vm, rng)
            vm.pending.append(('click', x, y))
            nxt = rng.randint(15, 60)
        vm.frame += 1
        M.protection_hook(vm)
        vm.step_frame(max(1, vm.vars[M.VAR_TIMER_NEXT]))
        vm.trace = []
    cs = charset4.load(GAME, 1)
    W, H = 320, 56
    img = [[(0, 0, 0)] * W for _ in range(H)]
    n = 0
    for vs in vm.verbs:
        if not vs.verbid or vs.curmode == 0 or vs.saveid or vs.type != 0:
            continue
        txt = bytes(vm.convert_message_to_string(vs.name)) if hasattr(vm, 'convert_message_to_string') else bytes(vs.name)
        txt = txt.rstrip(b'\0')
        col = vs.dimcolor if vs.curmode == 2 else vs.color
        x = vs.left
        if vs.center:
            x -= cs.string_width(txt) // 2
        y0 = vs.top - 144
        print('verbo %3d  x=%3d y=%3d color=%2d %r' % (vs.verbid, vs.left, vs.top, col, txt))
        n += 1
        for c in txt:
            g = cs.glyph(c)
            if g:
                gw, gh, ox, oy, rows = g
                for yy in range(gh):
                    for xx in range(gw):
                        px, py = x + ox + xx, y0 + oy + yy
                        if rows[yy][xx] and 0 <= px < W and 0 <= py < H:
                            img[py][px] = EGA[col & 15]
            x += cs.width(c)
    big = []
    for r in img:
        rr = [p for p in r for _ in range(2)]
        big.append(rr)
        big.append(rr)
    png(out, W * 2, H * 2, big)
    print('sala', vm.cur_room, 'verbos', n)


main()
