; =====================================================================
;  scumm.asm (v3, fase 5b) - el programa completo del interprete SCUMM v3 (Indy3 EGA) para el ZX81 con SD81 Booster: nucleo (vm_core.asm y los overlays B, C y D),
;  carga de datos (loader.asm), video HiRes con el diseno D3 (hr.asm), camara, sonido simulado y el bucle principal.
;  Plan: SCUMM/V3/PLAN.md; mapa de memoria: SCUMM/V3/FASE3.md; esta fase: FASE3.md, "Fase 5b".
;
;  Fase 7 (ui3.asm, vm_input.asm): interfaz de verbos, frase e inventario en las filas de abajo, mensajes en las 2 de arriba, cursor, raton y teclado (clics, teclas de verbo,
;  ESC, pausa con ESPACIO, SHIFT + R reinicia, SHIFT + X sale al BASIC). Lo que NO esta todavia (fase 8): actores (sprites), sonido real, guardar y cargar, overlay A.
;  El bloque 0 se queda con la ROM del ZX81.
;
;  Cargar: SCUMM.BIN en $4200 y RAND USR 16917 ($4215: la entrada ENTRY_POINT de vm_core.asm, +21).
;  Ensamblar: build_scumm.sh (pasmo scumm.asm scumm.bin scumm.sym) y los overlays ovlb.asm, ovlc.asm y ovld.asm. Los overlays van a la SD (DATA/OVLB.BIN, OVLC.BIN y OVLD.BIN)
;  y el programa los lee a sus paginas fisicas al arrancar (ov_load_all).
;
;  Memoria: $2000-$37FF ventana de datos (paginas de 6 KB)   $4200-$7FFF codigo   $8000-$869F tablas del nucleo   $8700-$87FF variables del programa
;           $8B00-$93C9 actores, nombres, verbos y cadenas   $9500-$95FF banderas de los sonidos   $A000-$BFFF bitmap HiRes   $C000-$DFFF atributos
;           $E000-$FFFF estado del nucleo
; =====================================================================

ENTRY_POINT     equ scumm_main
SV              equ $8700               ; variables del programa (SV+100.. son de hr.asm)
STACK           equ $8AF0               ; la pila ocupa $8A00-$8AEF
PROF            equ $9400               ; el perfil del juego (256 bytes de DATA.BIN; V2/TOOLS/gameprofile.py y, en v3, PROF+255 = saltar la proteccion)
PF_TPLPOS       equ PROF+8              ; donde van las dos cifras de la sala en el nombre del fichero
PF_TPL          equ PROF+13             ; desplazamiento (desde PROF) del nombre de los ficheros de sala
SNDF            equ $9500               ; 256 bytes: banderas de cada sonido (la tabla de sonidos de DATA.BIN, +1 de cada entrada: bit 3 = cancion)
SET_FAST        equ $02E7
SLOW_FAST       equ $0207
CMD_64C         equ $1C

