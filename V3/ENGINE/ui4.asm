; =====================================================================
;  ui4.asm - M3-5: la interfaz de Monkey (verbos, frase e inventario) dibujada como ScummVM (drawVerb, verbs.cpp): cada verbo en la (x, y) en pixeles
;  que le pone el script, con la fuente proporcional del juego (901.LFL, 1 bit por pixel, 8 lineas; font4.bin: V4/TOOLS/gen_font4.py), directamente en las
;  lineas 144-191 del bitmap (HR_BM) y sus atributos (HR_ATT). Sin columnas: el avance de cada letra es el de la fuente.
;  Solo se repintan los verbos que cambian: UIREC guarda de cada ranura el rectangulo dibujado (byte de la izquierda y de la derecha, linea) y una firma de su
;  registro; un verbo cuya firma cambia, o al que un verbOps (EV_VERB: UIEV) ha tocado, borra su rectangulo y se dibuja de nuevo, y tambien los vecinos que
;  comparten bytes con lo borrado. UIEV = 255: todo (la pantalla se ha borrado o la ventana se ha corrido).
;  La x de pantalla es la de SCUMM, salvo en las respuestas de un dialogo (verbos 120-128: siguen a la ventana movil, menos pan_px) y en lo centrado (la frase:
;  el centro de SCUMM es 160 y el de la pantalla 128, se corre 32). Incluido desde ovle.asm (solo el programa).
;  Atributos: la celda de 8 x 1 pixeles lleva la tinta del verbo (ega2chroma[color]) sobre papel negro; si dos verbos comparten una celda manda el ultimo.
; =====================================================================
                include "ui4vars.inc"   ; UEV y ue_* (las usa tambien ui4g.asm, overlay G)
; UIREC (5 B por ranura: x0, x1, y, firma) esta en el residente (scumm.asm, tras code_end) y UIEV (cuenta de verbos con verbOps y sus ids; 255 = todos) en los datos de encima de $8000

; vtop: DE = la linea de arriba del verbo IX (ui4g.asm, overlay G: aqui no cabe; el inventario en filas de 7 lineas y las flechas)
vtop:           ld hl,OVG_VTOP
                jp call_ovg

ove_uiredraw:   xor a
                ld (ui_dirty),a         ; hecho (el ui_redraw de Indy3 lo ponia a 0): sin esto se redibujaba en cada fotograma
                ld a,(hv_lay)
                or a
                ret nz                  ; la COMPLETA (salas de 200 lineas): no hay interfaz
                push ix
                push iy
                xor a
                ld (ui_dlg),a           ; (lo pone la pasada 1 si hay respuestas de un dialogo)
                ld (ue_ne),a
                ld hl,ue_chg
                ld de,ue_chg+1
                ld bc,6
                ld (hl),a
                ldir
                ld a,(UIEV)
                cp 255
                jr nz,xr_p1
                xor a                   ; todo: la zona entera a cero y ningun rectangulo dibujado
                ld hl,HR_BM+144*32
                ld de,HR_BM+144*32+1
                ld bc,48*32-1
                ld (hl),a
                ldir
                ld hl,HR_ATT+144*32
                ld de,HR_ATT+144*32+1
                ld bc,48*32-1
                ld (hl),a
                ldir
                ld hl,UIREC
                ld de,UIREC+1
                ld bc,5*NVERB-1
                ld (hl),a
                ldir
xr_p1:          ld ix,VERBS+VSZ         ; pasada 1: los que cambian borran su rectangulo
                ld iy,UIREC+5
                ld a,1
                ld (ue_k),a
                ld b,NVERB-1
xr_l1:          push bc
                call ue_pass1
                pop bc
                call ue_next
                djnz xr_l1
                ld ix,VERBS+VSZ         ; pasada 2: se dibujan los que cambian y los que tocan a un rectangulo borrado
                ld iy,UIREC+5
                ld a,1
                ld (ue_k),a
                ld b,NVERB-1
xr_l2:          push bc
                call ue_pass2
                pop bc
                call ue_next
                djnz xr_l2
                xor a
                ld (UIEV),a
                pop iy
                pop ix
                ret

ue_next:        ld de,VSZ
                add ix,de
                ld de,5
                add iy,de
                ld hl,ue_k
                inc (hl)
                ret

