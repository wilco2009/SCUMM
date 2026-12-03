; =====================================================================
;  ovcgf.asm - 10k-2 (G1 opcion A): lo que solo corre al cambiar de sala, sacado del residente (hr.asm) al overlay C para hacer sitio: leer el .GFX
;  (gf_read, gf_make_name), su cabecera (hr_parse) y gf_load_room; y la disposicion de la pantalla (hr_layout, hr_relayout; SCUMM/V3/PLAN_G1A.md).
;  Solo se llaman con el overlay C mapeado: gf_load_room desde ev_handler (EV_ROOM_LOAD, que lanzan ovc5.asm y ovc9.asm, los dos en C) por OVC_GLR
;  con call_ovc; hr_relayout desde ro_3 (ovc1.asm). Lo que llaman (hr_settle, hr_clear, hr_map, hr_fcopy, f_open, mcu_*) es del residente y no
;  toca el bloque 0. Las variables siguen en la RAM del residente (el overlay es de solo lectura).
; =====================================================================
gf_read:        call gf_make_name
                ld hl,gf_name
                call f_open
                cp $FF
                jr nz,gfr1
                scf
                ret
gfr1:           ld (ld_h),a
                ld hl,ld_stat           ; fstat: 4 bytes de tamano, 4 de fecha y el estado
                ld a,CMD_FSTAT
                call mcu_send
                ld a,(ld_h)
                call mcu_send
                ld b,4
gfr2:           call mcu_recv
                ld (hl),a
                inc hl
                djnz gfr2
                ld b,5
gfr3:           call mcu_recv
                djnz gfr3
                ld hl,(ld_stat+2)
                ld a,h
                or l
                jr nz,gfr_bad
                ld hl,(ld_stat)
                ld (gf_size),hl
                ld (hv_rem),hl
                ld de,ROOMMAX+1
                or a
                sbc hl,de
                jr nc,gfr_bad           ; no cabe en las paginas de la sala
                xor a
                ld (hv_pg),a
gfr_p:          ld hl,(hv_rem)
                ld a,h
                or l
                jr z,gfr_done
                ld a,(hv_pg)
                call hr_map
                ld bc,(hv_rem)
                ld hl,8192
                or a
                sbc hl,bc
                jr nc,gfr_n             ; quedan 8 KB o menos
                ld bc,8192
gfr_n:          push bc
                ld a,(ld_h)
                ld hl,WINDOW
                call f_read_n
                pop bc
                ld hl,(hv_rem)
                or a
                sbc hl,bc
                ld (hv_rem),hl
                ld hl,hv_pg
                inc (hl)
                jr gfr_p
gfr_done:       call hr_unmap
                ld a,(ld_h)
                call f_close
                or a
                ret
gfr_bad:        ld a,(ld_h)
                call f_close
                scf
                ret

; cabecera: "HRGF", version, 0, columnas (2), lineas, objetos, desplazamiento de la seccion de objetos (2)
hr_parse:       xor a
                call hr_map
                ld hl,WINDOW
                ld a,(hl)
                cp 'H'
                jr nz,hpa_bad
                inc hl
                ld a,(hl)
                cp 'R'
                jr nz,hpa_bad
                ld hl,WINDOW+6
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld (gf_cols),de
                ex de,hl
                ld de,-32
                add hl,de
                ld (gf_npos),hl         ; ultima posicion de la camara
                ld hl,WINDOW+8
                ld a,(hl)               ; lineas de la sala
                ld (hv_lines),a         ; (10k-2: lo que se ve, hv_hh y hv_ytop, lo pone hr_layout con la disposicion)
                ld hl,WINDOW+12
                ld a,(hl)
                ld (hv_cpp),a
                ld a,(hv_lines)
                ld l,a
                ld h,0
                add hl,hl
                ld (hv_l2),hl           ; 2 * lineas
                ld hl,WINDOW+9
                ld a,(hl)
                ld (hv_nobj),a
                inc hl
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld (hv_objsec),de
                call hr_unmap
                ld a,(hv_nobj)
                or a
                ret z
                cp 85
                jr nc,hpa_bad2          ; no caben los registros
                ld c,a
                ld b,0
                ld h,b
                ld l,c
                add hl,hl
                add hl,bc
                add hl,hl               ; 6 por objeto
                ld b,h
                ld c,l
                ld hl,(hv_objsec)
                ld de,HR_OBJREC
                call hr_fcopy
                call hr_unmap
                call hr_osync           ; 10k-4: los objetos movidos por drawObject (partidas)
                or a
                ret
