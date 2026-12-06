; =====================================================================
;  ovle.asm - overlay E de la compilacion V4 (Monkey Island 1, SCUMM v4; M3 de SCUMM/V4/PLAN_M3.md): pagina fisica 45, mapeada en el bloque 0
;  (solo lectura) mientras corre una de sus entradas (call_ove, vm_core.asm). Como B, C y D: se ensambla aparte (org $0000) con los simbolos del
;  residente (vm.sym) y las variables van en la RAM del nucleo. Hoy lleva la espera de la camara de displayDialog; aqui iran el escalado de posturas,
;  las matrices de cajas v4 y el traje 116 (SCUMM/V4/PRESUPUESTO_M3.md). Solo existe con --equ V4=1.
; =====================================================================
                IF DEFINED V4
                include "vm.sym"
SLAY            equ GW+98+81            ; scale_y de slot_scale (igual que en walk4.asm: V4W + 81)
CBV             equ GW+98               ; createBoxMatrix (cbm.asm; nunca a la vez que la caminata)
NAC             equ CBV                 ; 16: las cuatro esquinas de la caja i
NBC             equ CBV+16              ; 16: las de la caja j
CBI             equ CBV+32
CBJ             equ CBV+33
CBN             equ CBV+34              ; numero de cajas
CBK             equ CBV+35
CBEA            equ CBV+36              ; arista de la caja i
CBEB            equ CBV+37              ; arista de la caja j
CBF             equ CBV+38              ; desplazamiento de la coordenada fija (0 x, 2 y)
CBS             equ CBV+39
CBIK            equ CBV+40              ; itin[i][k]
CBIT            equ CBV+41
CBA             equ CBV+42
CBP0            equ CBV+43              ; punteros a las esquinas de las dos aristas
CBP1            equ CBV+45
CBP2            equ CBV+47
CBP3            equ CBV+49
CBRI            equ CBV+51              ; puntero a la fila i
CBOP            equ CBV+53              ; puntero de salida
CBT0            equ CBV+55              ; ALO, AHI, BLO, BHI (8 B)
CBX0            equ CBV+63              ; bbox: minimo y maximo de un eje
CBX1            equ CBV+67
CBX2            equ CBV+68
IBB             equ CBV+70              ; bbox de la caja i: xmin, xmax, ymin, ymax
JBB             equ CBV+78              ; la de la caja j
CBD             equ CBV+86
ADJ             equ $2000               ; en la pagina W (bloque 1): adj y itin (64 x 64 B cada una); la salida va encima de adj
ITN             equ $3000
                org $0000
                jp ove_dd               ; OVE_DD (+0): displayDialog de v4 (cada fotograma, desde tf_dd de vm_core.asm)
                jp ove_chk              ; OVE_CHK (+3): lo mismo sin actualizar CAMLAST (actorTalk, en el overlay B)
                jp ove_init             ; OVE_INIT (+6): las ranuras de escala a 0 (al arrancar)
                jp ove_rscale           ; OVE_RSCALE (+9): la escala de las cajas y las ranuras de la sala (al cargarla)
                jp ove_initact          ; OVE_INITACT (+12): initActor(0), IX = actor, SC+0 = su numero
                jp ove_setsc            ; OVE_SETSC (+15): actorOps 17, IX = actor, C = escala
                jp ove_matrix           ; OVE_MATRIX (+18): matrixOps (DE = el puntero del script)
                jp ove_wtadist          ; OVE_WTADIST (+21): walkActorToActor con escala
                jp ovd_uitext           ; OVE_UITEXT (+24): print en la zona de los verbos (ovd_ui.asm, antes en D)
                jp ovd_uibox            ; OVE_UIBOX (+27)
                jp ove_slotsc           ; OVE_SLOTSC (+30): getScaleFromSlot (C = ranura, IX = actor) -> HL
                jp ove_prot             ; OVE_PROT (+33): el gancho de Dial-A-Pirate
                jp ove_uiredraw         ; OVE_UIREDRAW (+36): la interfaz (verbos, frase, inventario) en el bitmap (ui4.asm; M3-5)
                jp ove_vwidth           ; OVE_VWIDTH (+39): la anchura en pixeles de un nombre de verbo (ui4w.asm)
                jp ove_msg              ; OVE_MSG (+42): una pagina de mensaje sobre la sala (ui4m.asm)
                jp ove_msgclr           ; OVE_MSGCLR (+45): el mensaje desaparece
                jp ove_msgtick          ; OVE_MSGTICK (+48): una vez por fotograma (mensaje pendiente o camara cambiada)
                jp ove_setpal           ; OVE_SETPAL (+51): actorOps 11 (Actor::setPalette) con la paleta del traje de v4
                jp ove_cbm              ; OVE_CBM (+54): createBoxMatrix sin script (al cargar una partida con la matriz hecha por createBoxMatrix)
                jp ove_vnstr            ; OVE_VNSTR (+57): verbOps 20 (nombre de verbo desde una cadena; ui4v.asm)
                jp ove_curcmd           ; OVE_CURCMD (+60): cursorCommand 10, 11, 13 y 14 (InitCharset)