; IX = verbo -> NZ si hay que dibujarlo: de texto, visible y su linea cae en la zona de la interfaz (144-191)
ue_want:        ld a,(ix+V_ID)
                or a
                ret z
                ld a,(ix+V_SAVE)
                or a
                jr nz,xq_no
                ld a,(ix+V_MODE)
                or a
                ret z
                bit 1,(ix+V_FLG)
                jr nz,xq_no             ; un verbo de imagen
                call vtop               ; (el inventario en filas de 7 lineas)
                ex de,hl
                ld de,-144
                add hl,de
                jr nc,xq_no             ; por encima de la interfaz
                ld a,h
                or a
                jr nz,xq_no
                ld a,l
                cp 48
                jr nc,xq_no             ; por debajo
                or 1                    ; NZ
                ret
xq_no:          xor a
                ret

; IX = verbo -> HL = firma de su registro (rotar y xor de los 19 bytes)
ue_sig:         push ix
                pop de
                ld hl,0
                ld b,VSZ
xs_l:           add hl,hl               ; rotar a la izquierda
                jr nc,xs_n
                inc l
xs_n:           ld a,(de)
                inc de
                xor l
                ld l,a
                djnz xs_l
                ret

; IX = verbo -> NZ si un verbOps lo ha tocado desde el ultimo dibujo (su id esta en UIEV) o hay que repintarlo todo
ue_forced:      ld a,(UIEV)
                or a
                ret z                   ; ninguno: Z
                cp 255
                ret z                   ; todos: (255 es NZ)
                ld b,a
                ld hl,UIEV+1
                ld a,(ix+V_ID)
xf_l:           cp (hl)
                jr z,xf_y
                inc hl
                djnz xf_l
                xor a                   ; no esta: Z
                ret
xf_y:           or 1                    ; esta: NZ
                ret

; A = ranura (ue_k) -> A = mascara y HL = el byte de ue_chg
ue_bit:         ld a,(ue_k)
                ld e,a
                srl a
                srl a
                srl a
                ld l,a
                ld h,0
                ld bc,ue_chg
                add hl,bc
                ld a,e
                and 7
                ld b,a
                ld a,1
                ret z
xb_l:           add a,a
                djnz xb_l
                ret

ue_pass1:       call ue_want
                jr z,xp_nw
                ld a,(ix+V_ID)          ; respuestas de un dialogo (verbos 120-128): siguen a la ventana (cam_update, pan_update, in_conv)
                sub 120
                cp 9
                jr nc,xp_nd
                ld a,1
                ld (ui_dlg),a
xp_nd:          call ue_sig
                ld (ue_sg),hl
                ld a,(iy+3)
                cp l
                jr nz,xp_ch
                ld a,(iy+4)
                cp h
                jr nz,xp_ch
                call ue_forced
                ret z                   ; igual y nadie lo ha tocado: se queda
xp_ch:          call ue_erase           ; ha cambiado: borra lo que habia y se dibujara de nuevo
                call ue_bit
                or (hl)
                ld (hl),a
                ld hl,(ue_sg)
                ld (iy+3),l
                ld (iy+4),h
                ret
xp_nw:          ld a,(iy+2)             ; ya no se dibuja: borra lo que dejo
                or a
                ret z
                call ue_erase
                xor a
                ld (iy+3),a
                ld (iy+4),a
                ret

; IY = el registro de la ranura: borra su rectangulo (bitmap y atributos), lo apunta en la lista de borrados y lo da por no dibujado (y = 0)
ue_erase:       ld a,(iy+2)
                or a
                ret z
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
                ret

ue_pass2:       call ue_want
                ret z
                call ue_bit
                and (hl)
                jr nz,xp2_d             ; cambia
                ld a,(ue_ne)
                or a
                ret z                   ; no se ha borrado nada
                cp 7
                jr z,xp2_d              ; lista desbordada: se repinta todo lo que tenga texto
                ld b,a                  ; B = el numero de rectangulos borrados
                ld a,(iy+2)
                or a
                ret z                   ; (sin rectangulo: texto vacio)
                ld hl,ue_er
xp2_l:          ld a,(iy+1)
                and $1F                     ; ¿toca a lo borrado? (bytes que se pisan y menos de 8 lineas de distancia)
                cp (hl)
                jr c,xp2_n              ; x1 < x0 borrado
                inc hl
                ld a,(hl)
                cp (iy+0)
                jr c,xp2_m              ; x1 borrado < x0
                inc hl
                ld a,(iy+2)
                sub (hl)
                jr nc,xp2_p
                neg