; ---- entradas fijas de los overlays (la direccion de cada una en su overlay; las ponen ovlb.asm, ovlc.asm y ovld.asm: tienen que coincidir con las de vm.asm)
OVB_EXPR        equ 0                   ; overlay B
OVB_OP          equ 3
OVB_DD          equ 6                   ; displayDialog
OVB_STOPTALK    equ 9
OVB_HIDE        equ 12
OVB_SHOWACT     equ 15
OVB_FOLLOW      equ 18
OVB_PUTACT      equ 21
OVB_VNAME       equ 24                  ; fase 7
OVB_RSLOCAL     equ 27                  ; V4: rs_local (ovb_rslocal)
OVB_OWNPUT      equ 30                  ; V4: BC = objeto, E = dueno
OVB_RESTART     equ 33                  ; V4: restart (SHIFT + R)
OVC_OP          equ 0                   ; overlay C
OVC_SENT        equ 3                   ; checkAndRunSentenceScript
OVC_START       equ 6                   ; startScene (C = sala)
OVC_ROOM        equ 9                   ; load_room_state (C = sala, B = 1: con cajas)
OVC_SENTADD     equ 12                  ; doSentence desde fuera
OVC_MOVECAM     equ 15                  ; moveCamera (fase 5b)
OVC_SLOAD       equ 18                  ; fase 9: guardar / cargar (C = el byte a del opcode saveLoadGame; ovc9.asm)
OVC_NAME1       equ 21                  ; fase 9: el nombre de una partida en una cadena (saveLoadVars 2)
OVC_DBGROOM     equ 24                  ; 10g: ir a la sala APIN (DBG_ROOM; ovc9.asm)
OVC_GLR         equ 27                  ; 10k-2: gf_load_room (ovcgf.asm, en el overlay C)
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
OVE_TXKEEP      equ 60                  ; desde hr_makecol: la columna compuesta conserva las lineas del mensaje que hay en pantalla (ui4m.asm)
OVE_MSGTICK     equ 48                 ; una vez por fotograma: el mensaje pendiente o redibujado por la camara (ui4m.asm)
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
OVD_TMAKE       equ 27                  ; V4: libera ranuras de la capa de texto pintando lineas en la sala (ovld.asm)
OVD_PATCH       equ 24                  ; V4: parche de fondo del .GFX (ovd_patch.asm)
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
OVG_MENU        equ 0                   ; V4: entrada del overlay G (ovlg.asm): el menu de guardar y cargar
OVG_VTOP        equ 3                   ; V4: ui4g.asm (overlay G): la linea de arriba de un verbo (el inventario de Monkey en filas de 7 lineas y sus flechas)
OVG_VERBEV      equ 9                   ; V4: ui4g.asm: evh_verb (la lista UIEV)
OVG_OBJST       equ 12                  ; V4: ui4g.asm: un objeto cambia de estado
OVG_UENL        equ 6                   ; V4: ui4g.asm: salto de linea (FE 01) al dibujar un verbo
OVG_DLGX        equ 15                  ; V4: ui4g.asm: x de pantalla de una respuesta de dialogo (y su recorte a la x 16)
OVG_MOUSEY      equ 18                  ; V4: ui4g.asm: VAR_MOUSE_Y del inventario a las filas de 8 lineas desde la 152 (el hover del script 23; el dibujo y el clic usan filas de 7 desde la 149)
OVG_VLINE       equ 24                  ; V4: ui4g.asm: DE = linea de pantalla del verbo IX (en la COMPLETA: y - ue_yoff - MAINTOP)
OVG_UEWANT      equ 27                  ; V4: ui4g.asm: IX = verbo -> HL = su linea de pantalla si se dibuja (0 si no)
OVG_UEERASE     equ 30                  ; V4: ui4g.asm: IY = registro de la ranura: borra su rectangulo (ue_erase)
OVG_UESTRIP     equ 33                  ; V4: ui4g.asm: IY = registro: pone las franjas (TXL) de lo recien dibujado (solo COMPLETA)
OVG_UEALL       equ 36                  ; V4: ui4g.asm: borra todo lo dibujado (COMPLETA) y las franjas de las respuestas
OVG_CPLTICK     equ 39                  ; V4: ui4g.asm: una vez por fotograma en la COMPLETA: camara / ventana cambiadas, franjas perdidas
OVG_SKIPDRAW    equ 21                  ; V4: ui4g.asm: drawObject en la sala 15 (el agua del rio no se anima)
OVF_RUN         equ 0                   ; V4: entradas del overlay F (ovlf.asm): los sprites de los actores
OVE_DD          equ 0                   ; V4: entradas del overlay E (ovle.asm): displayDialog con la espera de la camara
                ENDIF
OVD_WALK        equ 0                   ; overlay D
OVD_ADJUST      equ 3
OVD_STARTWALK   equ 6
OVD_CALCMF      equ 9
OVD_UITEXT      equ 15              ; 10g-3: ovd_ui.asm
OVD_UIBOX       equ 18
OVD_ACTORS      equ 12                  ; fase 8: los actores (ovd_act.asm)
PROGRAM         equ 1                   ; 1 en el programa de la placa; ovld.asm incluye ovd_act.asm
OVLA_PG         equ SV+176              ; pagina del bloque 0 fuera de los overlays B, C y D: la ROM (0). vm_core.asm la lee como variable (ld a,(OVLA_PG))
OVC_DARK        equ 36                  ; 10o: oscuridad y linterna (lights): una vez por fotograma (ovcdark.asm, overlay C)
OVC_DKMASK      equ 39                  ; 10o: los atributos de la columna compuesta que quedan fuera de la linterna, a 0 (hr_makecol, antes del texto)
fl_xs           equ SV+80               ; 10o: linterna: celdas de ancho y de alto (lights a, b, 1) XOR 7 (0 = 7 x 7, el valor inicial de ScummVM v3/v4/v5)
fl_ys           equ SV+81
VSACC           equ SV+150              ; 10p: mcu.asm suma aqui (ml_acc) los VSYNC de cada lectura de $AF del handshake
ARECT           equ $8600               ; 10p: 13 x 4 bytes: dx, dy, ancho y alto (celdas) del ultimo dibujo de cada actor (ovd_act.asm -> getActorFromPos, ovb4.asm)
TXL             equ $9640               ; V4: franjas del mensaje (ui4m.asm tx_add -> ovd_act.asm aq_txclip, el texto delante de los sprites): u8 generacion, u8 n y n x (columna
TXL_MAX         equ 16                  ; primera y ultima de la sala, linea de pantalla, lineas). $9640-$9681 (TXL_MAX 16: libre desde que OV_FLG paso a $DD00 en 10k-2)

                org $4200
                include "vm_core.asm"
                include "../../COMMON/mcu.asm"
                include "loader.asm"
                include "hr.asm"
                include "ui3.asm"       ; fase 7: interfaz, mensajes, cursor, teclado y raton
                include "ac_vars.inc"   ; fase 8: variables de los actores (ovd_act.asm, overlay D)

