import os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
fr, sc = int(sys.argv[1]), int(sys.argv[2])
os.environ['TS_PROBESC'] = '%d,%d' % (sc, sc)
import test_scale as T
K = T.K
K.REST = False
ix = K.R.Index(K.GAME)
by = K.C.frames_by_costume(K.C.scan_frames(ix))
tdir = os.path.join(T.ENG, 'test')
lst = [(1, fr, a) for a in (0, 180)]
pf = os.path.join(tdir, 'build', 'probe_in2.txt')
open(pf, 'w').write(''.join('%d %d %d\n' % x for x in lst))
po = os.path.join(tdir, 'build', 'probe_out2.txt')
env = dict(os.environ, TS_ACTPROBE=pf, TS_PROBEOUT=po, TS_PROBEQUIT='1', TS_NOSTOP='1', TS_MODELDELTA='1', TS_POKE='20:87C4:21', TS_PROBEFRAME='90')
prog = os.path.join(T.ENG, 'test', 'prog_monkey'); sd = os.path.join(T.ENG, 'test', 'build', 'sdboot4f')
subprocess.run([os.path.join(tdir, 'build', 'test_scumm.exe'), os.path.join(prog, 'scumm.bin'), os.path.join(prog, 'scumm.sym'), sd, '200', os.path.join(tdir, 'build', 'probe_dump2.bin')], env=env, capture_output=True, text=True, cwd=tdir)
got, cur = {}, None
for line in open(po):
    w = line.split()
    if w[0] == 'P':
        cur = (int(w[1]), int(w[2]), int(w[3])); got[cur] = []; cam, ymax = int(w[4][4:]), int(w[5][5:])
    elif w[0] in 'SX':
        got[cur].append((int(w[1]), int(w[2]), int(w[4]), w[5], w[6]))
exp = T.expected(1, ix, by, cam, ymax)
z80 = [got[(1, fr, a)] for a in (0, 180)]
ref = [exp[4 * fr + {0: 3, 180: 2}[a]] or [] for a in (0, 180)]
print(repr((z80, ref)))