xp2_p:          cp 8
                jr c,xp2_d              ; si: se dibuja
                inc hl
                djnz xp2_l
                ret
xp2_n:          inc hl
xp2_m:          inc hl
                inc hl
                djnz xp2_l
                ret
xp2_d:          jp ue_verb

; IX = verbo (ya sabemos que es de la interfaz), IY = su registro: lo dibuja y apunta su rectangulo (conserva IY)
ue_verb:        xor a
                ld (ue_w),a             ; (al acabar: los saltos de linea, FE 01)
                push iy
                call ue_vb2
                pop iy
                ld a,(ue_w)             ; las filas de mas, a los bits 6-7 del byte derecho (ue_erase borra 8 lineas por fila)
                rrca
                rrca
                or (iy+1)
                ld (iy+1),a
                ret
ue_vb2:         call vtop
                ld a,e
                sub 144
                ld c,a
                add a,144
                ld (ue_y),a
                ld c,a
                ld a,192                ; lineas que se ven: min(8, 192 - y)
                sub c
                cp 8
                jr c,xv_r
                ld a,8
xv_r:           ld (ue_rows),a
                ld l,c                  ; HR_BM + 32 * y
                ld h,0
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                ld de,HR_BM
                add hl,de
                ld (ue_rb),hl
                ld a,(ix+V_MODE)        ; la tinta: el color (curmode 2: el atenuado) en el codigo de Chroma
                cp 2
                ld a,(ix+V_COL)
                jr nz,xv_c
                ld a,(ix+V_DIM)
xv_c:           and 15
                ld e,a
                ld d,0
                ld hl,ega2chroma
                add hl,de
                ld a,(hl)
                ld (ue_att),a
                push ix
                ld hl,OVB_VNAME
                call call_ovb           ; UIBUF = el nombre, HL = bytes
                pop ix
                ld a,l
                or a
                ret z
                ld (ue_n),a
                ld b,a
                call ue_width           ; DE = su anchura
                ld (ue_w),de
                ld l,(ix+V_LEFT)        ; x de SCUMM
                ld h,(ix+V_LEFT+1)
                bit 0,(ix+V_FLG)
                jr z,xv_x
                ld bc,-32               ; centrado: el centro de la pantalla de SCUMM (160) es el 128 de la del ZX81
                add hl,bc
                srl d                   ; x - anchura / 2, no negativa (ScummEngine::drawString)
                rr e
                or a
                sbc hl,de
                jr nc,xv_x
                ld hl,0
xv_x:           ex de,hl                ; las respuestas de un dialogo (verbos 120-128) siguen a la ventana movil (x de SCUMM menos pan_px) y no pasan de la x 16 (ue_cl;
                ld hl,OVG_DLGX          ; las flechas 109/110 ocupan 0-15); el resto de la interfaz es fija: x de pantalla = x de SCUMM (ui4g.asm, overlay G: DE = x)
                call call_ovg
                ex de,hl
                ld (ue_x),hl
                ld (ue_sg),hl           ; (la x de cada fila: FE 01 vuelve a ella)
                ld de,(ue_w)            ; el rectangulo: bytes [x >> 3, (x + anchura - 1) >> 3] recortados a 0-31
                push hl
                add hl,de
                dec hl                  ; HL = x del ultimo pixel
                bit 7,h
                jr z,xv_e1
                pop hl                  ; termina a la izquierda de la pantalla: nada se ve
                jr xv_dr
xv_e1:          ld a,h
                or a
                jr z,xv_e2
                ld a,31
                jr xv_e3
xv_e2:          ld a,l
                srl a
                srl a
                srl a
xv_e3:          ld c,a                  ; C = byte derecho
                pop hl                  ; HL = x
                bit 7,h
                jr nz,xv_l0
                ld a,h
                or a
                jr nz,xv_dr             ; empieza a la derecha de la pantalla: nada se ve
                ld a,l
                srl a
                srl a
                srl a
                jr xv_l1
xv_l0:          xor a
xv_l1:          ld (iy+0),a
                ld (iy+1),c
                ld a,(ue_y)
                ld (iy+2),a