; ---- variables
sv_sp           equ SV+0
sv_i            equ SV+2
gf_room         equ SV+3
gf_cam          equ SV+4                ; palabra: columna de la camara LOGICA
gf_fine         equ SV+6                ; scroll fino 0-7
gf_cols         equ SV+7                ; palabra
gf_npos         equ SV+9                ; palabra: ultima posicion de la camara (columnas - 32)
gf_have         equ SV+25               ; 1 si hay un .GFX cargado
gf_name         equ SV+48               ; "DATA/ROOMnn.GFX" + 0 (hasta SV+69)
gf_objsec       equ SV+70               ; palabra
gf_size         equ SV+74               ; palabra: tamano del .GFX
ml_acc          equ VSACC               ; vsyncs contados en esta vuelta (los del trabajo los suma mcu.asm)
in92            equ SV+151              ; fotogramas en la sala 92 (proteccion anticopia)
k_prev          equ SV+152
sm_ov           equ SV+153
snd_mt          equ SV+154              ; palabra: music_timer
snd_tpm         equ SV+156              ; palabra: ticks_per_music_timer (65535 hasta que una cancion fija el tempo)
snd_ctr         equ SV+158              ; palabra: music_ctr
snd_acc         equ SV+160              ; palabra: music_acc
DBG_START       equ SV+194              ; palabra de depuracion: numero de script a arrancar (la escribe el usuario desde el emulador)
DBG_ROOM        equ SV+196              ; palabra de depuracion: sala a cargar
DBG_SND         equ SV+198              ; palabra de depuracion (fase 8): un sonido sin pasar por un script; el byte alto es la operacion (1 empezar, 2 parar, 3 parar todo) y el bajo el sonido
DBG_SAVE        equ SV+200              ; palabra de depuracion (fase 9): guardar / cargar sin pasar por un script; el byte alto es la operacion (1 guardar, 2 cargar) y el bajo la ranura (SAVEnn.SAV)
DBG_VERB        equ SV+182              ; V4, depuracion: id de un verbo (100 = la frase) cuyo nombre convertido se deja en UIBUF; el motor lo pone a 0 y deja en DBG_VLEN los bytes (255 = no hay ese verbo) (ui4g.asm, og_dbgv)
DBG_VLEN        equ SV+183

; ---------------------------------------------------------------------
;  Arranque
; ---------------------------------------------------------------------
scumm_main:     di
                ld (sv_sp),sp
                ld sp,STACK
                ld a,i
                ld (sv_i),a
                call SET_FAST
                xor a
                ld (gf_have),a
                ld (OVLA_PG),a
                IF DEFINED V4
                ELSE
                ld (in92),a
                ENDIF
                ld (k_prev),a
                ld h,a
                ld l,a
                ld (DBG_START),hl
                ld (DBG_ROOM),hl
                ld (DBG_SAVE),hl
                ld a,CMD_FULLPAGING
                call mcu_send
                ld b,6                  ; bloques 6 y 7 a sus paginas ($C000 son los atributos de video)
                ld a,6
                call sc_map
                ld b,7
                ld a,7
                call sc_map
                ld a,85
                ld (2058),a             ; WRX apagado
                call hr_init            ; HiRes 8x1: bitmap y atributos a cero
                call ui_init            ; fase 7: pantalla de texto de la interfaz y cursor
                ld bc,$7FEF
                ld a,$20                ; Chroma, modo 0
                out (c),a
                IF DEFINED V4
                ld a,$FF                ; Monkey: se desplazan las filas 0-17 (la sala); las 18-23 (interfaz) se quedan quietas
                ELSE
                ld a,$FC                ; D3: se desplazan las filas 2-17 (la sala); las 0-1 (mensajes) y 18-23 (interfaz) se quedan quietas
                ENDIF
                ld (2091),a
                ld a,$FF
                ld (2092),a
                ld a,$03
                ld (2093),a
                xor a
                ld (2090),a
                call vm_init
                ld hl,ev_handler
                ld (EVVEC),hl
                ld hl,prog_host         ; fase 9: drawBox
                ld (HOSTVEC),hl
                call ov_clear
                call snd_init
                call aq_init
                call ov_load_all
                jr nc,sm_ov_ok
                ld a,1
                ld (sm_ov),a
                jp sc_quit
sm_ov_ok:       call load_data
                jr nc,sm_ok1
                ld a,2
                ld (sm_ov),a
                jp sc_quit
sm_ok1:
                IF DEFINED V4
                ld hl,OVE_INIT          ; las ranuras de escala a 0 y PROTON = PROF+255 (el overlay E y DATA.BIN ya estan cargados)
                call call_ove
                ENDIF
                xor a                   ; 10o: linterna de 7 x 7 (ScummVM: _flashlight.xStrips = yStrips = 7); la RAM no llega a cero
                ld (fl_xs),a
                ld (fl_ys),a
                ld hl,1                 ; el script de arranque
                ld (APIN),hl
                call vm_run_script
boot_done:      ld a,(ERR)
                or a
                jp nz,sm_err

