#!/usr/bin/env python3
"""regresion.py: prueba de regresion de Monkey en EightyOne con partidas guardadas fijas.

    python -I regresion.py --partidas           copia las partidas 1-8 del emulador a la carpeta de pruebas (solo la primera vez o para renovarlas)
    python -I regresion.py [caso ...]           pasa los casos y compara con la referencia (sin referencia, la crea)
    python -I regresion.py --aceptar [caso ...] pasa los casos y los deja como la nueva referencia

Cada caso arranca un emulador propio, carga su partida (copiada en una ranura alta que se borra al acabar: las del usuario no se tocan), hace sus gestos y en cada punto
guarda una captura y el estado (estado.py). Fallos: "TEXTO" = un verbo sin nombre o una respuesta de dialogo de menos de 4 letras; "ESTADO" = cambia la sala, los actores,
sus trajes, los verbos o hay un actor que no cabe en los sprites; "IMAGEN" = cambian mas del 3 % de los pixeles (mirar V4/emutest/regresion/informe.png: referencia,
ahora, diferencias). Las animaciones pueden dar alguna diferencia de imagen sin que sea un fallo: se mira el informe.
Todo lo que sale del juego (partidas, capturas) esta en V4/emutest, fuera de git."""
import json
import os
import shutil
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import emu          # noqa: E402
import estado       # noqa: E402

ROOT = os.path.join(emu.V4, 'emutest', 'regresion')
SAVES, REF, OUT = (os.path.join(ROOT, n) for n in ('partidas', 'referencia', 'salida'))
SLOT = 30                  # ranura de trabajo en la carpeta del juego (el motor las recorta a 5 bits: 1-31)
THRESHOLD = 0.03
STAMP_Y = range(154, 172)  # lineas de la captura con la marca de compilacion del menu (cambia en cada montaje)

# los gestos de todas las partidas: (nombre del punto o None, ordenes antes)
COMMON = [('cargada', []),
          ('raton_abajo', ['GMOVE 40 188', 'WAIT 120']),     # en las salas de 200 lineas la ventana vertical baja y la sala se dibuja entera
          ('raton_arriba', ['GMOVE 150 4', 'WAIT 120']),
          ('menu', ['KEY SHIFT+S 10', 'WAIT 250'])]
CASES = {'p%d' % n: (n, COMMON) for n in range(1, 9)}
# escenas concretas (fallos ya corregidos)
CASES['boda'] = (5, [(None, ['GCLICK 60 146', 'WAIT 4000', 'GCLICK 60 164', 'UNTIL $8B8B 9 6000', 'WAIT 120']), ('monos', [])])
CASES['vuelo'] = (6, [(None, ['GCLICK 60 172', 'UNTIL $8B40 85 9000', 'WAIT 300']), ('isla', [])])


def run_case(name, sym):
    slot, steps = CASES[name]
    src = os.path.join(SAVES, 'SAVE%02d.SAV' % slot)
    if not os.path.exists(src):
        raise SystemExit('falta %s: ejecuta regresion.py --partidas' % src)
    work = os.path.join(emu.GAMEDIR, 'SAVE%02d.SAV' % SLOT)
    if os.path.exists(work):
        raise SystemExit('%s ya existe (otra prueba en marcha?): borralo' % work)
    out = os.path.join(OUT, name)
    shutil.rmtree(out, ignore_errors=True)
    os.makedirs(out)
    e = emu.Emu(os.path.join(ROOT, 'sesion'))
    points = {}
    try:
        shutil.copy(src, work)
        e.start()
        estado.load_slot(e, sym, SLOT)
        name_saved = open(src, 'rb').read()[18:50].split(b'\0')[0]
        if bytes(e.mem(0x9774, len(name_saved))) != name_saved:        # SL_NM (ovc9.asm): el nombre de la cabecera leida
            raise SystemExit('la partida %s no se ha cargado' % os.path.basename(src))
        for point, orders in steps:
            if orders:
                e.run(orders)
            if point is None:
                continue
            shot = e.shot('p.bmp')
            shutil.copy(shot, os.path.join(out, point + '.bmp'))
            s = estado.state(e, sym, names=point != 'menu')
            points[point] = s
            json.dump(s, open(os.path.join(out, point + '.json'), 'w'), indent=1)
    finally:
        e.stop()
        if os.path.exists(work):
            os.remove(work)
    return points


