#!/usr/bin/env python3
"""Tabla de opcodes de ScummEngine_v3old (Indy3 EGA) leida del codigo de ScummVM: v5::setupOpcodes, luego los cambios de
v4::setupOpcodes y v3::setupOpcodes (script_v5.cpp, script_v4.cpp, script_v3.cpp). Devuelve {opcode: nombre del manejador sin prefijo}.
Fase 11a: test_vmmodel3.py compara scumm3dis.NAMES con esto, opcode a opcode, para que un fallo de decodificacion como D1
(0x25/65/A5/E5 = drawObject, no pickupObject) no pueda volver a pasar.

  scummvm_opcodes3.py [carpeta engines/scumm]        escribe scummvm_opcodes3.json (copia congelada; la usa el test si no hay fuentes)
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = r'C:\ClaudeCode\scummvm_src\engines\scumm'
JSON = os.path.join(HERE, 'scummvm_opcodes3.json')
RE = re.compile(r'^\s*OPCODE\((0x[0-9a-fA-F]{2}),\s*o[345]_(\w+)\);')


def parse(src=SRC):
    tab = {}
    for fn in ('script_v5.cpp', 'script_v4.cpp', 'script_v3.cpp'):      # v5 -> v4 -> v3: cada uno cambia lo del anterior
        with open(os.path.join(src, fn), encoding='utf-8', errors='replace') as f:
            for line in f:
                m = RE.match(line)         # las lineas comentadas (//) no casan
                if m and not m.group(2).endswith('_segafix'):      # variante de Sega CD, no de PC
                    tab[int(m.group(1), 16)] = m.group(2)
    return tab


def load():
    """(tabla, origen): de las fuentes de ScummVM si estan; si no, de la copia congelada."""
    if os.path.isdir(SRC):
        return parse(), 'fuentes de ScummVM'
    with open(JSON) as f:
        return {int(k): v for k, v in json.load(f).items()}, 'copia congelada'


if __name__ == '__main__':
    t = parse(sys.argv[1] if len(sys.argv) > 1 else SRC)
    with open(JSON, 'w') as f:
        json.dump({str(k): v for k, v in sorted(t.items())}, f, indent=0)
    print(len(t), 'opcodes')