main_loop:      in a,(ClkPort)          ; scummLoop dura VAR_TIMER_NEXT jiffies (1/60 s, minimo 1): al menos 5/6 de ese numero de fotogramas
                call vs_add             ; 10p: contando desde el principio de la vuelta (ml_acc ya tiene los VSYNC que han pasado durante el
                jr ml_c                 ; trabajo; los suma mcu.asm): como ScummVM, la espera descuenta lo que ha tardado (antes era trabajo + 5)
ml_w:           call wait_vs
                ld hl,ml_acc
                add a,(hl)
                ld (hl),a
ml_c:           ld a,(VAR_TIMER_NEXT)
                cp 40
                jr c,ml_t
                ld a,40
ml_t:           ld l,a
                ld h,0
                ld d,h
                ld e,l
                add hl,hl
                add hl,hl
                add hl,de               ; * 5
                ld de,3
                add hl,de
                ld b,0                  ; / 6
ml_d:           ld de,6
                or a
                sbc hl,de
                jr c,ml_dd
                inc b
                jr ml_d
ml_dd:          ld a,b
                or a
                jr nz,ml_n
                inc a
ml_n:           ld b,a                  ; B = fotogramas que debe durar
                ld a,(ml_acc)
                cp b
                jr c,ml_w
                xor a                   ; la cuenta de la vuelta siguiente empieza aqui
                ld (ml_acc),a
                ld a,b                  ; DELTA: la duracion pedida (ScummVM: scummLoop(VAR_TIMER_NEXT)), aunque la vuelta haya tardado mas
                ld (DELTA),a
ml_dset:        call hr_frame           ; el hardware sigue a la camara nada mas empezar el fotograma
                ld hl,(DBG_START)       ; depuracion: un numero de script (DBG_START) o de sala (DBG_ROOM) escrito aqui desde el emulador (o TS_POKE del arnes) se
                ld a,h                  ; arranca / carga en este fotograma (el motor lo pone a 0)
                or l
                jr z,ml_nd
                ld (APIN),hl
                ld hl,0
                ld (DBG_START),hl
                call vm_run_script
ml_nd:          ld hl,(DBG_ROOM)
                ld a,h
                or l
                jr z,ml_nr
                ld (APIN),hl            ; 10g: como el comando room del depurador de ScummVM (dbg_room, ovc9.asm): la sala del ego, parar los sonidos y startScene
                ld hl,0
                ld (DBG_ROOM),hl
                call snd_stopall
                call vm_dbg_room
ml_nr:          ld hl,(DBG_SND)
                ld a,h
                or a
                jr z,ml_ns
                ld b,a                  ; B = operacion
                ld h,0
                ld (EVARGS),hl          ; el sonido, como lo deja el nucleo
                ld hl,0
                ld (DBG_SND),hl
                ld a,b
                cp 1
                jr nz,ml_s2
                call snd_start
                jr ml_ns
ml_s2:          cp 2
                jr nz,ml_s3
                call snd_stop
                jr ml_ns
ml_s3:          call snd_stopall
ml_ns:          ld hl,(DBG_SAVE)        ; fase 9: guardar (1) o cargar (2) la ranura entre dos fotogramas (el arnes lo prueba asi; el juego usa el opcode saveLoadGame)
                ld a,h
                or a
                jr z,ml_nv
                ld b,a
                ld a,l
                and $1F
                ld c,a
                ld hl,0
                ld (DBG_SAVE),hl
                ld a,b
                cp 1
                ld a,$80
                jr z,ml_sv
                ld a,$40
ml_sv:          or c
                ld c,a
                ld hl,OVC_SLOAD
                call call_ovc
ml_nv:
                IF DEFINED V4
                ld hl,OVE_PROT          ; Dial-A-Pirate (sala 90): con la opcion del perfil se teclea solo (overlay E)
                call call_ove
                ELSE
                call protection_hook
                ENDIF
ml_vm:          call in_poll            ; fase 7: el suceso de entrada del fotograma (INEV)
                call pan_update         ; fase 9: la ventana movil sigue al cursor
                call vy_update          ; 10k-2: y la vertical (solo en la disposicion COMPLETA; txtlayer.asm)
                call vm_frame
frame_done:     ld a,(ERR)
                or a
                jr nz,sm_err
                ld hl,OVC_DARK          ; 10o: oscuridad y linterna (lights), antes de que la camara o gd_update dibujen la sala
                call call_ovc
                call cam_update
                call gd_update
                IF DEFINED V4
                ld hl,OVF_RUN           ; V4 (formato B): los actores en el overlay F
                call call_ovf
                ELSE
                ld hl,OVD_ACTORS        ; fase 8: los sprites de los actores (despues de la camara y de los objetos: usan la camara del hardware)
                call call_ovd
                ENDIF
                call ui_frame           ; fase 7: verbos, mensajes y cursor
                call hr_end             ; si el motor de scroll tiene una orden, se cierra ahora (hr.asm)
                jp main_loop

sm_err:         ld a,(ERR)
                ld (sm_ov),a
                jr sc_quit