; displayDialog (ScummEngine::displayDialog, version >= 4): no hace nada mientras la camara se mueve: dest / 8 != cur / 8 o cur != _last (la camara
; de este fotograma no es la del anterior). Despues, si hay mensaje y no queda espera (TALKDLY), llama al overlay B. Al final CAMLAST = CAMCUR (el modelo
; lo hace al final de cada fotograma; nadie mas toca la camara entre ove_dd y ese punto). ove_chk es todo menos la actualizacion de CAMLAST
ove_dd:         call ove_chk
                ld hl,(CAMCUR)
                ld (CAMLAST),hl
                ret
ove_chk:        ld a,(HAVEMSG)
                or a
                ret z
                ld hl,(CAMCUR)
                ld de,(CAMDEST)
                ld a,h
                xor d
                ret nz
                ld a,l
                xor e
                and $F8
                ret nz
                ld de,(CAMLAST)
                or a
                sbc hl,de
                ld a,h
                or l
                ret nz
                ld hl,(TALKDLY)
                ld a,h
                or l
                ret nz
                ld hl,OVB_DD
                jp call_ovb

; ---------------------------------------------------------------- escalas de v4
ove_init:       ld hl,SCSLOT
                ld de,SCSLOT+1
                ld bc,207
                ld (hl),0
                ldir                    ; (SCSLOT, MKIN, MKDG, PROTON, MATNEW, CSID, CSLD y MFS)
                IF PROGRAM
                ld a,(PROF+255)         ; el perfil pide saltar la proteccion
                ld (PROTON),a
                ENDIF
                ret

; ---------------------------------------------------------------- InitCharset (cursorCommand 13; ScummEngine::initCharset, string.cpp)
; Entra el overlay B con ARGS = [k, id]. Solo cambian el dibujo las fuentes 3 y 4 (903.LFL y 904.LFL, V4/PLAN_M3.md: la 1 es la de la interfaz, ya residente (font4.bin),
; y la 2, la de los dialogos, sigue siendo la nuestra): CSID = 3 o 4, y 0 con cualquier otro id. Como ScummEngine_v4::loadCharset, la fuente se lee de la SD solo si no
; esta ya en su pagina (CSLD). Con la opcion del perfil apagada ([juego] charsets = 0: PROF+254) o si la lectura falla, CSID = 0 (la nuestra, como antes de InitCharset).
; En el arnes (sin SD ni perfil) la fuente "se carga" siempre.
ove_curcmd:     ld a,(ARGS)
                cp 13
                ret nz
                ld hl,(ARGS+2)
                ld a,h
                or a
                jr nz,oc_off
                ld a,l
                cp 3
                jr z,oc_on
                cp 4
                jr nz,oc_off
oc_on:          ld b,a
                IF PROGRAM
                ld a,(PROF+254)
                or a
                jr z,oc_off
                ld a,(CSLD)
                cp b
                jr z,oc_set             ; la ultima fuente pedida sigue en la pagina
                push bc
                ld hl,OVG_FONT         ; el overlay G la lee de la SD (CSLD = B, o 0 si no ha podido)
                call call_ovg
                pop bc
                ld a,(CSLD)
                or a
                jr z,oc_off
                ELSE
                ld a,b
                ld (CSLD),a
                ENDIF
oc_set:         ld a,b
                ld (CSID),a
                ret
