; =====================================================================
;  ui4m.asm - M3-5: los mensajes de Monkey (el dialogo de los personajes y los print de la ranura 0) sobre la sala: fuente proporcional del juego (ui4.asm / font4.bin),
;  en una franja negra (papel negro en las celdas de 8 x 1 que cubre cada linea; la tinta, el color del que habla) como decidimos en V4/ESTUDIO_V4.md (2b).
;  ScummEngine::displayDialog (string.cpp) en lo que pinta: posicion (overhead: sobre el actor, VAR_V5_TALK_STRING_Y; si no, la de print), ancho maximo
;  (right - xpos - 1; centrado: el doble del menor entre eso y xpos), partir por palabras (CharsetRenderer::addLinebreaks) y centrar cada linea.
;  Se dibuja directamente en el bitmap (x de la sala - 8 * hv_cam: sigue al scroll) y se recuerda el rectangulo; al borrar el mensaje (EV_TEXT 255 o la pagina
;  siguiente) se marcan esas columnas y lineas como sucias (ov_mark) y hr_objupd las vuelve a componer desde la sala. Incluido desde ovle.asm (solo el programa).
; =====================================================================
mm_vis          equ UIV+53              ; 1: hay un mensaje dibujado
mm_x0           equ UIV+54              ; su rectangulo: bytes (columnas 0-31) y lineas (la primera y la siguiente a la ultima)
mm_x1           equ UIV+55
mm_y0           equ UIV+56
mm_y1           equ UIV+57
mm_len          equ UIV+58              ; caracteres de la pagina (PGBUF)
mm_cen          equ UIV+59              ; (persistentes hasta que el mensaje desaparece)
mm_yt           equ UIV+60              ; linea de la primera fila
mm_xps          equ UIV+61              ; palabra: xpos (pantalla de SCUMM)
mm_hc           equ UIV+63              ; hv_cam (byte bajo) con el que se dibujo
mm_pend         equ UIV+44              ; 1: hay que dibujar el mensaje en cuanto la sala se haya recompuesto (ove_msgtick). En UIV (persistente): en UEV+41 lo pisaba el byte alto de WSNF (walk.asm: nextFacing es un angulo, 256-359 = 1 al andar) y el ultimo mensaje se repintaba solo
mm_ol           equ UIV+45              ; palabra: ov_left con el que se coloco el mensaje (el texto va anclado a la sala: viaja con la imagen al hacer scroll, no se redibuja entero)
mm_wl           equ UIV+47              ; ventana de bytes (0-31) en la que mt_draw pinta: todo (0-31) al dibujar el mensaje, y solo las columnas que entran al cambiar hv_cam
mm_wh           equ UIV+48
mm_cw           equ UEV+11              ; palabra: curw (tm_wrap)
mm_ls           equ UEV+13              ; palabra: lastspace
mm_pos          equ UEV+15              ; palabra: puntero en PGBUF
mm_end          equ UEV+17              ; palabra: PGBUF + longitud
mm_lwd          equ UEV+19              ; palabra: anchura de la linea
mm_ln           equ UEV+21              ; palabra: principio de la linea
mm_lnl          equ UEV+23              ; caracteres de la linea
mm_k            equ UEV+34              ; palabra: borde izquierdo de SCUMM menos 8 * hv_cam: x de memoria = x de SCUMM + mm_k
mm_xp           equ UEV+36              ; palabra: xpos (pantalla de SCUMM)
mm_yp           equ UEV+38              ; la linea de la siguiente fila de texto
mm_mw           equ UEV+39              ; palabra: ancho maximo
mb_bp           equ UEV+9               ; (= ue_n) mt_char con la fuente cargada, en bytes de UEV que los mensajes no usan: bits por pixel
mb_x            equ UEV+24              ; palabra: x del pixel
mb_rp           equ UEV+26              ; palabra: la fila de bitmap
mb_ry           equ UEV+28              ; la fila del glifo en la franja (con signo)
mb_bits         equ UEV+29              ; los bits que quedan del byte
mb_nb           equ UEV+30              ; cuantos
mb_cl           equ UEV+31              ; columnas que quedan de la fila
mb_h            equ UEV+32              ; filas que quedan
mb_w            equ UEV+33              ; ancho