sc_quit:        call dp_close           ; el DATA.BIN se cierra
                ld a,CMD_STOPVGM        ; el sonido que suene se para
                call mcu_send
                call sc_hide_sprites
                xor a                   ; fase 8: sin sprites extra y la hoja en su bloque de siempre
                ld (2131),a
                ld a,2
                ld (2129),a
                xor a                   ; paleta de 16 desactivada otra vez
                ld (2067),a
                ld b,0                  ; el bloque 0 vuelve a la ROM (la usa SLOW_FAST)
                xor a
                call sc_map
                ld a,85
                ld (2045),a
                ld (2098),a
                ld (2090),a
                ld a,255
                ld (2093),a
                ld bc,$7FEF
                ld a,$0C
                out (c),a
                ld a,CMD_64C
                call mcu_send
                ld a,(sv_i)
                ld i,a
                call SLOW_FAST
                ld sp,(sv_sp)
quit_ret:       ld a,(sm_ov)
                ld c,a                  ; PRINT USR: 0 = salida normal, si no el codigo de error de la VM (o 1: faltan los overlays, 2: falta DATA.BIN)
                ld b,0
                ret

sc_hide_sprites:
                ld b,64
sh1:            ld a,b
                dec a
                ld (2100),a
                xor a
                ld (2101),a
                djnz sh1
                ret

; bloque A, pagina B (paginacion completa)
sc_map:         ld c,MAP_PORT
                out (c),a
                ret

; ---------------------------------------------------------------------
;  Proteccion anticopia (D2, PROF+255 = 1: el perfil pide saltarla): en la sala 92, a los 30 fotogramas Var[57] = 1 (lo que hace el script local 204 al acertar)
;  (vmmodel3.protection_hook)
; ---------------------------------------------------------------------
protection_hook:
                IF DEFINED V4
                ret                     ; V4 (Monkey): el gancho esta en el overlay E (ove_prot; ml_nv lo llama)
                ELSE
                ld a,(CURROOM)
                cp 92
                jr z,ph_92
                xor a
                ld (in92),a
                ret
ph_92:          ld hl,in92
                inc (hl)
                ld a,(PROF+255)
                or a
                ret z
                ld a,(in92)
                cp 31
                ret c
                ld hl,1
                ld (VARS+2*57),hl
                ret
                ENDIF

; ---------------------------------------------------------------------
;  Salir (SHIFT + X), reiniciar (SHIFT + R) y pausa (ESPACIO): las llama in_poll (ui3.asm)
; ---------------------------------------------------------------------
sc_quit_key:    jp sc_quit

restart:        ld sp,STACK             ; el juego empieza de nuevo (SHIFT + R): como el arranque, sin volver a leer los overlays
                IF DEFINED V4
                ld hl,OVB_RESTART       ; V4: el cuerpo esta en el overlay B (ovb_restart: no cabia en el residente); deja en sm_ov 0 o 2 (falta DATA.BIN)
                call call_ovb
                ld a,(sm_ov)
                or a
                jp z,sm_ok1
                jp sc_quit
                ELSE
                call dp_close
                call hr_init
                call ui_init
                call vm_init
                ld hl,ev_handler
                ld (EVVEC),hl
                ld hl,prog_host
                ld (HOSTVEC),hl
                call ov_clear
                call snd_init
                call aq_init
                call sd_stopvgm         ; el sonido del juego anterior
                xor a
                ld (gf_have),a
                ld (in92),a
                call load_data
                jp nc,sm_ok1
                ld a,2
                ld (sm_ov),a
                jp sc_quit
                ENDIF

; 10g: DBG_ROOM -> dbg_room (overlay C) con la pila de la API (un error vuelve aqui, como vm_load_room)
vm_dbg_room:    ld (TOPSP),sp
                ld a,$FF
                ld (CUR),a
                ld hl,OVC_DBGROOM
                jp call_ovc

; ESPACIO: pausa. PAUSA arriba hasta que se vuelve a pulsar ESPACIO (el mensaje que hubiera se guarda y se restaura)
do_pause:       ld hl,UIVB
                ld de,UIBUF
                ld bc,42
                ldir
                ld hl,pause_txt
                ld de,UIVB
dpa_t:          ld a,(hl)
                or a
                jr z,dpa_e
                inc hl
                push hl
                call ui_code
                ld (de),a
                inc de
                pop hl
                jr dpa_t
dpa_e:          call hr_ui
dpa_r:          call wait_vs            ; espera a que se suelte ESPACIO y se vuelva a pulsar
                call kbd_scan
                ld a,b
                cp ' '
                jr z,dpa_r
dpa_p:          call wait_vs
                call kbd_scan
                ld a,b
                cp ' '
                jr nz,dpa_p
dpa_u:          call wait_vs
                call kbd_scan
                ld a,b
                cp ' '
                jr z,dpa_u
                ld a,' '
                ld (ik_prev),a
                ld hl,UIBUF
                ld de,UIVB
                ld bc,42
                ldir
                call hr_ui
                ld a,1
                ld (ui_dirty),a
                ret
                                        ; (pause_txt: al final, tras las tablas; 10p)