oc_off:         xor a
                ld (CSID),a
                ret

; ove_rscale: tras cargar las cajas de la sala, el bloque de la matriz (pack_data3.matrix_blob: u16 tamano, matriz, una palabra de escala por caja y
; 4 x (s1, y1, s2, y2) del bloque SA) da BXSC y las ranuras 1-4 (las que traen algun valor: setScaleSlot(i, 0, y1, s1, 0, y2, s2)); sin cajas no hace nada
ove_rscale:     ld a,(NBOXES)
                or a
                ret z
                ld a,(MATPG)
                call map_page
                ld hl,(MATP)
                ld c,(hl)
                inc hl
                ld b,(hl)
                inc hl
                add hl,bc               ; HL = las escalas de las cajas
                ld a,(NBOXES)
                add a,a
                ld c,a
                ld b,0
                ld de,BXSC
                ldir                    ; (HL = el bloque SA)
                ld iy,SCSLOT
                ld c,4
rs_l:           push hl
                ld b,8
                xor a
rs_o:           or (hl)
                inc hl
                djnz rs_o
                pop hl
                jr z,rs_n
                xor a
                ld (iy+0),a
                ld (iy+1),a
                ld (iy+4),a
                ld (iy+5),a
                ld a,(hl)               ; s1
                ld (iy+8),a
                inc hl
                inc hl
                ld a,(hl)               ; y1
                ld (iy+2),a
                inc hl
                ld a,(hl)
                ld (iy+3),a
                inc hl
                ld a,(hl)               ; s2
                ld (iy+9),a
                inc hl
                inc hl
                ld a,(hl)               ; y2
                ld (iy+6),a
                inc hl
                ld a,(hl)
                ld (iy+7),a
                inc hl
                jr rs_x
rs_n:           ld de,8
                add hl,de
rs_x:           ld de,10
                add iy,de
                dec c
                jr nz,rs_l
                jp restore_win

; ek_boxk: BC = caja -> A = indice de la caja (la n se lee como la n-1); carry si no hay cajas o la caja es $FF; fuera de rango: E_RANGE (igual que box_k de walk4.asm)
ek_boxk:        ld a,(NBOXES)
                or a
                jr z,ek_none
                ld a,b
                or a
                jp nz,err_range
                ld a,c
                cp $FF
                jr z,ek_none
                ld hl,NBOXES
                cp (hl)
                jr c,ek_ok
                jp nz,err_range
                dec a
ek_ok:          or a
                ret
ek_none:        scf
                ret

; matrixOps (o5_matrixOps, v4): subopcode & 31: 1 setBoxFlags(B1, B2), 2 setBoxScale, 3 escala por ranura ((b - 1) | 0x8000), 4 createBoxMatrix (cbm.asm)
ove_matrix:     ld a,(de)
                inc de
                ld (OPC),a
                and $1F
                cp 4
                jr z,om_c4
                jr nc,om_4              ; (ScummVM no tiene default: un subopcode distinto de 1-4 no hace nada)
                or a
                jr z,om_4
                push af
                call rd_vb1
                push bc
                call rd_vb2
                ld (SPTR),de
                pop hl                  ; HL = la caja, BC = el segundo operando
                pop af
                push bc
                ld b,h
                ld c,l
                cp 1
                jr nz,om_s
                call box_addr
                pop bc
                ret c
                ld de,17
                add hl,de
                ld (hl),c               ; las banderas son el byte +17 de la caja
                ret
om_s:           push af
                call ek_boxk
                jr c,om_n
                ld e,a
                ld d,0
                ld hl,BXSC
                add hl,de
                add hl,de
                pop af
                pop bc
                cp 3
                jr nz,om_w
                dec bc
                set 7,b
om_w:           ld (hl),c
                inc hl
                ld (hl),b
                ret
om_n:           pop af
                pop bc
                ret
om_c4:          ld (SPTR),de            ; createBoxMatrix
                jp ove_cbm
om_4:           ld (SPTR),de
                ret

; walkActorToActor (v4), dist = $FF: _scalex * _width / 255 del que anda (IY) mas la mitad de lo mismo del otro (IX) (divisiones enteras) -> HL
ove_wtadist:    ld a,(iy+A_SCX)
                ld c,(iy+A_WIDTH)
                call ow_sd
                push hl
                ld a,(ix+A_SCX)
                ld c,(ix+A_WIDTH)
                call ow_sd
                srl h
                rr l
                pop de
                add hl,de
                ret
; ow_sd: HL = (A * C) / 255
ow_sd:          ld hl,0
                ld d,0
                ld e,c
                ld b,8
ow_l:           add hl,hl
                rla
                jr nc,ow_n
                add hl,de
ow_n:           djnz ow_l
                ld e,h                  ; n / 255 = (n + (n >> 8) + 1) >> 8
                ld d,0
                add hl,de
                inc hl
                ld l,h
                ld h,0
                ret

; ---------------------------------------------------------------- getScaleFromSlot y getScale
; slot_scale: A = ranura (1-20), el actor IX -> HL = escala (1-255). E_RANGE si la ranura no existe o x1 = x2 e y1 = y2
ove_slotsc:     push iy
                ld a,c
                call slot_scale
                pop iy
                ret
slot_scale:     cp 21
                jp nc,err_range
                dec a
                ld l,a
                ld h,0
                add hl,hl
                ld d,h
                ld e,l
                add hl,hl
                add hl,hl
                add hl,de               ; 10 * (ranura - 1)
                ld de,SCSLOT
                add hl,de
                push hl
                pop iy
                ld l,(iy+2)             ; y1 == y2 ?
                ld h,(iy+3)
                ld e,(iy+6)
                ld d,(iy+7)
                or a
                sbc hl,de
                ld hl,0
                ld (SLAY),hl             ; scale_y = 0
                jr z,ss_y0
                ld l,(ix+A_Y)           ; y < 0: 0
                ld h,(ix+A_Y+1)
                bit 7,h
                jr z,ss_y1
                ld hl,0
ss_y1:          ld e,(iy+2)
                ld d,(iy+3)
                or a
                sbc hl,de               ; y - y1
                ex de,hl
                ld l,(iy+6)
                ld h,(iy+7)
                ld c,(iy+2)
                ld b,(iy+3)
                or a
                sbc hl,bc
                ld b,h
                ld c,l                  ; BC = y2 - y1
                call ss_ds              ; HL = s2 - s1
                call mul_div16
                ld e,(iy+8)
                ld d,0
                add hl,de               ; + s1
                ld (SLAY),hl
                jr ss_x
ss_y0:          ld l,(iy+0)             ; y1 == y2: si x1 == x2 tambien es un error
                ld h,(iy+1)
                ld e,(iy+4)
                ld d,(iy+5)
                or a
                sbc hl,de
                jp z,err_range
ss_x:           ld l,(iy+0)             ; x1 == x2 ?
                ld h,(iy+1)
                ld e,(iy+4)
                ld d,(iy+5)
                or a
                sbc hl,de
                jr nz,ss_xd
                ld hl,(SLAY)             ; scale = scale_y
                jr ss_cl
ss_xd:          ld c,(iy+0)
                ld b,(iy+1)
                ld l,(ix+A_X)
                ld h,(ix+A_X+1)
                or a
                sbc hl,bc               ; x - x1
                ex de,hl                ; DE = x - x1
                ld l,(iy+4)
                ld h,(iy+5)
                or a
                sbc hl,bc
                ld b,h
                ld c,l                  ; BC = x2 - x1
                call ss_ds
                call mul_div16
                ld e,(iy+8)
                ld d,0
                add hl,de               ; scale_x
                ld a,(iy+2)             ; y1 == y2: scale = scale_x
                cp (iy+6)
                jr nz,ss_av
                ld a,(iy+3)
                cp (iy+7)
                jr z,ss_cl
ss_av:          ld de,(SLAY)             ; cdiv(scale_x + scale_y, 2)
                add hl,de
                bit 7,h
                jr z,ss_h
                ex de,hl                ; negativo: se trunca hacia cero
                ld hl,0
                or a
                sbc hl,de
                sra h
                rr l
                ex de,hl
                ld hl,0
                or a
                sbc hl,de
                jr ss_cl
ss_h:           sra h
                rr l
ss_cl:          bit 7,h                 ; max(1, min(255, escala))
                jr nz,ss_1
                ld a,h
                or a
                jr nz,ss_255
                ld a,l
                or a
                ret nz