; OVE_MSGCLR (+45): el mensaje desaparece
ove_msgclr:     xor a
                ld (mm_pend),a
                ld a,(mm_vis)
                or a
                ret z
                xor a
                ld (mm_vis),a
                ld a,(hv_cam)           ; columnas de la sala = hv_cam + byte de pantalla
                ld c,a
                ld a,(mm_x1)
                add a,c
                ld b,a
                ld a,(mm_x0)
                add a,c
                ld c,a                  ; C = primera
                ld a,(hv_ytop)
                ld l,a
                ld a,(mm_y0)
                add a,l
                ld d,a
                ld a,(mm_y1)
                add a,l
                jr nc,tmc_y
                ld a,255
tmc_y:           ld e,a
                ld a,c
                jp ov_mark              ; A = primera columna, B = ultima, D = primera linea, E = la siguiente a la ultima

; OVE_MSG (+42): una pagina de mensaje: PGBUF (EVARGS+8 caracteres, 96 como mucho), color CHARCOL, el que habla VAR_TALK_ACTOR
ove_msg:        call ove_msgclr         ; (la pagina anterior sale)
                push ix
                push iy
                ld a,(CSID)             ; la fuente de InitCharset en este momento: es la del mensaje hasta que desaparezca (se redibuja con la camara despues de volver a la 2)
                ld (MFS),a
                ld hl,(hv_cam)          ; x de memoria = x de SCUMM + ov_left - 8 * hv_cam
                add hl,hl
                add hl,hl
                add hl,hl
                ex de,hl
                ld hl,(ov_left)
                ld (mm_ol),hl
                or a
                sbc hl,de
                ld (mm_k),hl
                ld hl,(EVARGS+8)
                ld a,h
                or a
                ld a,96
                jr nz,tm_n
                ld a,l
                cp 97
                jr c,tm_n
                ld a,96
tm_n:           or a
                jp z,tm_end
                ld c,a                  ; una pagina sin ningun caracter visible (solo espacios y saltos de linea: el " " que el juego manda para borrar) no pinta
                ld b,a                  ; nada: antes dejaba una franja negra de una celda (el cuadrito negro de la intro)
                ld hl,PGBUF
tm_vc:          ld a,(hl)
                cp $21
                jr nc,tm_vis
                inc hl
                djnz tm_vc
                jp tm_end
tm_vis:         ld a,c
                ld (mm_len),a
                ld hl,(WRK0+W_X)         ; posicion de print
                ld (mm_xp),hl
                ld a,(WRK0+W_Y)
                ld (mm_yp),a
                ld a,(WRK0+W_CEN)
                ld (mm_cen),a
                ld a,(WRK0+W_OVH)
                or a
                jp z,tm_pos
                ld hl,(VAR_TALK_ACTOR)  ; overhead: sobre el que habla, si esta en la sala
                ld a,h
                or a
                jp nz,tm_pos
                ld a,l
                cp NACT
                jp nc,tm_pos
                call actor_ix
                ld a,(CURROOM)
                cp (ix+A_ROOM)
                jp nz,tm_pos
                ld l,(ix+A_X)           ; xpos = x del actor - borde izquierdo de SCUMM, entre 80 y 240
                ld h,(ix+A_X+1)
                ld de,(ov_left)
                or a
                sbc hl,de
                bit 7,h
                jr nz,tm_x80
                ld a,h
                or a
                jr nz,tm_x240
                ld a,l
                cp 80
                jr c,tm_x80
                cp 241
                jr c,tm_xs
tm_x240:        ld hl,240
                jr tm_xs
tm_x80:         ld hl,80
tm_xs:          ld (mm_xp),hl
                ld hl,(VARS+108)        ; VAR_V5_TALK_STRING_Y (variable 54; por omision -0x50)
                bit 7,h
                jr z,tm_ys
                ld e,(ix+A_Y)           ; < 0: ypos = VAR + y + elevacion (version 4)
                ld d,(ix+A_Y+1)
                add hl,de
                ld e,(ix+A_ELEV)
                ld d,(ix+A_ELEV+1)
                add hl,de
