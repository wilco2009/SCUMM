"""Auditoria de los textos de Monkey Island contra los buffers del motor Z80.
Recorre todos los scripts (scumm3dis) y los nombres de objeto de las salas y mide cada cadena. Uso: python -I auditoria_textos.py ["Monkey Island"]"""
import os
import sys
from collections import defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, '..', '..', 'V3', 'TOOLS'))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'V2', 'TOOLS'))
import gfx_patch as G   # noqa: E402  (carga los modulos y fija el juego)
import scumm3dis as D   # noqa: E402
R = G.R

FOUND = []      # (etiqueta, pos, tipo, actor, bytes)


class Aud(D.Decoder):
    cur = ('', 0, '', None)

    def string(self):
        start = self.p
        D.Decoder.string(self)
        FOUND.append((self.cur[0], self.cur[1], self.cur[2], self.cur[3], bytes(self.c[start:self.p - 1])))

    def o_print(self, op, s):
        a = self.vb(op, D.P1)
        self.cur = self.cur[:3] + (('v' if op & D.P1 else '') + str(a),)
        self.parse_string(s)

    def o_printEgo(self, op, s):
        self.cur = self.cur[:3] + ('ego',)
        self.parse_string(s)


def pages(b):
    """Trozos separados por FF 03 (espera): cada uno es una pagina de mensaje. Devuelve [(caracteres, lineas, codigos)]."""
    out = []
    ch = 0
    lines = [0]
    codes = 0
    i = 0
    while i < len(b):
        c = b[i]
        if c == 0xFF:
            k = b[i + 1]
            if k == 3:
                out.append((ch, lines, codes)); ch = 0; lines = [0]; codes = 0
                i += 2
            elif k in (1, 8):
                lines.append(0); ch += 1
                i += 2
            elif k == 2:
                i += 2
            else:
                codes += 1; ch += 1; lines[-1] += 1
                i += 4
        else:
            ch += 1; lines[-1] += 1
            i += 1
    out.append((ch, lines, codes))
    return out


def run(gamedir):
    ix = R.Index(gamedir)
    for label, code, starts in D.all_scripts(ix):
        d = Aud(code, min(starts))
        try:
            while d.p < len(code):
                pos = d.p
                d.cur = (label, pos, '', None)
                op = code[d.p]
                name = D.NAMES[op]
                d.cur = (label, pos, name, None)
                d.insn()
        except Exception:
            pass
    # nombres de objeto de las salas
    names = []
    for rn in ix.rooms():
        room = R.Room(ix, rn)
        for o in room.objects:
            nm = getattr(o, 'name', None)
            if nm:
                names.append((rn, o.id, nm if isinstance(nm, bytes) else nm.encode('latin-1')))
    return FOUND, names


def main():
    gd = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', 'Monkey Island')
    found, names = run(gd)
    cat = defaultdict(list)
    for lab, pos, tipo, actor, b in found:
        if tipo in ('print', 'printEgo'):
            k = 'print-actor-%s' % ('254' if actor == '254' else ('ego' if actor == 'ego' else 'otro'))
        else:
            k = tipo
        cat[k].append((lab, pos, actor, b))
    print('categoria                 n   maxbytes  maxpag  >48 pag  >96 pag  >96 bytes')
    for k in sorted(cat):
        L = cat[k]
        mb = max(len(x[3]) for x in L)
        mp = max(max(p[0] for p in pages(x[3])) for x in L)
        n48 = sum(1 for x in L if max(p[0] for p in pages(x[3])) > 48)
        n96 = sum(1 for x in L if max(p[0] for p in pages(x[3])) > 96)
        b96 = sum(1 for x in L if len(x[3]) > 96)
        print('%-24s %5d %8d %7d %8d %8d %9d' % (k, len(L), mb, mp, n48, n96, b96))
    print('nombres de objeto: %d, max %d bytes' % (len(names), max((len(x[2]) for x in names), default=0)))
    print()
    for k in sorted(cat):
        for lab, pos, actor, b in cat[k]:
            mp = max(p[0] for p in pages(b))
            lim = 48 if k == 'print-actor-254' else 96
            if mp > lim or (k in ('verbOps', 'setObjectName', 'actorOps') and len(b) > 40):
                print('%-18s %-22s +%-5d pag=%-3d bytes=%-3d %r' % (k, lab, pos, mp, len(b), b[:150]))


if __name__ == '__main__':
    main()
