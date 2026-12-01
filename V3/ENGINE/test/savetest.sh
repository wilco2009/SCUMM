#!/bin/sh
# Fase 9: guardar y cargar en el programa completo (scumm.asm) contra el modelo (vmmodel3.py boot-core con "OPT guardar 1"). Cada prueba es un build_boot.sh con su fichero de sucesos:
#   ev_save.txt   guardar en el 300 y cargar en el 500 (DBG_SAVE: entre fotogramas)                         build_boot.sh 700
#   ev_save2.txt  guardar en el 400 y cargar en el 700 (cruza salas; check_hr.py despues)                   build_boot.sh 900
#   ev_save3.txt  el script sintetico 199 (synth_save.hex: guardar, cambiar una variable, cargar) con el opcode saveLoadGame dentro de un script (SCUMM_SYNTH)   build_boot.sh 400
#   ev_f5.txt     guardar en el 1100 y abrir el dialogo de Indy3 con la tecla 319 (F5): la sala 14, los nombres de las partidas (saveLoadVars 2)   build_boot.sh 1500
#   ev_f5hw.txt   la tecla F5 con SHIFT + S por la matriz del teclado (ZX81_MATRIX, EVF_NOPOKE=1)           build_boot.sh 1350
#   10m (a)       la partida del 300 de ev_save.txt (montaje normal) se carga en el 500 con DATA.BIN montado de nuevo con los scripts movidos
#                 (SCUMM_PACK_PAD=3000: todo cambia de pagina y direccion). El Z80 solo carga (TS_POKE a mano); el modelo guarda en el 300 y carga en el 500
#   10m (b)       la misma partida con el programa ensamblado con T10M=1 (ROOMPAL en otro sitio y 16 bytes mas en el residente: MSGBUF y el codigo se mueven)
cd "$(dirname "$0")" || exit 1
G="../../Indy Last Crusade"
F="grep -v ^residente"
echo "== guardar 300 / cargar 500";  rm -f build/sdboot/SAVE*.SAV; sh build_boot.sh 700 "$G" ev_save.txt | $F | tail -3
echo "== cruzando salas (400 / 700)"; sh build_boot.sh 900 "$G" ev_save2.txt | $F | tail -3; python -I check_hr.py build/boot_dump.bin prog/scumm.sym ../../preview_hr/gfx | tail -1
echo "== opcode en un script (sintetico 199)"; SCUMM_SYNTH="$(pwd)/synth_save.hex" sh build_boot.sh 400 "$G" ev_save3.txt | $F | tail -3
echo "== dialogo F5 con una partida guardada"; rm -f build/sdboot/SAVE*.SAV; sh build_boot.sh 1500 "$G" ev_f5.txt | $F | tail -3; python -I check_hr.py build/boot_dump.bin prog/scumm.sym ../../preview_hr/gfx | tail -1
echo "== SHIFT + S por la matriz"; EVF_NOPOKE=1 ZX81_MATRIX="1300:SHIFT+S,1310:" sh build_boot.sh 1350 "$G" ev_f5hw.txt | $F | tail -3
echo "== cargar con el OK del dialogo (10a: SAVE, nombre, OK; LOAD, fila, OK)"; rm -f build/sdboot/SAVE*.SAV; sh build_boot.sh 2600 "$G" ev_f5j.txt | $F | tail -3
echo "== 10m (a): la partida del 300 cargada en el 500 con DATA.BIN montado de nuevo (scripts movidos)"
rm -f build/sdboot/SAVE*.SAV; sh build_boot.sh 700 "$G" ev_save.txt > /dev/null; ls -l build/sdboot/SAVE01.SAV | awk '{print "SAVE01.SAV: " $5 " B"}'
echo "500 load 1" > build/ev_load500.txt
SCUMM_PACK_PAD=3000 EVF_NOPOKE=1 TS_POKE="$(python -I mk_events.py build/ev_load500.txt prog/scumm.sym)" sh build_boot.sh 700 "$G" ev_save.txt | $F | tail -3
echo "== 10m (b): la misma partida con otro mapa de RAM (T10M=1)"
T10M=1 sh ../build_scumm.sh > /dev/null
T10M=1 EVF_NOPOKE=1 TS_POKE="$(python -I mk_events.py build/ev_load500.txt prog/scumm.sym)" sh build_boot.sh 700 "$G" ev_save.txt | $F | tail -3
sh ../build_scumm.sh > /dev/null