hpa_bad:        call hr_unmap
hpa_bad2:       scf
                ret

gf_load_room:   ld a,(EVARGS)
                or a                    ; 10g-3: una pseudosala (>= 128, pseudoRoom: la biblioteca de Venecia 167/168 -> 17) usa
                jp p,glr_r              ; el .GFX de su recurso (_roomResource), como ScummVM
                ld a,(VAR_ROOM_RESOURCE)
glr_r:          ld (gf_room),a
                call hr_settle
                xor a
                ld (gf_have),a
                ld (gf_fine),a
                ld (hv_fine),a
                ld (hv_ndl),a
                ld (hv_nobj),a
                ld (hv_drawn),a
                ld (hv_lines),a         ; 10k-2: sin imagen (sala 0 o .GFX que no se lee), 0 lineas para hr_layout
                ld (2090),a
                ld h,a
                ld l,a
                ld (gf_cam),hl
                ld (hv_cam),hl
                ld (gf_objsec),hl
                call hr_clear
                ld a,1                  ; fase 7: la pantalla de texto (arriba y abajo) se ha borrado: hr_ui la vuelve a pintar
                ld (ui_chg),a
                IF DEFINED V4
                ld (ui_dirty),a         ; M3-5: la interfaz de Monkey va en el bitmap (ui4.asm): se dibuja de nuevo, entera
                ld a,255
                ld (UIEV),a
                ld a,1
                ENDIF
                ld a,(gf_room)
                or a
                jr z,hr_layout          ; sala 0: no hay imagen
                call gf_read
                jr c,hr_layout
                call hr_parse
                jr c,hr_layout
                ld a,1                  ; la sala se dibuja cuando la camara sepa donde esta (cam_update), no antes en la posicion 0
                ld (gf_have),a
                                        ; (sigue: la disposicion con el alto de la sala nueva)

; ---------------------------------------------------------------------
;  10k-2: disposicion de la pantalla (PLAN_G1A.md). MAINTOP / MAINH (roomOps 3 = initScreens) y hv_lines (el alto de la sala) ->
;  CLASICA (MAINH <= 144): 16 lineas de mensajes, ventana de W = 128 lineas de sala (filas 2-17) y 48 de interfaz; se ven las lineas
;    [hv_ytop, hv_ytop + 128) de la sala, hv_ytop = 16 si tiene 144 o mas (igual que antes de la 10k-2).
;  COMPLETA (MAINH > 144): 16 de mensajes y W = alto (128..176) lineas de sala (filas 2-23), sin interfaz; hv_ytop = (alto - W) / 2, que
;    luego mueve el cursor (vy_update, ui3.asm) si la sala no cabe.
;  Deja hv_lay (0 / 1), hv_wh (W), hv_ymax (16 + W), hv_hh (min(alto, W)), hv_ytop, hu_rows (filas de UIVB que pinta hr_ui: 8 / 2) y la
;  mascara de las filas 16-23 del scroll horizontal (POKE 2093: las filas de sala por debajo de la 15).
; ---------------------------------------------------------------------
hr_layout:      ld a,(hv_lines)
                ld c,a                  ; C = alto de la sala
                ld hl,(MAINH)
                ld de,145
                or a
                sbc hl,de
                jr nc,hly_f
                ld b,0                  ; CLASICA: B = ytop
                IF DEFINED V4
                ld a,8                  ; filas de la interfaz
                ld de,HR_W0             ; Monkey: la sala entera (144 lineas), sin recorte; D = lay (0), E = W
                ELSE
                ld a,c
                cp 144
                jr c,hly_c
                ld b,16
