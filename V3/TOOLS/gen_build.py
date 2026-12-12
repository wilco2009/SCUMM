#!/usr/bin/env python3
"""gen_build.py carpeta: escribe carpeta/buildinfo.inc con la marca de compilacion (fecha, hora y commit; "+" si hay cambios sin commitear) que el menu de
Monkey muestra en su pagina principal (ovlg.asm, t_build). Sirve para saber si un emulador o una tarjeta SD llevan la version vieja."""
import datetime
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def git(*a):
    return subprocess.run(['git', '-C', HERE] + list(a), capture_output=True, text=True).stdout.strip()


rev = git('rev-parse', '--short', 'HEAD') or '?'
if git('status', '--porcelain', '--untracked-files=no'):
    rev += '+'
stamp = '%s %s' % (datetime.datetime.now().strftime('%Y-%m-%d %H:%M'), rev)
open(os.path.join(sys.argv[1], 'buildinfo.inc'), 'w', newline='\r\n').write('t_build:        defb "%s",0\n' % stamp)
print(stamp)