tm_ys:          bit 7,h                 ; ypos < 1: 1
                jr nz,tm_y1
                ld a,h
                or a
                jr nz,tm_yb
                ld a,l
                or a
                jr nz,tm_yw
tm_y1:          ld a,1
                jr tm_yw
tm_yb:          ld a,184                ; (no cabria una linea mas abajo)
tm_yw:          ld (mm_yp),a
tm_pos:         ld hl,(WRK0+W_R)         ; ancho maximo = right - xpos - 1; centrado: 2 * min(eso, xpos)
                ld de,(mm_xp)
                or a
                sbc hl,de
                dec hl
                ld a,(mm_cen)
                or a
                jr z,tm_mw
                ld de,(mm_xp)           ; (_nextLeft = xpos)
                push hl
                or a
                sbc hl,de
                pop hl
                jr c,tm_m2              ; hl < xpos: queda hl
                ex de,hl
tm_m2:          add hl,hl
tm_mw:          bit 7,h
                jr z,tm_mo
                ld hl,1
tm_mo:          ld (mm_mw),hl
                call mt_wrap
                ld hl,(mm_xp)           ; el mensaje se dibuja en ove_msgtick, cuando hr_objupd haya recompuesto lo que borro el anterior
                ld (mm_xps),hl
                ld a,(mm_yp)
                ld (mm_yt),a
                ld a,1
                ld (mm_pend),a
tm_end:         pop iy
                pop ix
                ret

; OVE_MSGTICK (+48): una vez por fotograma. Dibuja el mensaje pendiente cuando la sala ya esta recompuesta (si no, hr_objupd borraria lo dibujado sobre las
; columnas marcadas) y lo dibuja otra vez si la camara del hardware ha cambiado (las columnas que entran no llevan el texto)
ove_msgtick:    ld a,(mm_pend)
                or a
                jr z,mt_v
                ld a,(gd_pending)
                or a
                ret nz
                ld a,(ov_dc0)
                inc a
                ret nz                  ; aun hay columnas sucias
                xor a
                ld (mm_pend),a
mv_f:           xor a                   ; dibujo completo: ventana de 0 a 31
                ld (mm_wl),a
                ld a,31
                ld (mm_wh),a
                jr mt_d
mt_v:           ld a,(mm_vis)
                or a
                ret z
                ld a,(hv_cam)
                ld hl,mm_hc
                cp (hl)
                ret z
                sub (hl)                ; columnas que ha corrido la camara del hardware (con signo): el mensaje ya viaja con la imagen, solo falta lo que entra
                ld c,a                  ; (a la derecha, hv_cam sube: los ultimos d bytes; a la izquierda, los primeros)
                add a,a
                sbc a,a
                ld b,a                  ; B = $FF si baja
                xor c
                sub b                   ; |d|
                cp 33
                jr c,mv_a
                ld a,32
mv_a:           ld d,a
                ld a,31
                bit 7,b
                jr z,mv_r
                ld a,d
                dec a
                ld (mm_wh),a
                xor a
                ld (mm_wl),a
                jr mt_d
mv_r:           ld (mm_wh),a
                ld a,32
                sub d
                ld (mm_wl),a
mt_d:           push ix
                push iy
                ld a,(hv_cam)
                ld (mm_hc),a
                xor a
                ld (mm_vis),a           ; (el rectangulo se calcula de nuevo)
                ld hl,(hv_cam)          ; x de memoria = x de SCUMM + ov_left - 8 * hv_cam
                add hl,hl
                add hl,hl
                add hl,hl
                ex de,hl
                ld hl,(mm_ol)
                or a
                sbc hl,de
                ld (mm_k),hl
                ld hl,(mm_xps)
                ld (mm_xp),hl
                ld a,(mm_yt)
                ld (mm_yp),a
                ld a,(mm_len)
                ld e,a
                ld d,0
                ld hl,PGBUF
                add hl,de
                ld (mm_end),hl
                call mt_draw
                pop iy
                pop ix
                ret

