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
og_dlgx:        xor a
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
