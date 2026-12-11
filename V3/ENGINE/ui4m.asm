; =====================================================================
;  ui4m.asm - M3-5: los mensajes de Monkey (el dialogo de los personajes y los print de la ranura 0) sobre la sala: fuente proporcional del juego (ui4.asm / font4.bin),
;  en una franja negra (papel negro en las celdas de 8 x 1 que cubre cada linea; la tinta, el color del que habla) como decidimos en V4/ESTUDIO_V4.md (2b).
;  ScummEngine::displayDialog (string.cpp) en lo que pinta: posicion (overhead: sobre el actor, VAR_V5_TALK_STRING_Y; si no, la de print), ancho maximo
;  (right - xpos - 1; centrado: el doble del menor entre eso y xpos), partir por palabras (CharsetRenderer::addLinebreaks) y centrar cada linea.
;  Se dibuja directamente en el bitmap (x de la sala - 8 * hv_cam: sigue al scroll) y se recuerda el rectangulo; al borrar el mensaje (EV_TEXT 255 o la pagina
;  siguiente) se marcan esas columnas y lineas como sucias (ov_mark) y hr_objupd las vuelve a componer desde la sala. Incluido desde ovle.asm (solo el programa).
; =====================================================================
mm_vis          equ UIV+53              ; 1: hay un mensaje dibujado
mm_rx0          equ UIV+47              ; su rectangulo: columnas de la SALA sin recortar a la pantalla (el motor de scroll guarda la columna que sale en el bufer
mm_rx1          equ UIV+48              ; de ese lado y la vuelve a meter al volver: recortado a 0-31, el texto que habia salido no se borraba y volvia a aparecer)
mm_y0           equ UIV+56              ; y lineas (la primera y la siguiente a la ultima)
mm_y1           equ UIV+57
mm_len          equ UIV+58              ; caracteres de la pagina (PGBUF)
mm_cen          equ UIV+59              ; (persistentes hasta que el mensaje desaparece)
mm_yt           equ UIV+60              ; linea de la primera fila
mm_xps          equ UIV+61              ; palabra: xpos (pantalla de SCUMM)
mm_hc           equ UIV+63              ; hv_cam (byte bajo) con el que se dibujo
mm_ol           equ UIV+45              ; palabra: ov_left cuando llego la pagina: el texto queda fijo en la sala (se mueve con el fondo al hacer scroll). Con el
                                        ; ov_left de cada momento se quedaba fijo en la pantalla y la copia anterior, que el scroll desplaza, no se borraba: quedaba un trozo
mm_clrq         equ UIV+43              ; 1: borrado pedido (ove_msgclr) que se hace en ove_msgtick si no llega antes una pagina igual
mm_sum          equ UIV+54              ; palabra: resumen (mm_hash) de la pagina dibujada
mm_pend         equ UIV+44             ; 1: hay que dibujar el mensaje en cuanto la sala se haya recompuesto (ove_msgtick). En UIV (persistente): en UEV+41 lo pisaba el byte alto de WSNF (walk.asm: nextFacing es un angulo, 256-359 = 1 al andar) y el ultimo mensaje se repintaba solo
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

; OVE_MSGCLR (+45): el mensaje desaparece. Si esta dibujado, el borrado se aplaza a ove_msgtick (final del fotograma): el mapa (sala 85) borra e
; imprime el mismo nombre en cada fotograma, y si llega una pagina igual (ove_msg) el borrado se cancela; borrar y repintar se veia como un parpadeo
; (ScummVM lo hace antes de volcar la pantalla; aqui se pinta en la visible)
ove_msgclr:     ld a,(mm_vis)
                or a
                jr z,mm_rclr
                ld (mm_clrq),a
                ret
mm_rclr:        xor a
                ld (mm_clrq),a
                ld (mm_pend),a
                call tx_reset
                ld a,(mm_vis)
                or a
                ret z
                xor a
                ld (mm_vis),a
                ld a,(mm_rx1)           ; columnas de la sala (hr_objupd recompone las de la pantalla y los dos bufers)
                ld b,a
                ld a,(mm_rx0)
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
ove_msg:        call mm_hash            ; una pagina igual a la que esta dibujada (texto, posicion, color, el que habla y la camara) no se toca
                ld a,(mm_vis)
                or a
                jr z,tm_new
                ld de,(mm_sum)
                or a
                sbc hl,de
                add hl,de
                jr nz,tm_new
                xor a
                ld (mm_clrq),a          ; (y si se habia pedido borrarla, ya no)
                ret