xv_dr:          xor a
                ld (ue_w),a             ; saltos de linea
                ld a,(ue_n)
                ld b,a
                ld hl,UIBUF
xv_l:           ld a,(hl)
                inc hl
                cp $FF
                jr nz,xv_g
                dec b                   ; $FF y su codigo no se dibujan
                ret z
                ld a,(hl)
                inc hl
                cp 1                    ; $FF 01 (FE 01 en el script): salto de linea (las flechas del inventario: 3 filas)
                jr z,xv_nl
                cp 8                    ; $FF 08: "verbo en la linea siguiente" (drawString lo trata como el 1: la segunda linea de las respuestas largas de un dialogo)
                jr nz,xv_c2
xv_nl:
                push hl
                push bc
                ld hl,OVG_UENL          ; (ui4g.asm, overlay G) E = 1 si la fila ya no se ve
                call call_ovg
                pop bc
                pop hl
                dec e
                ret z
xv_c2:          dec b
                jr nz,xv_l
                ret

xv_g:           push hl
                push bc
                call ue_char
                pop bc
                pop hl
                djnz xv_l
                ret

; A = caracter: lo dibuja en (ue_x, ue_y) y avanza ue_x
ue_char:        call ue_fp
                ld a,(hl)               ; avance
                or a
                ret z                   ; un caracter que la fuente no tiene
                push af
                inc hl
                push hl
                pop iy                  ; IY = las 8 filas (el registro de la ranura se pierde: se vuelve a poner en ue_verb)
                ld hl,(ue_x)
                ld a,(ue_cl)
                or a
                jr z,xc_ok
                bit 7,h                 ; respuesta de dialogo a la izquierda de la x 16: se salta (el texto no pisa las flechas)
                jr nz,xc_n
                ld a,h
                or a
                jr nz,xc_ok
                ld a,l
                cp 16
                jr c,xc_n
xc_ok:
                ld a,h                  ; la letra se dibuja si algun pixel cae en 0-255: x de -7 a 255
                or a
                jr z,xc_p
                inc a
                jr nz,xc_n              ; x < -256 o >= 256
                ld a,l
                cp $F9
                jr c,xc_n               ; x < -7
                ld a,$FF                ; columna -1
                jr xc_s
xc_p:           ld a,l
                srl a
                srl a
                srl a
xc_s:           ld (ue_col),a
                ld a,l
                and 7
                ld (ue_sh),a
                ld hl,(ue_rb)
                ld a,(ue_col)
                ld e,a                  ; + la columna (con signo)
                ld d,0
                bit 7,a
                jr z,xc_h
                dec d
xc_h:           add hl,de
                call ue_draw
xc_n:           pop af                  ; avance
                ld e,a
                ld d,0
                ld hl,(ue_x)
                add hl,de
                ld (ue_x),hl
                ret

; IY = las 8 filas del glifo, HL = su byte de bitmap en la primera fila; ue_sh, ue_col, ue_rows
ue_draw:        ld a,(ue_rows)
                ld b,a
xd_r:           ld a,(iy+0)
                inc iy
                or a
                jr z,xd_n
                ld d,a
                ld e,0
                ld a,(ue_sh)
                or a
                jr z,xd_0
                ld c,a
xd_s:           srl d                   ; DE = fila >> sh: D en la columna, E en la siguiente
                rr e
                dec c
                jr nz,xd_s
xd_0:           ld a,(ue_col)
                bit 7,a
                jr nz,xd_e              ; columna -1: la parte izquierda esta fuera de la pantalla
                ld a,d
                or a
                call nz,xd_put
xd_e:           ld a,(ue_col)
                cp 31
                jr c,xd_k
                inc a                   ; 255 (columna -1) + 1 = 0: vale; si no, la siguiente columna (32) no existe
                jr nz,xd_n
xd_k:           ld a,e
                or a
                jr z,xd_n
                inc hl
                call xd_put
                dec hl
xd_n:           ld de,32
                add hl,de
                djnz xd_r
                ret

; A = bits -> OR en (HL) y el atributo de la celda
xd_put:         or (hl)
                ld (hl),a
                push hl
                ld a,h
                add a,$20               ; HR_ATT = HR_BM + $2000
                ld h,a
                ld a,(ue_att)
                ld (hl),a
                pop hl
                ret