; espera al siguiente VSYNC; A = cuantos han pasado (>= 1)
wait_vs:        ld a,(vs_extra)         ; un redibujado ya ha esperado el VSYNC de este fotograma
                or a
                jr z,wv_n
                push af
                xor a
                ld (vs_extra),a
                pop af
                ret
wv_n:           in a,(ClkPort)
                ld bc,2000
wv1:            in a,(ClkPort)
                and $7E
                jr nz,wv_ok
                dec bc
                ld a,b
                or c
                jr nz,wv1
                ld a,2
wv_ok:          rrca
                ret

; ---------------------------------------------------------------------
;  Overlays B, C y D: ficheros de DATA/ a sus paginas fisicas (por la ventana de datos). Carry si falla
; ---------------------------------------------------------------------
ov_load_all:    ld hl,ovn_b
                ld a,OVB_PAGE
                call ov_load
                ret c
                ld hl,ovn_c
                ld a,OVC_PAGE
                call ov_load
                ret c
                ld hl,ovn_d
                ld a,OVD_PAGE
                call ov_load
                ret c
                IF DEFINED V4
                ld hl,ovn_e
                ld a,OVE_PAGE
                call ov_load
                ret c
                ld a,'F'
                ld (ovn_e+8),a
                ld hl,ovn_e
                ld a,OVF_PAGE
                call ov_load
                ret c
                ld a,'G'
                ld (ovn_e+8),a
                ld hl,ovn_e
                ld a,OVG_PAGE
                call ov_load
                ret c
                ENDIF
                ld a,1
                call map_phys           ; la ventana vuelve a su pagina de arranque
                or a
                ret
                                        ; (ovn_b, ovn_c y ovn_d: al final, tras las tablas; 10p)

; HL = nombre, A = pagina fisica
ov_load:        ld (ov_pg),a
                call f_open
                cp $FF
                jr nz,ovl1
                scf
                ret
ovl1:           ld (ld_h),a
                ld hl,ov_stat           ; fstat: 4 bytes de tamano, 4 de fecha y el estado
                ld a,CMD_FSTAT
                call mcu_send
                ld a,(ld_h)
                call mcu_send
                ld b,4
ovl2:           call mcu_recv
                ld (hl),a
                inc hl
                djnz ovl2
                ld b,5
ovl3:           call mcu_recv
                djnz ovl3
                ld a,(ov_pg)
                call map_phys
                ld bc,(ov_stat)
                ld hl,WINDOW
                ld a,(ld_h)
                call f_read_n
                ld a,(ld_h)
                call f_close
                or a
                ret
ov_pg:          defb 0
                                        ; (ov_stat: al final, tras las tablas; 10p)

; ---------------------------------------------------------------------
;  Sucesos del nucleo (EVVEC): A = suceso. Solo sala, objetos y sonido (fase 5b): el texto, los verbos y el resto llegan con las fases 7 y 8
; ---------------------------------------------------------------------
ev_handler:     push af
                push bc
                push de
                push hl
                push ix
                push iy
                cp EV_TEXT
                jr z,evh_text
                cp EV_VERB
                jr z,evh_verb
                cp EV_PALETTE
                jr z,evh_pal
                cp EV_ROOM_LOAD
                jr z,evh_room
                cp EV_SOUND_START
                jr z,evh_sstart
                cp EV_SOUND_STOP
                jr z,evh_sstop
                cp EV_SOUND_STOPALL
                jr z,evh_sall
                cp EV_SOUND_QUERY
                jr z,evh_sq
                cp EV_OBJSTATE
                jr z,evh_os
                cp EV_DRAWOBJ
                jr z,evh_draw
                jr evh_end
evh_draw:       ld hl,(EVARGS)          ; fase 9: drawObject: el objeto pasa a lo mas alto de lo que se dibuja (el orden de las llamadas, como la cola de ScummVM)
                ld b,h
                ld c,l
                call obj_index
                jr nz,evh_obj
                dec a
                call ov_zpush
                call hr_osync           ; 10k-4: drawObject con x/y mueve el objeto: tambien su registro del .GFX
evh_obj:        ld a,1                  ; cambia el estado de un objeto: la sala se vuelve a componer (una vez por fotograma, gd_update)
                ld (gd_pending),a
                jr evh_end
                IF DEFINED V4
evh_os:         ld hl,OVG_OBJST         ; (2026-12-09) un objeto cambia de estado: si deja de dibujarse, los textos de la capa que tenia encima salen con el (overlay G)
                call call_ovg
                jr evh_obj
                ELSE
evh_os:         jr evh_obj
                ENDIF
evh_text:       call ui_text_ev
                jr evh_end
evh_verb:       ld a,1
                ld (ui_dirty),a
                IF DEFINED V4
                ld hl,OVG_VERBEV        ; (2026-12-09) la lista UIEV de verbos tocados, en el overlay G (hace sitio en el residente)
                call call_ovg
                ENDIF
                jr evh_end
evh_pal:        call hr_pal_apply       ; fase 8: roomOps 2 y 4
                jr evh_end