def summary(s):
    """Lo del estado que no depende del momento exacto de la captura."""
    return {'sala': s['sala'],
            'actores': sorted((a['actor'], a['traje']) for a in s['actores']),
            'verbos': sorted((v['id'], v.get('nombre', '')) for v in s['verbos']),
            'no_caben': sorted(p['actor'] for p in s['sprites'] if p['modo'] == 'NO CABE')}


def compare(name, points):
    """Lista de (punto, fallo, filas PNG para el informe o None)."""
    bad = []
    ref = os.path.join(REF, name)
    for point, s in points.items():
        if point != 'menu':
            for v in s['verbos']:
                if 'nombre' in v and (not v['nombre'] or (120 <= v['id'] <= 127 and len(v['nombre']) < 4)):
                    bad.append((point, 'TEXTO verbo %d = %r' % (v['id'], v['nombre']), None))
        old = json.load(open(os.path.join(ref, point + '.json')))
        a, b = json.loads(json.dumps(summary(old))), json.loads(json.dumps(summary(s)))
        for k in a:
            if a[k] != b[k] and not (point == 'menu' and k == 'verbos'):
                bad.append((point, 'ESTADO %s: antes %s, ahora %s' % (k, a[k], b[k]), None))
        x = emu.read_bmp(os.path.join(ref, point + '.bmp'))
        y = emu.read_bmp(os.path.join(OUT, name, point + '.bmp'))
        diff, n = [], 0
        for j, (r, q) in enumerate(zip(x, y)):
            row = bytearray(len(q))
            if not (point == 'menu' and j in STAMP_Y):
                for i in range(0, len(q), 3):
                    if r[i:i + 3] != q[i:i + 3]:
                        row[i:i + 3] = b'\xff\x00\xff'
                        n += 1
            diff.append(bytes(row))
        frac = n / (len(x) * len(x[0]) / 3)
        if frac > THRESHOLD:
            sep = b'\xff\xff\xff' * 4
            bad.append((point, 'IMAGEN %.1f %%' % (100 * frac), [r + sep + q + sep + d for r, q, d in zip(x, y, diff)]))
    return bad


def main():
    args = sys.argv[1:]
    if args[:1] == ['--partidas']:
        os.makedirs(SAVES, exist_ok=True)
        for n in range(1, 9):
            shutil.copy(os.path.join(emu.GAMEDIR, 'SAVE%02d.SAV' % n), SAVES)
        print('partidas 1-8 copiadas a', SAVES)
        return 0
    accept = args[:1] == ['--aceptar']
    names = args[1:] if accept else args
    names = names or list(CASES)
    sym = emu.symbols()
    report, fails = [], 0
    for name in names:
        t = time.time()
        try:
            points = run_case(name, sym)
        except SystemExit as why:                   # un caso que no llega a su punto no para los demas
            fails += 1
            print('%-6s FALLA (%d s)\n       %s' % (name, time.time() - t, str(why).strip().replace('\n', '\n       ')))
            sys.stdout.flush()
            continue
        new = accept or not os.path.isdir(os.path.join(REF, name))
        if new:
            shutil.rmtree(os.path.join(REF, name), ignore_errors=True)
            shutil.copytree(os.path.join(OUT, name), os.path.join(REF, name))
        bad = compare(name, points)
        fails += bool(bad)
        print('%-6s %s (%d s)' % (name, 'FALLA' if bad else 'referencia nueva' if new else 'bien', time.time() - t))
        for point, why, rows in bad:
            print('       %s: %s' % (point, why))
            if rows:
                report += rows + [b'\xff\xff\xff' * (len(rows[0]) // 3)] * 4
        sys.stdout.flush()
    path = os.path.join(ROOT, 'informe.png')
    if os.path.exists(path):
        os.remove(path)
    if report:
        emu.write_png(path, report)
        print('imagenes distintas en', path)
    print('%d de %d casos con fallos' % (fails, len(names)))
    return 1 if fails else 0


if __name__ == '__main__':
    sys.exit(main())
