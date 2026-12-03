#!/usr/bin/env python3
"""Prueba del modelo de referencia con Monkey Island 1 EGA (SCUMM v4): vmmodel3.py con DIS.GAME == 'monkey'.

  1. el arranque (script 1, sin proteccion: Dial-A-Pirate se teclea solo) llega a la sala 33 (el mirador) en ~2.150 fotogramas
     sin errores y sigue 20.000 fotogramas mas con clics al azar;
  2. createBoxMatrix (port de boxes.cpp) da rutas validas: en las salas de Monkey coincide con la matriz de los datos en mas del 97 % de los pares
     (el original no calculaba siempre el camino mas corto);
  3. la escala por ranura (getScaleFromSlot) y el paso de la caminata con escala (actorWalkStep).

Uso: test_vmmodel4.py [DIR_MONKEY]      (por omision ../../V4/Monkey Island)
"""
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import vmmodel3 as M       # noqa: E402
import scumm3dis as DIS    # noqa: E402


def main():
    d = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', '..', 'V4', 'Monkey Island')
    t0 = time.time()
    world = M.World(d)
    assert DIS.GAME == 'monkey', DIS.GAME
    fails = 0
    # 1. arranque
    vm, first = M.run_boot(world, 22500, 1)
    ok = 33 in first and first[33] < 2500
    print('boot: sala final %d, primer fotograma de la 33: %s -> %s' % (vm.cur_room, first.get(33), 'OK' if ok else 'FALLA'))
    fails += not ok
    # 2. createBoxMatrix
    vm = M.VM(world, seed=1, protection=False, sound_mode='timed')
    tot = same = 0
    for rn in sorted(world.rooms):
        bx, mat = world.rooms[rn].boxes()
        if not bx or len(bx) > 64 or rn == 85:           # la 85 se rehace con flags de caja a mitad de juego
            continue
        vm.boxes = [list(b) + [0] for b in bx]
        vm.matrix = bytes(mat)
        n = len(bx)
        orig = {(f, t): vm.get_next_box(f, t) for f in range(n) for t in range(n)}
        vm.create_box_matrix()
        for f in range(n):
            for t in range(n):
                tot += 1
                same += orig[(f, t)] == vm.get_next_box(f, t)
    ok = same * 100 >= tot * 97
    print('createBoxMatrix: %d de %d pares como la matriz de los datos -> %s' % (same, tot, 'OK' if ok else 'FALLA'))
    fails += not ok
    # 3. escala
    vm.scale_slots[1] = (0, 50, 40, 0, 150, 200)           # x1, y1, scale1, x2, y2, scale2
    vals = [vm.get_scale_from_slot(1, 100, y) for y in (0, 50, 100, 150, 199)]
    ok = vals == [1, 40, 120, 200, 255]               # (s2 - s1) * (y - y1) / (y2 - y1) + s1, recortado a 1..255 (y < 0 se queda en 0)
    print('escala por ranura (y = 0, 50, 100, 150, 199): %s -> %s' % (vals, 'OK' if ok else 'FALLA'))
    fails += not ok
    a = vm.actors[1]
    a.x, a.y, a.scalex, a.scaley = 100, 100, 255, 255
    a.wd_cur, a.wd_next, a.wd_dxf, a.wd_dyf, a.wd_xfrac, a.wd_yfrac, a.moving = (100, 100), (200, 100), 8 << 16, 0, 0, 0, 0
    a.walkbox = a.wd_curbox = 255
    vm.actor_walk_step4(a)
    full = a.x
    a.x, a.y, a.scalex, a.scaley = 100, 100, 128, 128
    a.wd_xfrac = a.wd_yfrac = 0
    a.moving = 0
    vm.actor_walk_step4(a)
    ok = full - 100 == 7 and a.x - 100 == 4                # velocidad 8: (8 << 8) * 255 / 65536 = 7,97 px y con 128, 4,0 px (la escala 255 no es exactamente 1)
    print('paso de la caminata con escala 255 y 128: %d y %d pixeles -> %s' % (full - 100, a.x - 100, 'OK' if ok else 'FALLA'))
    fails += not ok
    print('TODO OK (%.1f s)' % (time.time() - t0) if not fails else '%d FALLOS' % fails)
    return 1 if fails else 0


if __name__ == '__main__':
    sys.exit(main())