; la fuente del mensaje (MFS): 0 = font4 (la de la interfaz); 3 o 4 = la de la pagina CSF_PAGE (903.LFL / 904.LFL tal cual: cabecera de 21 bytes, bpp, alto, numero
; de caracteres, desplazamientos u32, y cada caracter ancho, alto, offsX, offsY y las filas); esa pagina se pone en la ventana de datos mientras se parte y se dibuja
mt_wrap:        ld a,(MFS)
                or a
                jp z,tm_wrap
                ld hl,tm_wrap
                jr mt_run
mt_draw:        ld a,(MFS)
                or a
                jp z,tm_draw
                ld hl,tm_draw
mt_run:         ld a,(WINPG)            ; (map_phys la actualiza)
                push af
                ld a,CSF_PAGE
                call map_phys
                call mt_jh
                pop af
                jp map_phys
mt_jh:          jp (hl)

; -> A = el alto de la fuente (conserva BC)
mt_fh:          ld a,(MFS)
                or a
                ld a,8
                ret z
                ld a,(WINDOW+22)
                ret

; A = caracter -> A = su avance (ancho + offsX); 0 si la fuente no lo tiene (destruye HL, DE)
mt_adv:         ld e,a
                ld a,(MFS)
                or a
                ld a,e
                jr nz,mb_adv
                call ue_fp
                ld a,(hl)
                ret
mb_adv:         call mb_gp
                ret z
                ld a,(hl)
                inc hl
                inc hl
                add a,(hl)
                ret

; A = caracter -> HL = su cabecera (ancho, alto, offsX, offsY) en la fuente cargada, Z (y A = 0) si no existe
mb_gp:          ld l,a
                ld h,0
                add hl,hl
                add hl,hl
                ld de,WINDOW+21+4
                add hl,de
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld a,d
                or e
                ret z
                ld hl,WINDOW+21
                add hl,de
                ret

; el caracter A en (ue_x, ue_y) con la fuente del mensaje; avanza ue_x. Con la fuente cargada, pixel a pixel (1 o 2 bits por pixel: solo el valor 1 es tinta; el 2 es el
; contorno, que ScummVM pinta con el color 0 = negro, el papel de la franja)
mt_char:        ld e,a
                ld a,(MFS)
                or a
                ld a,e
                jp z,ue_char
                call mb_gp
                ret z
                push hl                 ; (para el avance)
                ld a,(hl)
                ld (mb_w),a
                inc hl
                ld a,(hl)
                ld (mb_h),a
                inc hl
                ld a,(hl)               ; offsX (con signo)
                inc hl
                ld e,a
                add a,a
                sbc a,a
                ld d,a
                ld a,(hl)               ; offsY (con signo)
                inc hl
                push hl
                pop iy                  ; IY = las filas
                ld (mb_ry),a
                ld hl,(ue_x)
                add hl,de
                ld (mm_ls),hl           ; x del primer pixel de cada fila
                ld e,a
                add a,a
                sbc a,a
                ld d,a                  ; DE = offsY
                ex de,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                ld de,(ue_rb)
                add hl,de
                ld (mb_rp),hl           ; la fila de bitmap de la primera fila del glifo
                ld a,(WINDOW+21)
                ld (mb_bp),a
                ld a,(iy+0)
                inc iy
                ld (mb_bits),a
                ld a,8
                ld (mb_nb),a
mb_row:         ld hl,(mm_ls)
                ld (mb_x),hl
                ld a,(mb_w)
                ld (mb_cl),a
mb_col:         ld a,(mb_bits)          ; el valor del pixel: los bpp bits de arriba
                ld c,a
                ld a,(mb_bp)
                ld b,a
                xor a
mb_v:           sla c
                rla
                djnz mb_v
                ld e,a                  ; E = valor
                ld a,c
                ld (mb_bits),a
                ld a,(mb_nb)
                ld hl,mb_bp
                sub (hl)
                jr nz,mb_nr
                ld a,(iy+0)             ; se acabaron los 8 bits: el byte siguiente
                inc iy
                ld (mb_bits),a
                ld a,8