hly_c:          ld a,8                  ; filas de la interfaz
                ld de,128               ; D = lay (0), E = W
                ENDIF
                jr hly_s
hly_f:          ld a,c                  ; COMPLETA: W = alto, entre 128 y 176
                cp 128
                jr nc,hly_1
                ld a,128
hly_1:          cp HR_WMAX
                jr c,hly_2
                ld a,HR_WMAX
hly_2:          ld e,a
                ld a,c
                sub e
                jr nc,hly_3
                xor a
hly_3:          srl a
                ld b,a                  ; ytop = (alto - W) / 2
                ld d,1
                IF DEFINED V4
                ld a,3                  ; V4: hr_ui empieza en la fila 2 de UIVB (los mensajes de las filas 0-1 no tienen donde ir): una fila basta
                ELSE
                ld a,2
                ENDIF
hly_s:          ld (hu_rows),a
                ld a,d
                ld (hv_lay),a
                ld a,b
                ld (hv_ytop),a
                ld a,e
                ld (hv_wh),a
                add a,HR_TOP
                ld (hv_ymax),a
                ld a,c                  ; hh = min(alto, W)
                cp e
                jr c,hly_h
                ld a,e
hly_h:          ld (hv_hh),a
                ld a,e                  ; W / 8 - 14 bits a 1 (W = 128: $03, como scumm.asm; 176: $FF)
                rrca
                rrca
                rrca
                and 31
                sub 16-HR_TOP/8         ; (HR_TOP + W) / 8 - 16: las filas de la sala desde la 16
                ld b,a
                xor a
hly_m:          scf
                rla
                djnz hly_m
                ld (2093),a
                ret

; roomOps 3 (ro_3, ovc1.asm) con MAINTOP / MAINH ya guardados: la disposicion nueva. Si cambia (o cambia hv_ytop), la sala se vuelve a dibujar entera
; (hv_drawn = 0: gd_update), las lineas 144-191 se borran (la interfaz o lo que habia de la sala) y lo pintado de las filas 2-7 de la interfaz se olvida
; (como tras hr_clear), asi que en la CLASICA hr_ui las vuelve a pintar. El ENCD (que la pone) corre despues de cargar la sala y el EXCD (que la quita)
; antes de la siguiente: en los dos casos la sala aun no se ha dibujado y no se dibuja dos veces.
hr_relayout:    ld hl,(hv_wh)           ; L = W, H = lay
                push hl
                ld a,(hv_ytop)
                push af
                call hr_layout
                pop af
                ld hl,hv_ytop
                cp (hl)
                pop hl
                jr nz,hrl_c
                ld de,(hv_wh)
                or a
                sbc hl,de
                ret z                   ; la misma: nada
hrl_c:          xor a
                ld (hv_drawn),a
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
                ld hl,HRUI_PREV+2*UI_COLS
                ld de,HRUI_PREV+2*UI_COLS+1
                ld bc,6*UI_COLS-1
                ld (hl),a
                ldir
                inc a
                ld (ui_chg),a
                IF DEFINED V4
                ld (ui_dirty),a
                ld a,255
                ld (UIEV),a
                ENDIF
                ret

; "DATA/ROOMnn.GFX"
gf_make_name:   ld hl,(PF_TPL)
                ld de,PROF
                add hl,de
                ld de,gf_name
gmn0:           ld a,(hl)               ; el nombre de los ficheros de sala del perfil, acabado en 0
                ld (de),a
                inc hl
                inc de
                or a
                jr nz,gmn0
                ld a,(gf_room)
                ld b,'0'-1
gmn1:           inc b
                sub 10
                jr nc,gmn1
                add a,10+'0'
                ld hl,PF_TPLPOS
                ld e,(hl)
                ld d,0
                ld hl,gf_name
                add hl,de
                ld (hl),b
                inc hl
                ld (hl),a
                ret