evh_room:       ld b,63                 ; 10a: los sprites de los actores (0-62; el 63 es el cursor) se apagan ANTES de borrar el fondo: actors_run los
                call sh1                ; apagaba un fotograma despues de leer la sala nueva de la SD y se veian encima de la pantalla en negro
                xor a
                ld (2131),a             ; y los sprites extra
                ld (aq_used),a          ; no queda ninguno encendido (au_hide no tiene nada que apagar)
                IF DEFINED V4
                ld (TXL+1),a            ; ni franjas de mensaje (el arranque pasa por aqui antes de dibujar actores)
                ENDIF
                call ov_clear          ; fase 9: el texto suelto y las cajas de la sala anterior
                ld hl,OVC_GLR           ; 10k-2: gf_load_room esta en el overlay C (los dos que lanzan EV_ROOM_LOAD ya lo tienen mapeado:
                call call_ovc           ; call_ovc no cambia la pagina, pero vale tambien si algun dia llega sin C)
                ld a,2                  ; los actores siguen apagados dos fotogramas: la camara del hardware aun va a su sitio
                ld (aq_hold),a
                jr evh_end
evh_sstart:     call snd_start
                jr evh_end
evh_sstop:      call snd_stop
                jr evh_end
evh_sall:       call snd_stopall
                jr evh_end
evh_sq:         call snd_query
evh_end:        pop iy
                pop ix
                pop hl
                pop de
                pop bc
                pop af
                ret

; ---------------------------------------------------------------------
;  Sonido: snd3.asm (fase 8)
; ---------------------------------------------------------------------
; fase 8: a 0 las variables de los actores (lista, cache de firma, contadores de poses)
aq_init:        ld hl,ACV
                ld de,ACV+1
                ld bc,AC_ZERO-1
                ld (hl),0
                ldir
                ld hl,AC2V              ; fase 8: las variables de los sprites extra
                ld de,AC2V+1
                ld bc,15
                ld (hl),0
                ldir
                xor a
                ld (2129),a             ; las hojas (y las entradas de los sprites extra) en el bloque 0 de la sombra: $0000-$07DF
                ld (2131),a
                ret

                include "snd3.asm"
                include "txtlayer.asm"  ; fase 9: texto suelto y cajas encima de la sala, y la ventana movil

; ---------------------------------------------------------------------
;  Camara: la posicion logica (gf_cam, gf_fine) sale de CAMCUR (x del centro de la pantalla; v3: la izquierda es cur - 160), acotada a la sala. El hardware la sigue
;  (hr.asm: hr_frame y hr_end). moveCamera y los modos de la camara (seguir a un actor, panoramica) son de las fases 7 y 8: aqui solo la posicion que dejan los scripts.
; ---------------------------------------------------------------------
cam_update:     ld a,(gf_have)
                or a
                ret z
                ld hl,(CAMCUR)
                ld de,-160
                add hl,de
                bit 7,h
                jr z,cu_pos
                ld hl,0
cu_pos:         ex de,hl                ; DE = izquierda en pixeles
                ld hl,(gf_npos)         ; maximo = (columnas - 32) * 8
                bit 7,h
                jr z,cu_mx
                ld hl,0
cu_mx:          add hl,hl
                add hl,hl
                add hl,hl
                ld (cu_max),hl
                push hl
                or a
                sbc hl,de               ; maximo - izquierda
                pop hl
                jr nc,cu_ok
                ex de,hl                ; DE = maximo
cu_ok:          ld (ov_left),de         ; fase 9: el borde izquierdo de SCUMM (sin la ventana movil)
                ld a,(pan_on)
                or a
                jr z,cu_np
                ld hl,64                ; la ventana corrida 64 pixeles (acotada al maximo)
                add hl,de
                ex de,hl
                ld hl,(cu_max)
                or a
                sbc hl,de
                jr nc,cu_np
                ld de,(cu_max)
cu_np:          ld hl,(ov_left)
                ex de,hl
                push hl                 ; la izquierda con la ventana
                or a
                sbc hl,de               ; menos la de SCUMM: lo que esta corrida
                IF DEFINED V4
                ld de,(pan_px)          ; M3-5: solo las respuestas de un dialogo (ui_dlg) siguen a la ventana: si pan_px cambia, se dibujan de nuevo
                ld a,l
                xor e
                jr nz,cu_pc
                ld a,h
                xor d
                jr z,cu_pn
cu_pc:          ld a,(ui_dlg)
                or a
                jr z,cu_pn
                ld a,1
                ld (ui_dirty),a
                ld a,255
                ld (UIEV),a             ; las respuestas del dialogo se dibujan de nuevo (x - pan_px)
cu_pn:
                ENDIF
                ld (pan_px),hl
                pop de
                ld a,e
                and 7
                ld (gf_fine),a
                srl d
                rr e
                srl d
                rr e
                srl d
                rr e
                ld (gf_cam),de
                ret

