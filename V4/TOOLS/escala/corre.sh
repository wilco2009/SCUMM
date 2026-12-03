#!/bin/sh
# Prueba de coste del escalado en el Z80 (ESTUDIO_ESCALA.md): ensambla las dos versiones, genera los casos con la referencia en Python y
# los ejecuta en el Z80 de EightyOne comparando el resultado y contando T-estados.
# Uso: sh corre.sh [BLOB.bin]     (por omision el traje 1 de Monkey: ../../preview_hr/cost/COST001.bin)
cd "$(dirname "$0")" || exit 1
export PATH="/c/msys64/ucrt64/bin:/c/Mingw64/bin:/c/Users/aleja/Nextcloud/retro/Tools/pasmo-0.5.4:$PATH"
Z80SRC="${Z80SRC:-/c/ClaudeCode/Eightyone2/src}"
B=../../../V3/ENGINE/test/build        # z80.o y z80_ops.o ya compilados por V3/ENGINE/test/build_test.sh
BLOB="${1:-../../preview_hr/cost/COST001.bin}"
[ -f escala_test.exe ] || g++ -std=gnu++17 -O2 -w -I"$Z80SRC/z80" -I"$Z80SRC" escala_test.cpp $B/z80.o $B/z80_ops.o -o escala_test.exe || exit 1
pasmo escala.asm v1.bin v1.sym || exit 1
pasmo escala2.asm v2.bin v2.sym || exit 1
python -I escala_ref.py "$BLOB" --export casos || exit 1
echo "== V1: bucles de bits (sin optimizar)"; ./escala_test.exe v1.bin v1.sym casos
echo "== V2: tablas de nibbles y de desplazamiento, listas de filas (formato A)"; ./escala_test.exe v2.bin v2.sym casos
pasmo escala3.asm v3b.bin v3b.sym || exit 1
python -I escala_ref_b.py 1 --export casos_b || exit 1
echo "== V3b: formato B (4 bpp)"; ./escala_test.exe v3b.bin v3b.sym casos_b
pasmo escala4.asm v4b.bin v4b.sym || exit 1
echo "== V4b: formato B ajustado (SETUP con tablas fijas y recetas por byte de salida)"; ./escala_test.exe v4b.bin v4b.sym casos_b
pasmo escala5.asm v5b.bin v5b.sym || exit 1
echo "== V5b: formato B con las mejoras de coste bajo y medio (casos agrupados por escala: SORT=1)"; SORT=1 ./escala_test.exe v5b.bin v5b.sym casos_b

