; vm.asm: el nucleo de la VM v3 con sus tablas, para el arnes del PC (test/test_vm.cpp, test/build_test.sh).
; Mismo mapa que el programa de la placa: codigo desde $4200 (tiene que acabar antes de $8000), tablas desde $8000 (son datos;
; por encima de $8000 la ULA del ZX81 mete NOPs en la captura de instrucciones) y el estado de la VM en el bloque 7.
; El overlay B (ovlb.asm) se monta despues con vm.sym y el arnes lo pone en la pagina fisica 49.
; Ensamblar: pasmo vm.asm vm.bin vm.sym   (antes: python ../TOOLS/gen_vmtables3.py, que escribe tables3.inc y vars_v3.inc)

ENTRY_POINT     equ vm_init             ; (en la placa, el arranque del programa)
OVLA_PG         equ 0                   ; lo que hay en el bloque 0 fuera del overlay B (en la placa, el overlay A: pagina 50)
OVB_EXPR        equ 0                   ; entradas del overlay B (ovlb.asm)
OVB_OP          equ 3
OVB_DD          equ 6                   ; displayDialog
OVB_STOPTALK    equ 9                   ; fase 5: entradas de B para C (ovlb.asm)
OVB_HIDE        equ 12
OVB_SHOWACT     equ 15
OVB_FOLLOW      equ 18
OVB_PUTACT      equ 21
OVB_VNAME       equ 24                  ; fase 7
                IF DEFINED V4
OVB_RSLOCAL     equ 27                  ; V4: rs_local (ovb_rslocal)
OVB_OWNPUT      equ 30                  ; V4: BC = objeto, E = dueno
OVB_RESTART     equ 33                  ; V4: restart (solo en el programa)
                ENDIF
OVC_OP          equ 0                   ; entradas del overlay C (ovlc.asm)
OVC_SENT        equ 3                   ; checkAndRunSentenceScript
OVC_START       equ 6                   ; startScene (C = sala)
OVC_ROOM        equ 9                   ; load_room_state (C = sala, B = 1: con cajas)
OVC_SENTADD     equ 12                  ; doSentence desde fuera (APIVERB, APIN, APIA)
OVC_MOVECAM     equ 15                  ; moveCamera (fase 5b)
OVC_SETPAL      equ 30                  ; 10n: actorOps 11 (ovcpal.asm)
OVC_PALRST      equ 33                  ; 10n: la paleta del actor IX a la identidad (actorOps 1)
                IF DEFINED V4
OVE_CHK         equ 3                   ; displayDialog con la espera de la camara, sin actualizar CAMLAST (lo llama actorTalk, overlay B)
OVE_INIT        equ 6                   ; borra las ranuras de escala (SCSLOT)
OVE_RSCALE      equ 9                   ; escala de las cajas y ranuras de la sala (al cargarla) desde el bloque de la matriz
OVE_INITACT     equ 12                  ; initActor(0) (actorOps 8)
OVE_UITEXT      equ 24                  ; 10g-3: print en la zona de los verbos (ovd_ui.asm, en el overlay E de V4)
OVE_SLOTSC      equ 30                  ; getScaleFromSlot (C = ranura, IX = actor) -> HL = escala
OVE_UIBOX       equ 27                  ; drawBox en la zona de los verbos
OVE_MSGTICK     equ 48                  ; una vez por fotograma: el mensaje pendiente o redibujado por la camara (ui4m.asm)
OVE_CBM         equ 54                  ; createBoxMatrix sin script (sl_load, ove_cbm)
OVE_VNSTR       equ 57                  ; verbOps 20: nombre de verbo desde una cadena (ui4v.asm)
OVE_SETPAL      equ 51                  ; actorOps 11 de v4 (ove_setpal): C entra aqui con DE = el puntero del script, IX = actor
OVE_MSGCLR      equ 45                  ; el mensaje de la sala desaparece (ui4m.asm)
OVE_MSG         equ 42                  ; una pagina de mensaje sobre la sala (ui4m.asm)
OVE_VWIDTH       equ 39                  ; la anchura en pixeles de un nombre de verbo (ui4w.asm)
OVE_UIREDRAW    equ 36                  ; la interfaz de Monkey: verbos, frase e inventario en pixeles (ui4.asm)
OVE_PROT        equ 33                  ; el gancho de la proteccion anticopia de Monkey (Dial-A-Pirate, sala 90)
OVE_WTADIST     equ 21                  ; walkActorToActor con escala: IX = el otro, IY = el que anda -> HL = distancia
OVE_MATRIX      equ 18                  ; matrixOps (b_matrixOps del overlay C entra aqui con DE = el puntero del script)
OVE_SETSC       equ 15                  ; actorOps 17: C = escala
OVD_SETBOX      equ 21                  ; setBox con setupActorScale: IX = actor, C = caja
OVE_DD          equ 0                   ; V4: entradas del overlay E (ovle.asm): displayDialog con la espera de la camara
                ENDIF
OVD_WALK        equ 0                   ; entradas del overlay D (ovld.asm; fase 6): walkActors
OVD_ADJUST      equ 3                   ; adjustXYToBeInBox(IX; WKX, WKY) -> WKX, WKY, WKBOX
OVD_STARTWALK   equ 6                   ; startWalkActor(IX; WKX, WKY, WKDIR)
OVD_CALCMF      equ 9                   ; calcMovementFactor(_walkdata.next)
OVD_VSFIND      equ 30                  ; V4: almacen de verbos guardados (ovd_verbs.asm): B = id, C = saveid -> HL = indice + 1 (0: no esta)
OVD_VSSAVE      equ 33                  ;   IX = verbo activo, C = saveid -> lo pasa al almacen y libera la ranura; HL = 0 bien / 1 almacen lleno
OVD_VSTAKE      equ 36                  ;   B = ranura activa destino, C = indice + 1: el guardado pasa a ser el verbo de esa ranura
OVD_VSDEL       equ 39                  ;   B = indice + 1: lo borra
OVD_VSCOUNT     equ 42                  ;   -> HL = cuantos hay
OVD_VSGET       equ 45                  ;   B = n: el n-esimo registro usado a VREC
OVD_VSPUT       equ 48                  ;   VREC al primer hueco del almacen
OVD_VSCLR       equ 51                  ;   lo vacia
OVD_VSMIG       equ 54                  ;   partidas antiguas: los verbos de VERBS con saveid <> 0 pasan al almacen
OVD_VSFSAVE     equ 57                  ;   guardar el campo (llama a sf_save del overlay C por OVC_SFSAVE)
OVD_VSFLOAD     equ 60                  ;   cargar el campo (BC = cuantos registros lleva el fichero)
OVC_SFSAVE      equ 42                  ; V4: sf_save (ovc9.asm): DE = direccion, BC = tamano + tipo
OVC_SFLOAD      equ 45                  ; V4: sf_load
OVD_ACTORS      equ 12                  ; actores (fase 8: ovd_act.asm, solo en el programa)
PROGRAM         equ 0                   ; 1 en el programa de la placa (scumm.asm): lo mira ovld.asm

                org $4200
                include "vm_core.asm"
snd_tick:       ret                     ; el modelo en modo nucleo ("mock") no mueve VAR_MUSIC_TIMER; el programa (scumm.asm) lo simula
map_page_x:     add a,128               ; arnes: la pagina de datos v esta en la pagina fisica 128 + v (en la placa: dp_cache.inc)
                jp map_phys
code_end:
                IF $ > $8000
                defb CODIGO_POR_ENCIMA_DE_8000
                ENDIF
                org $8000
                include "tables3.inc"
tables_end:
