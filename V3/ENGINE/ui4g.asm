; ui4g.asm - partes de la interfaz de Monkey (ui4.asm) que no caben en el overlay E: se incluye desde ovlg.asm (overlay G) y se llama con call_ovg
; (OVG_VTOP desde ui4.asm y find_verb, OVG_UENL desde ui4.asm). call_ovg conserva DE, BC e IX; los flags y A no valen a la vuelta

; vtop: DE = la linea de arriba (V_TOP) del verbo IX. V4: el inventario de Monkey (verbos 101-106, en 152, 160 ... 192) va en filas de 7 lineas desde la 149
; (149, 156 ... 184): la pantalla acaba en la 191 y la sexta casilla no se veia (sala 32, decision del usuario 2026-12-07). Lo usan el dibujo y el clic (find_verb, por OVG_VTOP)
; Las flechas del inventario (107 en 153 y 108 en 176) son de 3 filas de 2 letras (FE 01 entre filas): la de abajo acabaria en la 199 y va en la 168 (decision del usuario
; 2026-12-07). VTH = las lineas que se pueden pulsar del verbo (24 en las flechas, 8 los demas)
og_vtop:        ld e,(ix+V_TOP)
                ld d,(ix+V_TOP+1)
                ld a,8
                ld (VTH),a              ; lineas que se pueden pulsar (find_verb)
                ld a,(ix+V_ID)
                cp 109                  ; las flechas de las respuestas de un dialogo (109 en la 145, 110 en la 172): tambien 3 filas, se pulsan en las 24 lineas (sin mover)
                jr z,vt_ar
                cp 110
                jr z,vt_ar
                cp 107
                jr z,vt_ar
                cp 108
                jr nz,vt_i
                ld a,e                  ; la flecha de abajo, 8 lineas mas arriba: 168-191 (la de arriba se queda en 153: no pisa la frase)
                sub 8
                ld e,a
vt_ar:          ld a,24                 ; las flechas son de 3 filas (FE 01 en el nombre)
                ld (VTH),a
                ret
vt_i:           sub 101
                cp 6
                ret nc
                ld a,d
                or a
                ret nz
                ld a,e
                sub 152
                ret c
                rrca
                rrca
                rrca
                and $1F                 ; k = (top - 152) / 8
                cpl
                sub 2                   ; -k - 3
                add a,e
                ld e,a
                ret

; salto de linea: x a la del principio, la fila 8 lineas mas abajo. E = 1 si ya no se ve (call_ovg no conserva los flags)
og_uenl:          ld hl,(ue_sg)
                ld (ue_x),hl
                ld hl,(ue_rb)
                ld de,256
                add hl,de
                ld (ue_rb),hl
                ld hl,ue_w
                inc (hl)
                ld a,(ue_y)
                add a,8
                ld (ue_y),a
                ld c,a
                ld e,1
                ld a,192
                sub c
                ret c
                ret z
                dec e
                cp 8
                jr c,nl_r
                ld a,8
nl_r:           ld (ue_rows),a
                ld a,(hv_lay)           ; COMPLETA: tambien el recuadro negro de la fila nueva, con las columnas de la primera
                or a
                ret z
                push de
                ld a,(ue_k)             ; su registro: UIREC + 5 * ranura; el byte derecho en +1 (bits 0-4)
                ld e,a
                ld d,0
                ld hl,UIREC+1
                add hl,de
                add hl,de
                add hl,de
                add hl,de
                add hl,de
                ld a,(hl)
                and 31
                ld c,a
                ld de,(ue_sg)
                call og_vbox
                pop de
                ret

; evh_verb (scumm.asm): UIEV = cuenta de los verbOps desde el ultimo dibujo y sus ids (hasta 6; 255 = repintar todo). El id es EVARGS. Conserva todo menos A, HL y DE
og_verbev:      ld hl,UIEV
                ld a,(hl)
                cp 6
                jr nc,ogv_o
                inc (hl)
                ld e,a
                ld d,0
                add hl,de
                inc hl
                ld a,(EVARGS)
                ld (hl),a
                ret
ogv_o:          ld (hl),255
                ret

; (2026-12-09) EV_OBJSTATE (EVARGS = objeto): si el objeto ya no se dibuja, los textos de la capa (txtlayer.asm) que empiezan dentro de su rectangulo se borran: ScummVM los pisa
; al repintar la zona (el cartel de los perros de Monkey, sala 36: un objeto blanco con los textos encima; el objeto se iba y las letras se quedaban). Sus columnas quedan sucias.
; Escribe en ov_tx / ov_ty / ov_tl (variables del texto que se anade: no corren a la vez)
og_objst:       ld bc,(EVARGS)
                call obj_index
                ret nz                  ; no esta en la sala
                dec a
                cp 84
                ret nc
                ld e,a
                push de
                call obj_drawn
                pop de
                ret c                   ; sigue dibujandose
                ld l,e
                ld h,0
                ld d,h
                add hl,hl
                add hl,de
                add hl,hl               ; 6 * objeto
                ld de,HR_OBJREC
                add hl,de
                ld e,(hl)
                inc hl
                ld d,(hl)
                inc hl
                ld a,d
                and e
                inc a
                ret z                   ; sin imagen
                ld c,(hl)               ; primera columna
                inc hl
                ld a,(hl)
                add a,HR_TOP            ; primera linea de la capa
                jr nc,ogo_t
                ld a,255
ogo_t:          ld (ov_ty),a
                inc hl
                ld a,c
                add a,(hl)              ; columna siguiente a la ultima
                jr nc,ogo_c
                ld a,255
ogo_c:          ld (ov_tx+1),a
                ld a,c
                ld (ov_tx),a
                inc hl
                ld a,(ov_ty)
                add a,(hl)              ; linea siguiente a la ultima
                jr nc,ogo_b
                ld a,255
ogo_b:          ld (ov_tl),a
                ld ix,OV_TXT
                ld b,OV_NT
ogo_l:          ld a,(ix+OVT_LEN)
                or a
                jr z,ogo_n
                ld l,(ix+OVT_X)
                ld h,(ix+OVT_X+1)
                srl h
                rr l
                srl h
                rr l
                srl h
                rr l
                ld a,h
                or a
                jr nz,ogo_n
                ld a,l                  ; columna del texto
                ld hl,ov_tx
                cp (hl)
                jr c,ogo_n
                inc hl
                cp (hl)
                jr nc,ogo_n
                ld a,(ix+OVT_Y)
                ld hl,ov_tl
                cp (hl)
                jr nc,ogo_n
                add a,8
                ld hl,ov_ty
                cp (hl)
                jr c,ogo_n
                jr z,ogo_n              ; acaba antes de la primera linea del objeto
                ld a,(ix+OVT_LEN)       ; borrado: queda como fantasma y sus columnas, sucias
                ld (ix+OVT_GH),a
                ld (ix+OVT_LEN),0
                push bc
                call ov_ghfull
                pop bc
ogo_n:          ld de,OVT_SZ
                add ix,de
                djnz ogo_l
                ret

; DE = x de SCUMM del texto del verbo IX -> DE = x de pantalla. Respuestas de un dialogo (120-128): x - pan_px; y ue_cl = 1 (ue_char no dibuja letras a la izquierda de la 16: el texto
; no pisa las flechas 109/110) solo si hay una flecha puesta (curmode 1): con 6 respuestas o menos no hay flechas y el texto se desplaza entero. Los demas: x sin tocar y ue_cl = 0
; en la COMPLETA (salas de 200 lineas) el verbo va sobre la imagen: antes de las letras se deja su recuadro en negro (2026-12-12, los creditos de la sala 89)
og_dlgx:        call og_dlgx0           ; DE = x de pantalla
                ld a,(hv_lay)
                or a
                ret z
                ld hl,(ue_w)            ; el byte derecho: (x + anchura - 1) >> 3, como ue_verb
                add hl,de
                dec hl
                bit 7,h
                ret nz                  ; termina a la izquierda de la pantalla
                ld a,h
                or a
                ld a,31
                jr nz,ogb_x
                ld a,l
                rrca
                rrca
                rrca
                and 31
ogb_x:          ld c,a                  ; C = byte derecho, DE = x
; C = byte derecho, DE = x de la izquierda: a negro (tinta la del verbo) las ue_rows lineas desde ue_rb. Conserva DE, IX, IY
og_vbox:        bit 7,d
                ld a,0
                jr nz,ogb_l
                ld a,d
                or a
                ret nz                  ; empieza a la derecha de la pantalla
                ld a,e
                rrca
                rrca
                rrca
                and 31
ogb_l:          ld b,a                  ; B = byte izquierdo
                ld a,(ue_cl)
                or a
                jr z,ogb_n
                ld a,b
                cp 2                    ; las respuestas no pisan las flechas (x 0-15)
                jr nc,ogb_n
                ld b,2
ogb_n:          ld a,c
                sub b
                ret c
                inc a
                ld c,a                  ; C = bytes por linea
                push de
                ld hl,(ue_rb)
                ld e,b
                ld d,0
                add hl,de
                ld a,(ue_rows)
                ld e,a                  ; E = lineas
ogb_r:          push hl
                ld b,c
ogb_b:          ld (hl),0
                inc hl
                djnz ogb_b
                pop hl
                push hl
                ld a,h
                add a,$20               ; los atributos
                ld h,a
                ld a,(ue_att)
                ld b,c
ogb_a:          ld (hl),a
                inc hl
                djnz ogb_a
                pop hl
                ld a,l
                add a,32
                ld l,a
                jr nc,ogb_c
                inc h
ogb_c:          dec e
                jr nz,ogb_r
                pop de
                ret

og_dlgx0:       xor a
                ld (ue_cl),a
                ld a,(ix+V_ID)
                sub 120
                cp 9
                ret nc
                push bc
                push de
                ld hl,VERBS
                ld de,VSZ
                ld b,NVERB
dl_s:           ld a,(hl)
                cp 109
                jr z,dl_f
                cp 110
                jr nz,dl_n
dl_f:           push hl
                inc hl
                inc hl
                inc hl
                inc hl
                inc hl
                ld a,(hl)               ; V_MODE
                pop hl
                dec a
                jr nz,dl_n
                inc a
                ld (ue_cl),a            ; hay una flecha puesta
                jr dl_e
dl_n:           add hl,de
                djnz dl_s
dl_e:           pop de
                pop bc
                ld hl,(pan_px)
                ex de,hl
                or a
                sbc hl,de
                ex de,hl
                ret

; og_mousey (en in_vars, tras copiar MOUSEY a VAR_MOUSE_Y): el script 23 (hover) saca el objeto del inventario de (VAR_MOUSE_Y - 152) / 8 (filas de 8 lineas desde la 152, las del juego
; original), pero aqui se dibuja y se pulsa en filas de 7 desde la 149 (og_vtop): el nombre que se veia al pasar el raton no era el del clic. Si el raton esta sobre la columna del
; inventario (x >= 176) en una de las 6 filas (y 149-190) y no hay respuestas de dialogo (verbos 120-128, que usan VAR_MOUSE_Y a su manera), VAR_MOUSE_Y pasa a ser la mitad de la
; fila k = (y - 149) / 7 del script: 156 + 8 * k
og_mousey:      ld a,(DBG_VERB)         ; depuracion: nombre convertido de un verbo (og_dbgv)
                or a
                call nz,og_dbgv
                ld a,(ui_dlg)
                or a
                ret nz
                ld hl,(MOUSEX)
                ld a,h
                or a
                ret nz
                ld a,l
                cp 176
                ret c
                ld hl,(MOUSEY)
                ld a,h
                or a
                ret nz
                ld a,l
                sub 149
                ret c
                cp 42
                ret nc
                ld c,0
om_k:           sub 7
                jr c,om_e
                inc c
                jr om_k
om_e:           ld a,c
                add a,a
                add a,a
                add a,a
                add a,156
                ld l,a
                ld h,0
                ld (VAR_MOUSE_Y),hl
                ret

; og_skipdraw (b_drawObject, ovc5.asm): Monkey, sala 15 (la presa): el script local 202 dibuja sin parar los fotogramas del agua del rio (objetos 195-231: los scripts locales 201 y 202) y el resto del juego iba muy lento;
; sin esos dibujos queda la imagen fija de la sala (peticion del usuario, 2026-12-11). Entrada: SC+0 = el objeto (palabra). Salida: BC = el objeto, o 0 si no hay que dibujarlo (no esta en la sala)
og_skipdraw:    ld bc,(SC+0)
                ld a,(CURROOM)
                cp 15
                ret nz
                ld a,b
                or a
                ret nz
                ld a,c
                sub 195
                cp 37
                ret nc
                ld bc,0
                ret

; og_dbgv: A = id de un verbo (DBG_VERB, lo escribe el depurador del emulador; 100 es la frase) -> su nombre convertido (los codigos $FF incluidos) en UIBUF y los bytes en DBG_VLEN
; (255 si no hay ese verbo); DBG_VERB vuelve a 0. Es lo que dibuja ui4.asm: la frase 'Use X with Y' ya compuesta. Los mensajes del juego estan en MSGBUF (hasta MSGEND)
og_dbgv:        ld c,a
                xor a
                ld (DBG_VERB),a
                ld a,255
                ld (DBG_VLEN),a
                ld ix,VERBS+VSZ
                ld de,VSZ
                ld b,NVERB-1
dv_l:           ld a,(ix+V_ID)
                cp c
                jr nz,dv_n
                ld a,(ix+V_SAVE)
                or a
                jr z,dv_f               ; (las copias de saveRestoreVerbs, con V_SAVE <> 0, no valen)
dv_n:           add ix,de
                djnz dv_l
                ret
dv_f:           ld a,(ix+V_NPG)
                or a
                ret z                   ; sin nombre
                ld a,(WINPG)            ; ovb_vname deja la ventana de datos en la pagina del nombre: se guarda y se devuelve
                push af
                ld hl,OVB_VNAME
                call call_ovb           ; UIBUF, HL = bytes
                ld a,l
                ld (DBG_VLEN),a
                pop af
                jp map_phys

; =====================================================================
;  La COMPLETA (hv_lay = 1: salas de 200 lineas, como la 86 de Monkey con la cabeza del navegante): no hay zona de interfaz abajo, pero un dialogo pone sus respuestas
;  (verbos 120-128 y las flechas 109 / 110) en la y de SCUMM 161-199 de la sala. Se dibujan igual que en la CLASICA (ui4.asm: la fuente del juego directamente en el
;  bitmap, tinta sobre papel negro) en la linea de pantalla y - ue_yoff - MAINTOP (la misma cuenta que in_conv al revés: el clic cae en la respuesta que se ve).
;  Como la sala se recompone debajo (hr_makecol), cada respuesta lleva sus franjas (TXL, como los mensajes: la columna compuesta conserva lo que hay en pantalla en
;  esas lineas y los sprites no la tapan); si la ventana o la camara cambian se borran y se dibujan de nuevo, y al borrarlas sus columnas quedan sucias (ov_mark:
;  la sala se recompone debajo en vez de dejar un agujero negro).
; =====================================================================
mm_hc           equ UIV+63              ; ui4m.asm: hv_cam (byte bajo) con el que se dibujo el mensaje

; DE = V_TOP del verbo IX -> DE = su linea de pantalla (en la CLASICA es la misma)
og_vline:       call og_vtop
                ld a,(hv_lay)
                or a
                ret z
                push de
                ld hl,(MAINTOP)
                ld a,(ue_yoff)
                ld e,a
                ld d,0
                add hl,de               ; HL = ue_yoff + MAINTOP (la y de SCUMM que cae en la linea 0: la cuenta de in_conv al reves)
                pop de
                ex de,hl
                or a
                sbc hl,de               ; top - eso
                ex de,hl
                ret

; ue_want, la parte de la posicion: IX = verbo -> HL = su linea de pantalla si se dibuja, 0 si no. CLASICA: 144-191. COMPLETA: solo las respuestas de un dialogo y sus
; flechas, en las lineas 16-191
og_uewant:      ld a,(hv_lay)
                or a
                jr z,uw_cl
                ld a,(ix+V_ID)
                cp 109
                jr z,uw_ok
                cp 110
                jr z,uw_ok
                sub 120
                cp 9
                jr nc,uw_no
uw_ok:          call og_vline
                ld a,d
                or a
                jr nz,uw_no
                ld a,e
                jr uw_hi
uw_cl:          call og_vtop
                ld a,d
                or a
                jr nz,uw_no
                ld a,e
                cp 144
                jr c,uw_no
uw_hi:          cp 192
                jr nc,uw_no
                ld l,a
                ld h,0
                ret
uw_no:          ld hl,0
                ret

; IY = registro de la ranura -> C = primera columna de la sala del rectangulo dibujado, B = la ultima (255 como mucho)
og_cols:        ld a,(hv_cam)
                ld e,a
                ld a,(iy+0)
                add a,e
                jr nc,ocl_1
                ld a,255
ocl_1:           ld c,a
                ld a,(iy+1)
                and $1F
                add a,e
                jr nc,ocl_2
                ld a,255
ocl_2:           ld b,a
                ret

; IY = registro -> A = las filas del verbo (1 + las de mas de los bits 6-7 del byte derecho)
og_rows:        ld a,(iy+1)
                rlca
                rlca
                and 3
                inc a
                ret

; IY = registro (recien dibujado): una franja (TXL) por fila, como tx_add (ui4m.asm)
og_uestrip:     ld a,(iy+2)
                or a
                ret z
                call og_cols
                call og_rows
                ld d,a                  ; D = filas, E = la linea de la fila
                ld e,(iy+2)
ust_row:         ld a,(TXL+1)
                cp TXL_MAX
                ret nc                  ; no cabe: esa fila queda debajo de los sprites
                add a,a
                add a,a
                ld hl,TXL+2
                add a,l
                ld l,a
                ld (hl),c
                inc hl
                ld (hl),b
                inc hl
                ld (hl),e
                inc hl
                ld a,192
                sub e
                cp 9
                jr c,ust_l
                ld a,8
ust_l:           ld (hl),a
                ld hl,TXL+1
                inc (hl)
                dec hl
                inc (hl)                ; generacion
                ld hl,ue_sd
                inc (hl)
                ld a,e
                add a,8
                ld e,a
                dec d
                jr nz,ust_row
                ret

; IY = registro: quita sus franjas (las de cada fila: columnas, linea)
og_strdel:      ld a,(ue_sd)
                or a
                ret z
                call og_cols
                call og_rows
                ld d,a
                ld e,(iy+2)
sd_row:         push de
                ld a,(TXL+1)
                or a
                jr z,sd_nx
                ld d,a                  ; D = entradas que quedan por mirar
                ld hl,TXL+2
sd_f:           ld a,(hl)
                cp c
                jr nz,sd_m0
                inc hl
                ld a,(hl)
                cp b
                jr nz,sd_m1
                inc hl
                ld a,(hl)
                cp e
                jr nz,sd_m2
                dec hl
                dec hl                  ; HL = el principio de la entrada: las que van detras suben
                push bc
                ld a,d
                dec a
                add a,a
                add a,a
                ld b,0
                ld c,a
                ld d,h
                ld e,l
                inc hl
                inc hl
                inc hl
                inc hl
                or a
                jr z,sd_nm
                ldir
sd_nm:          ld hl,TXL+1
                dec (hl)
                dec hl
                inc (hl)
                ld hl,ue_sd
                dec (hl)
                pop bc
                jr sd_nx
sd_m0:          inc hl
sd_m1:          inc hl
sd_m2:          inc hl
                inc hl
                dec d
                jr nz,sd_f
sd_nx:          pop de
                ld a,e
                add a,8
                ld e,a
                dec d
                jr nz,sd_row
                ret

; ue_erase (ui4.asm lo tenia): IY = registro de la ranura: borra su rectangulo (bitmap y atributos), lo apunta en la lista de borrados (ue_er) y lo da por no dibujado
; (y = 0). En la COMPLETA tambien quita sus franjas y marca sus columnas y lineas como sucias (la sala se recompone debajo)
og_ueerase:     ld a,(iy+2)
                or a
                ret z
                ld a,(hv_lay)
                or a
                call nz,og_cplerase
                ld a,(ue_ne)
                cp 6
                jr nc,xe_ov
                ld e,a                  ; ue_er + 3 * n
                add a,a
                add a,e
                ld l,a
                ld h,0
                ld de,ue_er
                add hl,de
                ld a,(iy+0)
                ld (hl),a
                inc hl
                ld a,(iy+1)
                and $1F                 ; (bits 6-7: filas de mas, ue_verb)
                ld (hl),a
                inc hl
                ld a,(iy+2)
                ld (hl),a
                ld hl,ue_ne
                inc (hl)
                jr xe_go
xe_ov:          ld a,7
                ld (ue_ne),a
xe_go:          ld a,(iy+1)             ; lineas: 8 por fila (bits 6-7 de x1: filas de mas, FE 01), como mucho 192 - y
                rlca
                rlca
                and 3
                inc a
                add a,a
                add a,a
                add a,a
                ld b,a
                ld a,(iy+2)
                ld c,a
                ld a,192
                sub c
                cp b
                jr nc,xe_r
                ld b,a
xe_r:
                ld l,c                  ; HR_BM + 32 * y + x0
                ld h,0
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                ld de,HR_BM
                add hl,de
                ld e,(iy+0)
                ld d,0
                add hl,de
                ld a,(iy+1)             ; C = bytes
                and $1F
                sub (iy+0)
                inc a
                ld c,a
                xor a
xe_l:           push bc
                push hl
                ld b,c
xe_b:           ld (hl),a
                inc hl
                djnz xe_b
                pop hl
                push hl
                ld de,$2000             ; los atributos
                add hl,de
                ld b,c
xe_a:           ld (hl),a
                inc hl
                djnz xe_a
                pop hl
                ld de,32
                add hl,de
                pop bc
                djnz xe_l
                xor a
                ld (iy+2),a             ; ya no esta dibujado
                ld a,(hv_lay)
                or a
                ret z
                push ix                 ; COMPLETA: la imagen de debajo se recompone YA. Si se dejaba para el hr_objupd del fotograma, pisaba las letras recien
                push iy                 ; redibujadas (al pasar el raton por una respuesta de los creditos, sala 89: 2026-12-12)
                call hr_objupd
                pop iy
                pop ix
                ret

; COMPLETA, IY = registro dibujado: sus franjas se quitan y su rectangulo (columnas de la sala, lineas de la capa = linea de pantalla + hv_ytop) queda sucio
og_cplerase:    call og_strdel
                call og_cols            ; C = primera, B = ultima
                ld a,(hv_ytop)
                ld l,a
                ld a,(iy+2)
                add a,l
                ld d,a                  ; D = primera linea
                call og_rows
                add a,a
                add a,a
                add a,a
                add a,(iy+2)            ; y + alto
                cp 193
                jr c,ce_y
                ld a,192
ce_y:           add a,l
                ld e,a                  ; E = la siguiente a la ultima
                ld a,c
                jp ov_mark              ; A = primera columna, B = ultima, D = primera linea, E = la siguiente a la ultima

; borra todo lo dibujado: en la COMPLETA el rectangulo de cada ranura (y UIREC a cero); en cualquier layout las franjas de las respuestas que queden (la sala nueva o la
; CLASICA no deben conservar lineas de la pantalla): se vacian y el mensaje que hubiera se dibuja de nuevo (mm_hc distinto: ove_msgtick), que vuelve a poner las suyas
og_ueall:       ld a,(hv_lay)
                or a
                jr z,ua_s
                push iy
                ld iy,UIREC
                ld b,NVERB
ua_l:           push bc
                call og_ueerase
                pop bc
                ld de,5
                add iy,de
                djnz ua_l
                pop iy
                xor a
                ld hl,UIREC
                ld de,UIREC+1
                ld bc,5*NVERB-1
                ld (hl),a
                ldir
ua_s:           ld a,(ue_sd)
                or a
                ret z
                xor a
                ld (ue_sd),a
                ld (TXL+1),a
                ld hl,TXL
                inc (hl)
                ld a,(hv_cam)
                inc a
                ld (mm_hc),a
                ret

; una vez por fotograma en la COMPLETA (ove_msgtick): un mensaje que cambia de pagina vacia las franjas (tx_reset, que pone ue_rd): las de las respuestas se ponen de
; nuevo; si cambian la camara o la ventana vertical (hv_ytop) todo lo dibujado se borra y se dibuja otra vez (ui_dirty)
ue_vt           equ $9682               ; la hv_ytop con la que se dibujaron las respuestas (hueco libre entre TXL y OV_ZN)
og_cpltick:     ld a,(ue_rd)
                or a
                jr z,ct_c
                xor a
                ld (ue_rd),a
                ld (ue_sd),a            ; (tx_reset las quito todas)
                ld a,(hv_lay)
                or a
                jr z,ct_c               ; (en la CLASICA no hay franjas de respuestas)
                push iy
                ld iy,UIREC
                ld b,NVERB
ct_l:           push bc
                call og_uestrip
                pop bc
                ld de,5
                add iy,de
                djnz ct_l
                pop iy
ct_c:           ld a,(hv_ytop)          ; ue_yoff: la ventana vertical, o 8 - MAINTOP mientras hay respuestas de un dialogo en la COMPLETA (van ancladas abajo, como
                ld c,a                  ; si la sala estuviera movida del todo: la ultima, en la y 191-198, cabe en las 192 lineas de la pantalla)
                ld a,(hv_lay)
                or a
                jr z,ct_y
                ld a,(ui_dlg)
                or a
                jr z,ct_y
                ld a,8
                ld hl,(MAINTOP)
                sub l
                ld c,a
ct_y:           ld a,(ue_yoff)
                cp c
                ld a,c
                ld (ue_yoff),a
                jr nz,ct_ch             ; la ventana cambia (empieza o acaba un dialogo)
                ld a,(hv_ytop)          ; el cursor arriba o abajo del todo mueve la ventana vertical (vy_update) y la sala se dibuja entera: las respuestas, detras
                ld hl,ue_vt             ; (no se mueven: van ancladas abajo, ue_yoff no cambia)
                cp (hl)
                ld (hl),a
                jr nz,ct_ch
                ld a,(hv_cam)
                ld hl,ue_cam
                cp (hl)
                ret z
ct_ch:          ld a,(hv_cam)
                ld (ue_cam),a
                ld a,(ue_sd)
                or a
                ret z                   ; (nada que dibujar de nuevo)
                call og_ueall
                ld a,1
                ld (ui_dirty),a
                ret
