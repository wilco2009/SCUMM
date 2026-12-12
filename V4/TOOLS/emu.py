#!/usr/bin/env python3
"""emu.py: maneja EightyOne en modo guion interactivo para probar Monkey (lo usan estado.py y regresion.py; tambien desde la consola).

    python -I emu.py arrancar                 arranca un EightyOne propio que entra en el juego; escribe su PID
    python -I emu.py orden "WAIT 60" "SHOT a.bmp" ...    lote de ordenes (macros GCLICK x y / GRCLICK x y / GMOVE x y, en coordenadas del juego)
    python -I emu.py salir                    cierra ESE emulador (nunca otro)

Los ficheros de la sesion van en V4/emutest/sesion (o --dir). EIGHTYONE_DIR cambia la carpeta del emulador."""
import os
import struct
import subprocess
import sys
import time
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
V4 = os.path.dirname(HERE)
SYMDIR = os.path.join(V4, '..', 'V3', 'ENGINE', 'test', 'prog_monkey')
EODIR = os.environ.get('EIGHTYONE_DIR', r'C:\ClaudeCode\Eightyone2\EightyOne')
GAMEDIR = os.path.join(EODIR, 'SD81', 'SD81', 'SCUMM', 'V4', 'MONKEY')
IT_KIND, IT_X, IT_Y, IT_KEY = 0x9A8D, 0x9A8E, 0x9A90, 0x9A92       # ui3.asm: el suceso de prueba


def symbols():
    """{nombre: valor} de los .sym de la compilacion de produccion (V3/ENGINE/test/prog_monkey; el del programa manda)."""
    out = {}
    for name in ('ovlg', 'ovlf', 'ovle', 'scumm'):
        path = os.path.join(SYMDIR, name + '.sym')
        if os.path.exists(path):
            for line in open(path):
                p = line.split()
                if len(p) == 3 and p[1] == 'EQU':
                    out[p[0]] = int(p[2].rstrip('H'), 16)
    if not out:
        raise SystemExit('no hay simbolos en %s: compila antes (compila_scumm.bat monkey)' % SYMDIR)
    return out


def _event(kind, x, y, key=0):
    return ['POKE $%X $%X $%X $%X $%X $%X $%X' % (IT_X, x & 255, x >> 8, y & 255, y >> 8, key & 255, key >> 8),
            'POKE $%X $%X' % (IT_KIND, kind), 'WAIT 6']


class Emu:
    def __init__(self, folder=None):
        self.dir = os.path.abspath(folder or os.path.join(V4, 'emutest', 'sesion'))
        self.proc = None
        self.seq = 0

    def start(self, timeout=240):
        os.makedirs(self.dir, exist_ok=True)
        for f in os.listdir(self.dir):
            if f.startswith(('cmd.', 'resp.', 'ready')):
                os.remove(os.path.join(self.dir, f))
        env = dict(os.environ, EIGHTYONE_TEST_DIR=self.dir, EIGHTYONE_TEST=os.path.join(HERE, 'emu_init.txt'), EIGHTYONE_TEST_TIMEOUT='3000')
        self.proc = subprocess.Popen([os.path.join(EODIR, 'EightyOne.exe')], cwd=EODIR, env=env)
        open(os.path.join(self.dir, 'pid.txt'), 'w').write(str(self.proc.pid))
        t = time.time()
        while not os.path.exists(os.path.join(self.dir, 'ready.txt')):
            if self.proc.poll() is not None or time.time() - t > timeout:
                self.stop()
                raise SystemExit('el emulador no arranca')
            time.sleep(0.5)

    def run(self, lines, timeout=280):
        """Un lote de ordenes; devuelve la respuesta del emulador. SHOT con nombre relativo va a la carpeta de la sesion."""
        out = []
        for ln in lines:
            p = ln.split()
            if p and p[0] in ('GCLICK', 'GRCLICK', 'GMOVE'):
                out += _event({'GCLICK': 1, 'GRCLICK': 2, 'GMOVE': 5}[p[0]], int(p[1]), int(p[2]))
            else:
                out.append(ln)
        self.seq += 1
        n = '%d%03d' % (int(time.time() * 10), self.seq % 1000)
        tmp = os.path.join(self.dir, 'cmd.%s.tmp' % n)
        open(tmp, 'w').write('\n'.join(out) + '\n')
        os.rename(tmp, tmp[:-3] + 'txt')
        resp = os.path.join(self.dir, 'resp.%s.txt' % n)
        t = time.time()
        while not os.path.exists(resp):
            if time.time() - t > timeout or (self.proc and self.proc.poll() is not None):
                raise SystemExit('el emulador no responde (cerrado?)')
            time.sleep(0.2)
        time.sleep(0.05)
        text = open(resp).read()
        if 'ERROR' in text:
            raise SystemExit('orden rechazada:\n' + text)
        return text

    def mem(self, addr, n):
        """n bytes desde addr."""
        out = []
        for line in self.run(['PEEK $%X %d' % (addr, n)]).splitlines():
            s = line.strip()
            if s.startswith('$') and ':' in s:
                out += [int(x, 16) for x in s.split(':', 1)[1].split()]
        return out[:n]

    def shot(self, name):
        path = os.path.join(self.dir, name)
        if os.path.exists(path):
            os.remove(path)
        self.run(['SHOT %s' % path])
        return path

    def stop(self):
        if self.proc and self.proc.poll() is None:
            try:
                self.run(['EXIT'], timeout=20)
                self.proc.wait(20)
            except (SystemExit, subprocess.TimeoutExpired):
                self.proc.kill()           # solo el proceso que arranco esta clase


def read_bmp(path):
    """Filas de bytes RGB de un BMP de 24 o 32 bits."""
    d = open(path, 'rb').read()
    off = struct.unpack_from('<I', d, 10)[0]
    w, h = struct.unpack_from('<ii', d, 18)
    bt = struct.unpack_from('<H', d, 28)[0] // 8
    step = (w * bt + 3) & ~3
    rows = []
    for y in range(abs(h)):
        r = d[off + (y if h < 0 else abs(h) - 1 - y) * step:][:w * bt]
        o = bytearray(w * 3)
        o[0::3], o[1::3], o[2::3] = r[2::bt], r[1::bt], r[0::bt]
        rows.append(bytes(o))
    return rows


def write_png(path, rows):
    def chunk(t, d):
        return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xFFFFFFFF)
    w = len(rows[0]) // 3
    raw = b''.join(b'\0' + r for r in rows)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, len(rows), 8, 2, 0, 0, 0)) +
                           chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))


class Attached(Emu):
    """El emulador que ya arranco `emu.py arrancar` en la carpeta de la sesion."""
    def stop(self):
        self.run(['EXIT'], timeout=20)


def main():
    args = sys.argv[1:]
    folder = None
    if args[:1] == ['--dir']:
        folder, args = args[1], args[2:]
    if args[:1] == ['arrancar']:
        e = Emu(folder)
        e.start()
        print('PID', e.proc.pid)
    elif args[:1] == ['orden']:
        print(Attached(folder).run(args[1:]))
    elif args[:1] == ['salir']:
        Attached(folder).stop()
    else:
        print(__doc__)


if __name__ == '__main__':
    main()