mb_nr:          ld (mb_nb),a
                dec e
                jr nz,mb_nx             ; solo el valor 1 se dibuja
                ld a,(mb_ry)            ; la fila cabe en la franja (0 - ue_rows - 1; con signo: negativa = no)
                ld hl,ue_rows
                cp (hl)
                jr nc,mb_nx
                ld hl,(mb_x)
                ld a,h
                or a
                jr nz,mb_nx             ; fuera de 0-255
                ld a,l
                and 7
                ld b,a
                ld a,$80
                jr z,mb_ms
mb_ml:          rrca
                djnz mb_ml
mb_ms:          ld c,a                  ; C = el bit
                ld a,l
                rrca
                rrca
                rrca
                and 31
                ld e,a
                ld d,0
                ld hl,(mb_rp)
                add hl,de
                ld a,(hl)
                or c
                ld (hl),a
                ld a,h
                add a,$20               ; HR_ATT = HR_BM + $2000
                ld h,a
                ld a,(ue_att)
                ld (hl),a
mb_nx:          ld hl,(mb_x)
                inc hl
                ld (mb_x),hl
                ld hl,mb_cl
                dec (hl)
                jr nz,mb_col
                ld hl,(mb_rp)
                ld de,32
                add hl,de
                ld (mb_rp),hl
                ld hl,mb_ry
                inc (hl)
                ld hl,mb_h
                dec (hl)
                jp nz,mb_row
                pop hl                  ; el avance
                ld a,(hl)
                inc hl
                inc hl
                add a,(hl)
                ld e,a
                ld d,0
                ld hl,(ue_x)
                add hl,de
                ld (ue_x),hl
                ret
; CharsetRenderer::addLinebreaks: en PGBUF, la ultima palabra que no cabe pasa a la linea siguiente (el espacio anterior se vuelve 13)
tm_wrap:        ld hl,PGBUF
                ld (mm_pos),hl
                ld a,(mm_len)
                ld e,a
                ld d,0
                add hl,de
                ld (mm_end),hl
                ld hl,1
                ld (mm_cw),hl           ; curw
                ld hl,0
                ld (mm_ls),hl           ; lastspace (0: ninguno)
tw_l:           ld hl,(mm_pos)
                ld de,(mm_end)
                or a
                sbc hl,de
                ret nc                  ; fin de la pagina
                ld hl,(mm_pos)
                ld a,(hl)
                inc hl
                ld (mm_pos),hl
                cp 13
                jr nz,tw_1
                ld hl,1                 ; salto de linea: curw = 1
                ld (mm_cw),hl
                jr tw_l
tw_1:           cp ' '
                jr nz,tw_2
                ld hl,(mm_pos)
                dec hl
                ld (mm_ls),hl
                ld a,' '
tw_2:
                call mt_adv             ; A = el avance del caracter en la fuente del mensaje
                ld hl,(mm_cw)
                ld e,a
                ld d,0
                add hl,de
                ld (mm_cw),hl
tw_3:           ld hl,(mm_ls)
                ld a,h
                or l
                jr z,tw_l               ; sin espacio donde partir
                ld hl,(mm_mw)
                ld de,(mm_cw)
                or a
                sbc hl,de
                jr nc,tw_l              ; cabe (curw <= maxwidth)
                ld hl,(mm_ls)           ; no cabe: el ultimo espacio pasa a salto de linea y se sigue desde ahi
                ld (hl),13
                inc hl
                ld (mm_pos),hl
                ld hl,1
                ld (mm_cw),hl
                ld hl,0
                ld (mm_ls),hl
                jr tw_l

; las lineas de la pagina: cada una centrada (o desde xpos), con su franja negra, de arriba abajo (8 lineas cada una)
tm_draw:        ld a,(CHARCOL)          ; la tinta: el color del que habla en codigo de Chroma
                and 15
                ld e,a
                ld d,0
                ld hl,ega2chroma
                add hl,de
                ld a,(hl)
                or a
                jr nz,tdr_c
                ld a,$0F