ss_1:           ld hl,1
                ret
ss_255:         ld hl,255
                ret
; ss_ds: HL = s2 - s1 (bytes de la ranura IY, con signo)
ss_ds:          ld l,(iy+9)
                ld h,0
                ld a,l
                sub (iy+8)
                ld l,a
                ld a,0
                sbc a,0
                ld h,a
                ret

; mul_div16: HL = cdiv(HL * DE, BC) con las tres palabras con signo y el producto en 32 bits (el de C); BC != 0 (copia de la de walk4.asm, overlay D)
mul_div16:      push bc
                call sx32_n1
                ex de,hl
                call sx32_n2
                call mul32
                ld hl,(NR)
                ld (N1),hl
                ld hl,(NR+2)
                ld (N1+2),hl
                pop hl
                call sx32_n2
                call div32s
                ld hl,(NR)
                ret

                include "cbm.asm"

; ove_prot: cada fotograma (ml_nv), la proteccion anticopia de Monkey EGA (Dial-A-Pirate, sala 90, script 152) con la opcion del perfil de saltarla (PROTON):
; en la sala 90, pasados 30 fotogramas y cuando Var[105] vale -1 (el script espera una tecla) se le da el siguiente de los 4 digitos del codigo (Var[266]), de
; izquierda a derecha (vmmodel3.protection_hook). Fuera de la sala 90 (o sin la opcion) se reinicia
ove_prot:       ld a,(CURROOM)
                cp 90
                jr nz,op_rst
                ld a,(PROTON)
                or a
                jr z,op_rst
                ld a,(MKIN)
                inc a
                jr nz,op_c
                dec a                   ; satura en 255
op_c:           ld (MKIN),a
                cp 31
                ret c                   ; (hasta 30 fotogramas nada)
                ld hl,(VARS+210)        ; Var[105] == -1 ?
                inc hl
                ld a,h
                or l
                ret nz
                ld hl,(EXT+20)          ; Var[266] != 0 ?
                ld a,h
                or l
                ret z
                ld a,(MKDG)
                cp 4
                ret nc
                add a,a
                ld c,a
                ld b,0
                ld hl,op_t1
                add hl,bc
                ld e,(hl)
                inc hl
                ld d,(hl)               ; DE = 10 ^ (4 - k)
                ld hl,(EXT+20)
op_m:           or a                    ; HL = Var[266] mod DE
                sbc hl,de
                jr nc,op_m
                add hl,de
                push hl
                ld hl,op_t2
                add hl,bc
                ld e,(hl)
                inc hl
                ld d,(hl)               ; DE = 10 ^ (3 - k)
                pop hl
                ld c,0
op_d:           or a
                sbc hl,de
                jr c,op_e
                inc c
                jr op_d
op_e:           ld b,0                  ; el digito: (Var[266] / 10 ^ (3 - k)) mod 10
                ld (VARS+210),bc
                ld hl,MKDG
                inc (hl)
                ret
op_rst:         xor a
                ld (MKIN),a
                ld (MKDG),a
                ret
op_t1:          defw 10000,1000,100,10
op_t2:          defw 1000,100,10,1

ove_setsc:      ld (ix+A_SCX),c
                ld (ix+A_SCY),c
                set 0,(ix+A_FLAGS)      ; needRedraw
                ret

ove_initact:    xor a                   ; initActor(0) (el cuerpo de ao_k8 de B)
                ld (ix+A_ELEV),a
                ld (ix+A_ELEV+1),a
                ld (ix+A_LVX),a
                ld (ix+A_LVX+1),a
                ld (ix+A_LVY),a
                ld (ix+A_LVY+1),a
                ld (ix+A_SND0),a
                ld (ix+A_IGNB),a
                ld (ix+A_ANSPD),a
                ld (ix+A_MOVING),a
                ld a,(ix+A_FLAGS)       ; ignoreTurns y (10k-3) forceClip y el espejo de la clase 20 (las clases se borran abajo)
                and $E3
                ld (ix+A_FLAGS),a
                ld (ix+A_WIDTH),24
                ld (ix+A_TALKC),15
                ld a,(ix+A_FACING)
                ld (ix+A_TFACE),a
                ld a,(ix+A_FACING+1)
                ld (ix+A_TFACE+1),a
                ld (ix+A_INIT),1
                ld (ix+A_WALK),2
                ld (ix+A_STAND),3
                ld (ix+A_TSTART),4
                ld (ix+A_TSTOP),5
                ld (ix+A_SPEEDX),8
                ld (ix+A_SPEEDY),2
                ld a,(SC+0)             ; classes[actor] = 0
                ld l,a
                ld h,0
                ld c,a
                ld b,h
                add hl,hl
                add hl,bc
                ld bc,WINDOW
                add hl,bc
                call cls_open
                xor a
                ld (hl),a
                inc hl
                ld (hl),a
                inc hl
                ld (hl),a
                call cls_close
                ld a,255                ; v4: _boxscale = _scaley = _scalex = 0xFF
                ld (ix+A_SCX),a
                ld (ix+A_SCY),a
                ret