; ---------------------------------------------------------------------
;  Objetos que se dibujan: drawRoomObject de ScummVM (object.cpp): se dibuja si su estado no es 0 y, mientras tiene padre, el estado del padre (& $F) es el que pide.
;  A = indice (desde 0) en la sala -> carry si se dibuja. Registros de 14 bytes en RBLOB (OBJP): id, ..., OB_PAR, OB_PST
; ---------------------------------------------------------------------
od_rec:         dec a                   ; A = indice desde 1 -> HL = registro
                ld l,a
                ld h,0
                add hl,hl
                ld d,h
                ld e,l                  ; 2x
                add hl,hl               ; 4x
                add hl,de               ; 6x
                add hl,hl               ; 12x
                add hl,de               ; 14x
                ld de,(OBJP)
                add hl,de
                ret

obj_drawn:      inc a
                ld (od_b),a             ; b = el objeto (desde 1)
                call od_rec
                push hl                 ; fase 10b: el registro se aprovecha para mirar el padre (antes se volvia a calcular)
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld hl,OBJST
                add hl,de
                ld a,(hl)
                pop hl
                and $0F
                ret z                   ; sin estado: no se dibuja (NC)
                ld a,(od_b)
                push hl
                ld hl,NROBJ
                cp (hl)
                pop hl
                jr c,od_r1
                jr z,od_r1
                scf
                ret
od_loop:        ld a,(od_b)
                ld hl,NROBJ
                cp (hl)
                jr c,od_re
                jr z,od_re
                scf                     ; un registro que no existe (estado 0, padre 0): sin padre, se dibuja
                ret
od_re:          call od_rec
od_r1:          push hl
                ld de,OB_PST
                add hl,de
                ld a,(hl)
                ld (od_st),a            ; el estado que pide del padre
                pop hl
                ld de,OB_PAR
                add hl,de
                ld a,(hl)
                or a
                jr nz,od_par
                scf                     ; sin padre: se dibuja
                ret
od_par:         ld (od_b),a
                ld hl,NROBJ
                cp (hl)
                jr c,od_ex
                jr z,od_ex
                xor a                   ; el padre no existe: estado 0
                jr od_cmp
od_ex:          call od_rec
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld hl,OBJST
                add hl,de
                ld a,(hl)
                and $0F
od_cmp:         ld hl,od_st
                cp (hl)
                jr z,od_loop            ; el padre esta como pide: se mira su propio padre
                or a                    ; no: NC, no se dibuja
                ret
od_b:           defb 0
od_st:          defb 0

; ---------------------------------------------------------------------------------------------------------------
;  Final del programa. El codigo tiene que acabar por debajo de $8000: por encima la ULA del ZX81 mete NOPs en la captura de instrucciones.
;  Las tablas del nucleo son solo datos y van aqui.
; ---------------------------------------------------------------------------------------------------------------
code_end:
                IF DEFINED V4
UIREC:          defs 5*NVERB            ; M3-5 (ui4.asm): de cada ranura de verbo, el rectangulo dibujado (byte izquierdo, byte derecho, linea) y la firma de su registro
                ENDIF
                IF $ > $8000
                defb CODIGO_POR_ENCIMA_DE_8000
                ENDIF
                org $8000
                include "tables3.inc"
; 10p: datos que no son codigo, fuera del residente (por encima de $8000 solo importa la captura de instrucciones; leer datos vale)
ovn_b:          defb "DATA/OVLB.BIN",0
ovn_c:          defb "DATA/OVLC.BIN",0
ovn_d:          defb "DATA/OVLD.BIN",0
                IF DEFINED V4
ovn_e:          defb "DATA/OVLE.BIN",0  ; (la letra, en +8, se cambia por F y G en ov_load_all: no caben tres nombres en las tablas)
                ENDIF
ov_stat:        defs 4
pause_txt:      defb "GAME PAUSED - PRESS SPACE",0
kbd_tab:        defb 0,'z','x','c','v'          ; $FE
                defb 'a','s','d','f','g'        ; $FD
                defb 'q','w','e','r','t'        ; $FB
                defb '1','2','3','4','5'        ; $F7
                defb '0','9','8','7','6'        ; $EF
                defb 'p','o','i','u','y'        ; $DF
                defb 13,'l','k','j','h'         ; $BF
                defb ' ','.','m','n','b'        ; $7F
pu_cx:          defb 0                  ; 10p: pan_update: la x del cursor y la del protagonista en el fotograma anterior
pu_ex:          defw 0
                IF DEFINED V4
VTH:            defw 8                  ; ui4.asm vtop -> find_verb: lineas que se pueden pulsar del verbo (24 las flechas del inventario de Monkey)
UIEV:           defs 8                  ; cuenta de los verbOps desde el ultimo dibujo y sus ids (hasta 6; 255 = repintar todo). Es un dato: aqui (por encima de $8000) deja sitio al
                ENDIF                   ; residente (antes iba tras UIREC, debajo de $8000)
tables_end:
                IF tables_end > ARECT
                defb LAS_TABLAS_PISAN_ARECT
                ENDIF
                IF DEFINED V4
                IF tables_end > SCSLOT
                defb LAS_TABLAS_PISAN_SCSLOT
                ENDIF
                IF ARECT+52 > BXSC
                defb ARECT_PISA_BXSC
                ENDIF
                ENDIF
