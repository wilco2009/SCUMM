#!/bin/sh
# Monta el programa completo de v3 (fase 5b): scumm.asm (con las tablas de tables3.inc) y los overlays B, C y D (que se ensamblan contra los simbolos del programa: los
# overlays hacen `include "vm.sym"`, asi que aqui vm.sym es el scumm.sym del programa).
# Uso: build_scumm.sh [indy3|loom|monkey]   (indy3 por omision)
#   indy3   salida en test/prog/         (como siempre: el programa sale igual byte a byte)
#   loom    salida en test/prog_loom/    con --equ LOOM=1: el codigo propio de Loom va en `IF DEFINED LOOM` (ver V3/LOOM.md)
#   monkey  salida en test/prog_monkey/  con --equ V4=1: Monkey Island 1 EGA, SCUMM v4 (`IF DEFINED V4`; ver V4/ESTUDIO_V4.md)
# Salida: scumm.bin, scumm.sym, ovlb.bin, ovlc.bin, ovld.bin.
cd "$(dirname "$0")" || exit 1
G="${1:-indy3}"
case "$G" in
  indy3) B=test/prog; EQ= ;;
  loom)  B=test/prog_loom; EQ="--equ LOOM=1" ;;
  monkey) B=test/prog_monkey; EQ="--equ V4=1 $XEQ" ;;
  *) echo "juego desconocido: $G (indy3, loom o monkey)"; exit 1 ;;
esac
mkdir -p $B
python -I ../TOOLS/gen_vmtables3.py > /dev/null || exit 1
python -I ../TOOLS/gen_font3.py > /dev/null || exit 1
if [ "$G" = monkey ]; then python -I ../../V4/TOOLS/gen_font4.py > /dev/null || exit 1; python -I ../../V4/TOOLS/gen_scaletab.py > /dev/null || exit 1; python -I ../../V4/TOOLS/gen_palk.py > /dev/null || exit 1; fi   # font4.bin: la fuente de la interfaz de Monkey (overlay E)
rm -f $B/scumm.bin $B/ovlb.bin $B/ovlc.bin $B/ovld.bin $B/ovle.bin
pasmo $EQ ${T10M:+--equ T10M=1} scumm.asm $B/scumm.bin $B/scumm.sym 2>&1 | grep -v WARNING
[ -s $B/scumm.bin ] || exit 1
cp $B/scumm.sym $B/vm.sym
OVS="b c d"
[ "$G" = monkey ] && OVS="b c d e f g"   # los overlays E, F y G solo existen en V4
for o in $OVS; do
  pasmo $EQ -I $B ovl$o.asm $B/ovl$o.bin $B/ovl$o.sym 2>&1 | grep -v WARNING
  [ -s $B/ovl$o.bin ] || exit 1
done
S=$B/scumm.sym
echo "$G: residente (codigo): \$4200 - $(grep -i '^code_end' $S | awk '{print $3}');  tablas: hasta $(grep -i '^tables_end' $S | awk '{print $3}');  overlay B: $(stat -c %s $B/ovlb.bin) B (codigo hasta $(grep -i '^ovb_code_end' $B/ovlb.sym | awk '{print $3}'));  overlay C: $(stat -c %s $B/ovlc.bin) B (codigo hasta $(grep -i '^ovc_code_end' $B/ovlc.sym | awk '{print $3}'));  overlay D: $(stat -c %s $B/ovld.bin) B"
[ "$G" = monkey ] && echo "overlay E: $(stat -c %s $B/ovle.bin) B (codigo hasta $(grep -i '^ove_code_end' $B/ovle.sym | awk '{print $3}'))"
[ "$G" = monkey ] && echo "overlay G: $(stat -c %s $B/ovlg.bin) B (codigo hasta $(grep -i '^ovg_code_end' $B/ovlg.sym | awk '{print $3}'))"
[ "$G" = monkey ] && echo "overlay F: $(stat -c %s $B/ovlf.bin) B (codigo hasta $(grep -i '^ovf_code_end' $B/ovlf.sym | awk '{print $3}'))"
