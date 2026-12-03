#!/usr/bin/env python3
"""test_f.py: M3-6, etapa 2 (V4/PLAN_M3.md). Comprueba el overlay F (formato B) del Z80 contra costume4b.py para todos los trajes de Monkey: por cada animacion
(4 * fotograma + direccion) de cada traje, test_scumm (TS_ACTPROBE) pone al actor 2 en (160, 100) con ese fotograma y direccion, llama a OVF_RUN y deja los sprites
(x, y, pagina, transparente, mascara y la celda de 32 B de la hoja del bloque 0); aqui se calculan los mismos de costume4b (paso 0 de la animacion, paleta del actor
identidad, sin mascara de la sala) y se comparan.
Uso: test_f.py [--sd carpeta_SD] [--prog test/prog_monkey] [traje ...]   (DATA.BIN de la SD hecho con pack_data3 --costumes4 de la misma carpeta de trajes)"""
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ENG = os.path.join(HERE, '..', '..', 'V3', 'ENGINE')
sys.path.insert(0, HERE)
import costume4b as K   # noqa: E402

ANG = {0: 270, 1: 90, 2: 180, 3: 0}     # direccion antigua -> angulo
AX, AY = 160, 100


E2C = [0, 1, 4, 5, 2, 3, 6, 7, 8, 9, 12, 13, 10, 11, 14, 15]
PAL = os.environ.get('TS_PROBEPAL')          # paleta del actor (8 bytes en hex: nibble i = i XOR _palette[i]); None = identidad


def pal_map():
    """AQ_PT: codigo de Chroma del blob -> codigo de Chroma con la paleta del actor (ovd_pal.asm), y el color transparente (el primero que la paleta no da)."""
    if not PAL or not int(PAL, 16):
        return None, None
    b = bytes.fromhex(PAL)
    p = [((b[i // 2] >> (4 * (i & 1))) & 15) ^ i for i in range(16)]
    m = [E2C[p[E2C[k]]] for k in range(16)]
    tr = next((c for c in range(16) if c not in m), 0)
    return m, tr


def expected(cid, ix, by, cam, ymax):
    pm, ptr = pal_map()
    cost = K.C.load_costume(ix.resource('costume', cid))
    cost.cid = cid
    groups, pools, dirb, poses, frames, cell_at, plist = K.pack(cost, by.get(cid, {}), 2)
    recs = {}
    for gid, (pi, idx) in cell_at.items():
        recs[gid] = plist[pi][idx]
    out = {}
    for key in poses:
        once, frs = frames[key]
        fr = frs[0]
        if fr is None:
            out[key] = None
            continue
        gx, gy, cw, ch, refs = fr
        if len(refs) > 63:
            out[key] = []
            continue
        sp = []
        for p, gid in refs:
            x = AX - cam + gx + 32 + 8 * (p & 15)
            if x < 0 or x >= 319:
                continue
            y = AY + gy + 32 + 8 * (p >> 4)
            if y < 0 or y > 255:
                continue
            rec = recs[gid]
            mask = bytes(rec[33 + r] if 0 <= y - 32 + r < ymax else 0 for r in range(8))
            if pm:
                cell = bytes((pm[b >> 4] << 4) | pm[b & 15] for b in rec[1:33])
                sp.append((x, y, ptr, mask.hex(), cell.hex()))
            else:
                sp.append((x, y, rec[0] >> 4, mask.hex(), rec[1:33].hex()))
        out[key] = sp
    return out


def main():
    args = sys.argv[1:]
    sd = os.path.join(ENG, 'test', 'build', 'sdboot4f')
    prog = os.path.join(ENG, 'test', 'prog_monkey')
    only = set()
    i = 0
    while i < len(args):
        if args[i] == '--sd':
            sd = args[i + 1]
            i += 2
        elif args[i] == '--prog':
            prog = args[i + 1]
            i += 2
        else:
            only.add(int(args[i]))
            i += 1
    K.REST = False                  # como `--sin-resto` con el que se empaqueta DATA.BIN (solo los fotogramas que piden los scripts)
    ix = K.R.Index(K.GAME)
    by = K.C.frames_by_costume(K.C.scan_frames(ix))
    tdir = os.path.join(ENG, 'test')
    # 1. las animaciones de cada traje
    lst = []
    costs = []
    for cid in range(len(ix.res['costume'])):
        data = ix.resource('costume', cid)
        if not data or (only and cid not in only):
            continue
        cost = K.C.load_costume(data)
        cost.cid = cid
        poses, _ = K.poses_of(cost, by.get(cid, {}), 2)
        for key in sorted(poses):
            lst.append((cid, key // 4, ANG[key % 4], key))
        costs.append(cid)
    pf = os.path.join(tdir, 'build', 'probe_in.txt')
    with open(pf, 'w') as f:
        f.write(''.join('%d %d %d\n' % (c, fr, a) for c, fr, a, _ in lst))
    # 2. el Z80
    env = dict(os.environ, TS_ACTPROBE=pf, TS_PROBEOUT=os.path.join(tdir, 'build', 'probe_out.txt'), TS_PROBEQUIT='1', TS_NOSTOP='1', TS_MODELDELTA='1',
               TS_POKE='20:87C4:21', TS_PROBEFRAME='90')
    r = subprocess.run([os.path.join(tdir, 'build', 'test_scumm.exe'), os.path.join(prog, 'scumm.bin'), os.path.join(prog, 'scumm.sym'), sd, '200',
                        os.path.join(tdir, 'build', 'probe_dump.bin')], env=env, capture_output=True, text=True, cwd=tdir)
    print(r.stdout.strip().splitlines()[-1] if r.stdout.strip() else r.stderr[-500:])
    # 3. lo que dejo
    got, cur = {}, None
    cam = ymax = None
    for line in open(env['TS_PROBEOUT']):
        w = line.split()
        if w[0] == 'P':
            cur = (int(w[1]), int(w[2]), int(w[3]))
            got[cur] = {'n': int(w[6][2:]), 'nx': int(w[7][3:]), 's': [], 'x': []}
            cam, ymax = int(w[4][4:]), int(w[5][5:])
        elif w[0] == 'S':
            got[cur]['s'].append((int(w[1]) , int(w[2]), int(w[4]), w[5], w[6]))
        elif w[0] == 'X':
            got[cur]['x'].append((int(w[1]), int(w[2]), int(w[4]), w[5], w[6]))
    print('probadas %d animaciones de %d trajes; camara %s, ymax %s' % (len(got), len(costs), cam, ymax))
    # 4. comparar
    bad = ok = 0
    for cid in costs:
        exp = expected(cid, ix, by, cam, ymax)
        for c, fr, a, key in lst:
            if c != cid:
                continue
            g = got.get((c, fr, a))
            e = exp[key]
            if g is None:
                bad += 1
                print('traje %d anim %d: sin resultado' % (cid, key))
                continue
            gs = g['s'] if g['s'] else g['x']
            if e is None:
                good = not gs
            else:
                good = gs == e
            if good:
                ok += 1
            else:
                bad += 1
                if bad <= 15:
                    print('traje %d anim %d (fotograma %d dir %d): esperados %s, Z80 %d (n=%d nx=%d)' % (cid, key, fr, key % 4, 'ninguno' if e is None else len(e), len(gs), g['n'], g['nx']))
                    for k, (x, y) in enumerate(zip(e or [], gs)):
                        if x != y:
                            print('   primera diferencia en el sprite %d:\n     py %s\n     z80 %s' % (k, x, y))
                            break
    print('iguales %d, distintas %d' % (ok, bad))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