; OVE_SETPAL (+51): actorOps 11 de v4. Actor::setPalette(i, j) cambia el color del indice i del traje; los datos del traje (costume4b.py) llevan ya los colores de su
; paleta de 16 (pal16: identidad con el 0 y k intercambiados, palk.bin), asi que la entrada de ACTPAL se busca por el color que el indice tiene en el traje: i = 0 -> k,
; i = k -> 0, el resto igual (pal16 es inyectiva en los indices que se dibujan, 1..15). Lo demas es ovc_setpal (ovcpal.asm, que en V4 solo llega hasta aqui)
ove_setpal:     call rd_vb1
                push bc
                call rd_vb2
                pop hl                  ; HL = i, C = j
                ld a,h
                or a
                jp nz,err_range
                ld a,l
                cp 32
                jp nc,err_range
                set 0,(ix+A_FLAGS)      ; _needRedraw
                cp 16
                ret nc
                push de                 ; el script
                ld b,a                  ; B = i
                ld a,(ix+A_COST+1)
                or a
                ld a,(ix+A_COST)
                jr nz,esp_k0
                cp 128
                jr c,esp_k
esp_k0:         xor a                   ; sin traje (o mas alla de la tabla): paleta identidad
esp_k:          ld e,a
                ld d,0
                ld hl,palk
                add hl,de
                ld e,(hl)               ; E = k
                ld a,b
                or a
                jr nz,esp_nz
                ld b,e                  ; i = 0 -> k
                jr esp_go
esp_nz:         cp e
                jr nz,esp_go
                ld b,0                  ; i = k -> 0
esp_go:         ld a,b
                xor c
                and 15
                ld c,a                  ; C = (j xor e) & 15 (e = la entrada: el nibble guarda P[e] xor e)
                push bc
                push ix
                pop hl
                ld de,-ACTORS
                add hl,de
                ld b,3
esp_sh:         srl h
                rr l
                djnz esp_sh
                ld de,ACTPAL
                add hl,de               ; HL = ACTPAL + 8 * actor
                pop bc
                ld e,b                  ; E = entrada
                ld a,$F0                ; entrada par: el nibble bajo (se conserva el alto)
                bit 0,e
                jr z,esp_ev
                ld a,c                  ; impar: el nibble alto
                rlca
                rlca
                rlca
                rlca
                ld c,a
                ld a,$0F
esp_ev:         srl e
                ld d,0
                add hl,de
                and (hl)
                or c
                ld (hl),a
                pop de
                IF PROGRAM
                ld hl,(aq_stamp)        ; la cache de firmas no mira la paleta: el fotograma siguiente se vuelven a escribir todos los actores
                inc hl
                ld (aq_stamp),hl
                ENDIF
                ret
palk:           incbin "palk.bin"       ; V4/TOOLS/gen_palk.py: el k de la paleta de cada traje (128 B)
                include "ui4w.asm"
                include "ui4v.asm"
                IF PROGRAM
                include "ovd_ui.asm"
                include "ui4.asm"
                include "ui4m.asm"
                ELSE
ovd_uitext:
ovd_uibox:      ret
ove_uiredraw:   ret
ove_msg:
ove_msgclr:
ove_msgtick:    ret
                ENDIF
ove_code_end:
                IF $ > $1E00
                defb EL_OVERLAY_E_PASA_DE_1E00
                ENDIF
                ENDIF