tm_new:         ld (mm_sum),hl
                call mm_rclr            ; (la pagina anterior sale)
                push ix
                push iy
                ld hl,(ov_left)
                ld (mm_ol),hl
                ld hl,(hv_cam)          ; x de memoria = x de SCUMM + ov_left - 8 * hv_cam
                add hl,hl
                add hl,hl
                add hl,hl
                ex de,hl
                ld hl,(ov_left)
                or a
                sbc hl,de
                ld (mm_k),hl
                ld hl,(EVARGS+8)
                ld a,h
                or a
                ld a,PG_MAX
                jr nz,tm_n
                ld a,l
                cp PG_MAX+1
                jr c,tm_n
                ld a,PG_MAX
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
                call tm_wrap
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
ove_msgtick:    ld hl,OVG_CPLTICK       ; las respuestas de un dialogo en la COMPLETA y la ventana vertical del clic (ui4g.asm)
                call call_ovg
                ld a,(mm_clrq)          ; el borrado aplazado (ove_msgclr) que no ha cancelado una pagina igual
                or a
                jr z,mt_p
                call mm_rclr
mt_p:           ld a,(mm_pend)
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
                jr mt_d
mt_v:           ld a,(mm_vis)
                or a
                ret z
                ld a,(hv_cam)
                ld hl,mm_hc
                cp (hl)
                ret z
mt_d:           push ix
                push iy
                ld a,(hv_cam)
                ld (mm_hc),a
                xor a
                ld (mm_vis),a           ; (el rectangulo se calcula de nuevo)
                ld (mm_rx1),a
                ld (mm_y1),a
                dec a
                ld (mm_rx0),a
                ld (mm_y0),a
                call tx_reset           ; (las franjas tambien: tm_draw las vuelve a poner)
                ld hl,(hv_cam)          ; x de memoria = x de SCUMM + mm_ol - 8 * hv_cam (el ov_left de cuando llego la pagina)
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
                call tm_draw
                pop iy
                pop ix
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
                call ue_fp              ; HL = la entrada del caracter en font4
                ld a,(hl)               ; avance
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
                cp 8
                jr c,tdr_r
                ld a,8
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
                call ue_fp
                ld a,(hl)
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
tdr_x:           push hl
                call tm_rext            ; el rectangulo crece con esta linea (aunque no se vea)
                pop hl
                ld de,(mm_k)            ; a x de memoria
                add hl,de
                ld (ue_x),hl
                ld de,(mm_lwd)          ; sus bytes: [x >> 3, (x + anchura - 1) >> 3] recortados a 0-31
                ld a,d
                or e
                jr z,tdr_nx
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
                call tm_strip           ; la franja negra de esta linea (B..C)
                ld a,(mm_lnl)
                or a
                jr z,tdr_nx
                ld b,a
                xor a
                ld (ue_cl),a            ; un mensaje: ue_char sin recorte (ue_cl es de las respuestas de dialogo)
                ld hl,(mm_ln)
tdr_ch:          ld a,(hl)
                inc hl
                push hl
                push bc
                call ue_char
                pop bc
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
                ld a,(mm_yp)
                add a,8
                jr nc,tdr_yo
                ld a,255
tdr_yo:          ld (mm_yp),a
                jp tdr_line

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

; el rectangulo del mensaje crece con esta linea: HL = su x de SCUMM; columnas de la sala [(x + mm_ol) >> 3, (x + mm_ol + anchura - 1) >> 3], lineas ue_y .. ue_y + ue_rows
tm_rext:        ld de,(mm_lwd)
                ld a,d
                or e
                ret z
                ld de,(mm_ol)
                add hl,de
                push hl
                ld de,(mm_lwd)
                add hl,de
                dec hl
                call tm_col
                ld b,a                  ; B = ultima columna (tm_col solo usa HL y A)
                pop hl
                call tm_col
                ld c,a                  ; C = primera
                ld hl,mm_rx1
                ld a,b
                cp (hl)
                jr c,tre_1
                ld (hl),a
tre_1:          ld hl,mm_rx0
                ld a,c
                cp (hl)
                jr nc,tre_2
                ld (hl),a
tre_2:          call tx_add             ; la franja de esta linea, para que los sprites no la tapen
                ld a,(ue_y)
                ld hl,mm_y0
                cp (hl)
                jr nc,tre_3
                ld (hl),a
tre_3:          ld b,a
                ld a,(ue_rows)
                add a,b
                ld hl,mm_y1
                cp (hl)
                jr c,tre_4
                ld (hl),a
tre_4:          ld a,1
                ld (mm_vis),a
                ret
; TXL (scumm.asm): las franjas negras del mensaje, una por linea (columnas C..B de la sala, ue_rows lineas de pantalla desde ue_y). ovd_act.asm (aq_txclip) quita de la
; mascara de cada celda de sprite los pixeles que caen en ellas: en la placa los sprites van siempre encima del bitmap, y el texto tiene que quedar delante de todo.
; Cada cambio suma 1 a la generacion (TXL+0), que va en la firma de la cache de los actores: asi se reescriben los sprites que el texto empieza o deja de tapar.
tx_add:         ld hl,TXL+1
                ld a,(hl)
                cp TXL_MAX
                ret nc                  ; (no cabe: esa linea queda debajo de los sprites)
                inc (hl)
                add a,a
                add a,a
                ld e,a
                ld d,0
                inc hl
                add hl,de
                ld (hl),c
                inc hl
                ld (hl),b
                inc hl
                ld a,(ue_y)
                ld (hl),a
                inc hl
                ld a,(ue_rows)
                ld (hl),a
                ld hl,TXL
                inc (hl)
                ret