tdr_c:           ld (ue_att),a
                ld hl,PGBUF
                ld (mm_pos),hl
tdr_line:        ld hl,(mm_pos)
                ld de,(mm_end)
                or a
                sbc hl,de
                ret nc                  ; no queda texto
                ld a,(mm_yp)            ; y de esta linea (< 192)
                cp 192
                ret nc
                ld (ue_y),a
                ld c,a
                ld a,192
                sub c
                ld b,a
                call mt_fh              ; el alto de la fuente
                cp b
                jr c,tdr_r
                ld a,b
tdr_r:           ld (ue_rows),a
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
                ld hl,(mm_pos)          ; la linea: hasta el siguiente 13 o el fin, y su anchura
                ld (mm_ln),hl
                ld hl,0
                ld (mm_lwd),hl
                xor a
                ld (mm_lnl),a
tdr_wl:          ld hl,(mm_ln)
                ld a,(mm_lnl)
                ld e,a
                ld d,0
                add hl,de
                ld de,(mm_end)
                push hl
                or a
                sbc hl,de
                pop hl
                jr nc,tdr_we
                ld a,(hl)
                cp 13
                jr z,tdr_we
                ld hl,mm_lnl
                inc (hl)
                call mt_adv
                ld hl,(mm_lwd)
                ld e,a
                ld d,0
                add hl,de
                ld (mm_lwd),hl
                jr tdr_wl
tdr_we:          ld hl,(mm_xp)           ; x de la linea: xpos, o centrada: xpos - anchura / 2 (no negativa)
                ld a,(mm_cen)
                or a
                jr z,tdr_x
                ld de,(mm_lwd)
                srl d
                rr e
                or a
                sbc hl,de
                bit 7,h
                jr z,tdr_x
                ld hl,0
tdr_x:           ld de,(mm_k)            ; a x de memoria
                add hl,de
                ld (ue_x),hl
                ld de,(mm_lwd)          ; sus bytes: [x >> 3, (x + anchura - 1) >> 3] recortados a 0-31
                ld a,d
                or e
                jp z,tdr_nx
                push hl
                add hl,de
                dec hl
                bit 7,h
                jr nz,tdr_n1
                ld a,h
                or a
                jr z,tdr_r1
                ld a,31
                jr tdr_r2
tdr_r1:          ld a,l
                srl a
                srl a
                srl a
tdr_r2:          ld c,a                  ; C = byte derecho
                pop hl
                bit 7,h
                jr nz,tdr_l0
                ld a,h
                or a
                jr nz,tdr_nx             ; empieza a la derecha de la pantalla
                ld a,l
                srl a
                srl a
                srl a
                jr tdr_l1
tdr_l0:          xor a
tdr_l1:          ld b,a                  ; B = byte izquierdo
                call tm_union           ; (primero: tm_strip destruye B y C; el rectangulo es el del mensaje entero)
                ld a,(ue_y)             ; las lineas por debajo de la sala (hv_ymax: la interfaz) no las mueve el scroll del hardware: el texto se queda donde esta
                ld hl,hv_ymax           ; (como en ScummVM, que lo tiene fijo a la pantalla) y con la camara en movimiento no se toca
                cp (hl)
                jr c,tdr_sc
                ld a,(mm_wh)            ; (con la ventana entera, 0-31, si: es el dibujo del mensaje)
                xor 31
                ld hl,mm_wl
                or (hl)
                jp nz,tdr_nx
tdr_sc:
                ld a,(mm_wl)            ; solo la franja que cae en la ventana de dibujo
                cp b
                jr c,tdr_w1
                ld b,a
tdr_w1:          ld a,(mm_wh)
                cp c
                jr nc,tdr_w2
                ld c,a
tdr_w2:          ld a,c
                cp b
                jr c,tdr_nx             ; esta linea no toca la ventana
                call tm_strip           ; la franja negra de esta linea (B..C)
                ld a,(mm_lnl)
                or a
                jr z,tdr_nx
                ld b,a
                ld hl,(mm_ln)
tdr_ch:          ld a,(hl)
                inc hl
                push hl
                push bc
                push af
                call mt_adv
                ld c,a
                call mt_out
                jr nc,tdr_cc
                ld hl,(ue_x)            ; fuera de la ventana: solo se avanza
                ld b,0
                add hl,bc
                ld (ue_x),hl
                pop af
                jr tdr_cn
tdr_cc:          pop af
                call mt_char
tdr_cn:          pop bc
                pop hl
                djnz tdr_ch
                jr tdr_nx
tdr_n1:          pop hl                  ; termina a la izquierda de la pantalla
tdr_nx:          ld hl,(mm_ln)           ; el principio de la siguiente: tras la linea y su 13
                ld a,(mm_lnl)
                ld e,a
                ld d,0
                add hl,de
                ld de,(mm_end)
                push hl
                or a
                sbc hl,de
                pop hl
                jr nc,tdr_np
                inc hl                  ; (el 13)
tdr_np:          ld (mm_pos),hl
                call mt_fh
                ld b,a
                ld a,(mm_yp)
                add a,b
                jr nc,tdr_yo
                ld a,255
tdr_yo:          ld (mm_yp),a
                jp tdr_line

; (ue_x) -> C si el caracter no toca la ventana [mm_wl, mm_wh]: u = (x + 32) / 8 (con 4 bytes de margen por la izquierda, mas que el avance y los desplazamientos de cualquier glifo)
; tiene que caer entre wl y wh + 5 (uno de margen por la derecha); conserva BC (destruye A, DE, HL)
mt_out:         ld hl,(ue_x)
                ld de,32
                add hl,de
                srl h
                rr l
                srl h
                rr l
                srl h
                rr l
                ld d,l
                ld a,l
                ld hl,mm_wl
                cp (hl)
                ret c
                ld a,(mm_wh)
                add a,5
                cp d
                ret

; B = byte izquierdo, C = byte derecho: ue_rows lineas desde ue_y (ue_rb) a cero en el bitmap y la tinta (ue_att) en el atributo
tm_strip:       ld hl,(ue_rb)
                ld e,b
                ld d,0
                add hl,de
                ld a,c
                sub b
                inc a
                ld c,a                  ; C = bytes
                ld a,(ue_rows)
                ld b,a
tdr_sl:          push bc
                push hl
                ld b,c
                xor a
tdr_sb:          ld (hl),a
                inc hl
                djnz tdr_sb
                pop hl
                push hl
                ld a,h
                add a,$20               ; los atributos
                ld h,a
                ld b,c
                ld a,(ue_att)
tdr_sa:          ld (hl),a
                inc hl
                djnz tdr_sa
                pop hl
                ld de,32
                add hl,de
                pop bc
                djnz tdr_sl
                ret

; el rectangulo del mensaje (mm_x0..mm_y1) crece con esta linea: bytes B..C, lineas ue_y .. ue_y + ue_rows
tm_union:       ld a,(ue_y)
                ld d,a
                ld a,(ue_rows)
                add a,d
                ld e,a                  ; E = linea siguiente a la ultima
                ld a,(mm_vis)
                or a
                jr nz,tu_g
                ld a,1
                ld (mm_vis),a
                ld a,b
                ld (mm_x0),a
                ld a,c
                ld (mm_x1),a
                ld a,d
                ld (mm_y0),a
                ld a,e
                ld (mm_y1),a
                ret
tu_g:           ld a,(mm_x0)
                cp b
                jr c,tu_1
                ld a,b
                ld (mm_x0),a
tu_1:           ld a,(mm_x1)
                cp c
                jr nc,tu_2
                ld a,c
                ld (mm_x1),a
tu_2:           ld a,(mm_y0)
                cp d
                jr c,tu_3
                ld a,d
                ld (mm_y0),a
tu_3:           ld a,(mm_y1)
                cp e
                ret nc
                ld a,e
                ld (mm_y1),a
                ret