; OVE_TXKEEP (+60), desde hr_makecol (hm_dk, hr.asm) si hay franjas: la columna hv_w de la sala recien compuesta en HR_COLBUF / HR_CATT (indice i = linea de
; pantalla HR_TOP + i) toma, en las lineas de las franjas que la cubren, lo que hay en pantalla: el mensaje no se borra cuando un objeto cambia de estado (las velas
; del barco de la sala 70 lo borraban y habia que repintarlo: parpadeaba). Bajo la franja negra no se ve nada de la sala, asi que no se pierde nada. Solo columnas
; que estan en pantalla (los bufers del scroll no llevan el mensaje: al moverse la camara ove_msgtick lo vuelve a pintar entero).
ove_txkeep:     ld hl,(hv_w)
                ld a,h
                or a
                ret nz
                ld a,(hv_cam)
                ld e,a
                ld a,l
                sub e
                ret c
                cp 32
                ret nc
                ld c,a                  ; C = columna de pantalla
                ld a,(TXL+1)
                ld b,a
                ld hl,TXL+2
tk_l:           push bc
                push hl
                ld a,(hv_w)
                cp (hl)
                jr c,tk_n               ; columna < primera de la franja
                inc hl
                ld e,a
                ld a,(hl)
                cp e
                jr c,tk_n               ; ultima < columna
                inc hl
                ld e,(hl)               ; E = linea de pantalla
                inc hl
                ld b,(hl)               ; B = lineas (1..8)
tk_y:           push bc
                push de
                ld a,e
                sub HR_TOP
                jr c,tk_s
                cp 176
                jr nc,tk_s
                ld b,a                  ; B = indice en la columna
                ld l,e
                ld h,0
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                ld a,l
                or c
                ld l,a                  ; HL = 32 * linea + columna
                push hl
                ld a,h
                add a,HR_BM>>8
                ld h,a
                ld a,(hl)
                ld e,b
                ld d,HR_COLBUF>>8
                ld (de),a
                pop hl
                ld a,h
                add a,HR_ATT>>8
                ld h,a
                ld a,(hl)
                ld d,HR_CATT>>8
                ld (de),a
tk_s:           pop de
                pop bc
                inc e
                djnz tk_y
tk_n:           pop hl
                ld de,4
                add hl,de
                pop bc
                djnz tk_l
                ret

; HL = resumen de una pagina: longitud y caracteres (PGBUF), WRK0 (posicion, margen, centrado, overhead), color, el que habla, ov_left y, si es
; overhead, la x / y del que habla (si se mueve, la pagina va a otro sitio)
mm_hash:        ld hl,0
                ld de,EVARGS+8
                ld b,2
                call mh_add
                ld a,(EVARGS+9)
                or a
                ld a,PG_MAX
                jr nz,mh_n
                ld a,(EVARGS+8)
                cp PG_MAX+1
                jr c,mh_n
                ld a,PG_MAX
mh_n:           or a
                jr z,mh_w
                ld b,a
                ld de,PGBUF
                call mh_add
mh_w:           ld de,WRK0
                ld b,11
                call mh_add
                ld de,CHARCOL
                ld b,1
                call mh_add
                ld de,VAR_TALK_ACTOR
                ld b,2
                call mh_add
                ld de,ov_left
                ld b,2
                call mh_add
                ld a,(WRK0+W_OVH)
                or a
                ret z
                ld a,(VAR_TALK_ACTOR+1)
                or a
                ret nz
                ld a,(VAR_TALK_ACTOR)
                cp NACT
                ret nc
                push hl
                push ix
                call actor_ix
                push ix
                pop de
                pop ix
                pop hl
                push hl
                ld hl,A_X
                add hl,de
                ex de,hl
                pop hl
                ld b,4                  ; A_X (palabra) y A_Y (palabra)
; HL = HL rotado un bit a la izquierda + (DE), B bytes (rotado, no desplazado: los primeros bytes no se pierden)
mh_add:         add hl,hl
                jr nc,mh_r
                inc l
mh_r:           ld a,(de)
                add a,l
                ld l,a
                jr nc,mh_c
                inc h
mh_c:           inc de
                djnz mh_add
                ret

tx_reset:       ld hl,TXL+1
                ld a,(hl)
                or a
                ret z
                ld (hl),0
                dec hl
                inc (hl)
                ld a,1
                ld (ue_rd),a            ; (COMPLETA: las franjas de las respuestas de un dialogo se vuelven a poner: og_cpltick)
                ret

; HL = x de la sala -> A = su columna (255 como mucho)
tm_col:         ld a,h
                cp 8
                ld a,255
                ret nc
                srl h
                rr l
                srl h
                rr l
                srl h
                rr l
                ld a,l
                ret
