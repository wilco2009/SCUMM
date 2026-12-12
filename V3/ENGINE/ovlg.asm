; =====================================================================
;  ovlg.asm - overlay G de la compilacion V4 (Monkey Island 1, SCUMM v4; M3-7 de SCUMM/V4/PLAN_M3.md): pagina fisica 42, mapeada en el bloque 0 (solo lectura)
;  mientras corre su entrada (call_ovg, vm_core.asm). Lleva el MENU DE GUARDAR Y CARGAR de Monkey (ScummEngine::showMainMenu, gfx_gui.cpp): en ScummVM lo abre el
;  interprete cuando se pulsa la tecla de VAR_MAINMENU_KEY (variable 50: el script de arranque la pone a 319 = F5 y algunos la ponen a 0), no un script del juego.
;  Aqui se abre con SHIFT + S (ui3.asm, ip_sls) si la variable 50 no es 0.
;
;  El menu es MODAL: el juego queda parado (no corre vm_frame; el sonido sigue) y se dibuja directamente en el bitmap y los atributos (como los mensajes, ui4m.asm):
;  un recuadro de las lineas 24-167 y los bytes 2-29, con la fuente del juego (font4.bin, copia propia). Al salir se marcan esas columnas y lineas como sucias
;  (ov_mark: la sala se recompone sola), la interfaz se repinta (UIEV = 255) y los sprites de los actores se reescriben (aq_stamp).
;  Paginas: principal (Save / Load / Play) y lista de ranuras (8 por pagina, 31 ranuras: SAVE01.SAV - SAVE31.SAV, con el nombre que lleva su cabecera). En Save la
;  ranura marcada es el nombre editable (como el original); en Load se elige y OK. Teclas: Q / A (o SHIFT + 7 / 6) suben y bajan, SHIFT + 5 / 8 cambian de pagina,
;  ENTER acepta, SHIFT + ESPACIO o el boton derecho vuelven atras, SHIFT + 0 borra; el raton elige y pulsa los botones.
;  Variables: en la pagina de trabajo W (OVW_PAGE), de $3800 en adelante (el bloque 1 mientras dura el menu; createBoxMatrix no usa ese trozo de itin una vez hecha la
;  matriz, que esta en $2000-$2FFF). Solo existe con --equ V4=1 y en el programa.
; =====================================================================
                IF DEFINED V4
                include "vm.sym"
OGD             equ $3800               ; variables (pagina W en el bloque 1)
og_win          equ OGD                 ; la pagina fisica que habia en la ventana de datos
og_pg           equ OGD+1               ; pagina de la lista (0-3)
og_sel          equ OGD+2               ; fila elegida (0-7; en la principal 0-2)
og_mode         equ OGD+3               ; 0 principal, 1 guardar, 2 cargar
og_kp           equ OGD+4               ; tecla anterior (con SHIFT en el bit 7)
og_bp           equ OGD+5               ; botones anteriores
og_len          equ OGD+6               ; largo del nombre que se edita
og_x            equ OGD+7               ; palabra: x del siguiente caracter
og_y            equ OGD+9               ; linea del texto
og_att          equ OGD+10              ; atributo (tinta en el nibble bajo, papel en el alto)
og_msgp         equ OGD+11              ; habia un mensaje del juego dibujado (mm_vis de ui4m.asm)
og_sh           equ OGD+12              ; x & 7
og_col          equ OGD+13              ; columna
og_slot         equ OGD+14
og_nosave       equ OGD+15              ; 1: no se puede guardar (sala 0)
og_ri           equ OGD+16              ; fila en curso (og_lrow)
og_h            equ OGD+17              ; manejador del fichero
og_lc           equ OGD+18              ; contador de filas (og_list_draw)
og_rc           equ OGD+19              ; contador (og_readpage)
og_ex           equ OGD+20              ; 8: la ranura de la fila tiene una partida valida
og_fn           equ OGD+28              ; "SAVEnn.SAV" + 0
og_hdr          equ OGD+40              ; 50: la cabecera de una partida (18) y su nombre (32)
og_nm           equ OGD+96              ; 8 x 32: los nombres de la pagina
og_edit         equ OGD+352             ; 33: el nombre que se edita
OG_SLNM         equ $9774               ; SL_NM de ovc9.asm: el nombre que sl_save escribe en la cabecera (en V4 sl_getname no lo toca)
mm_pend         equ UIV+44              ; ui4m.asm: 1 = dibujar el mensaje pendiente
mm_vis          equ UIV+53              ; ui4m.asm: hay un mensaje dibujado
BX0             equ 2                   ; el recuadro: bytes 2-29, lineas 24-167
BX1             equ 29
BY0             equ 24
BY1             equ 167
EV_UP           equ 1
EV_DOWN         equ 2
EV_OK           equ 3
EV_ESC          equ 4
EV_CHAR         equ 5
EV_BS           equ 6
EV_CLICK        equ 7
EV_PGUP         equ 8
EV_PGDN         equ 9
                org $0000
                jp og_menu              ; OVG_MENU (+0): el menu de guardar y cargar (se vuelve al juego al acabar)
                jp og_vtop              ; OVG_VTOP (+3): la linea de arriba de un verbo (ui4g.asm)
                jp og_uenl              ; OVG_UENL (+6): salto de linea al dibujar un verbo (ui4g.asm)
                jp og_verbev            ; OVG_VERBEV (+9): evh_verb: el verbo tocado a la lista UIEV
                jp og_objst             ; OVG_OBJST (+12): un objeto cambia de estado: sus textos de la capa salen si ya no se dibuja
                jp og_dlgx              ; OVG_DLGX (+15): x de pantalla de una respuesta de dialogo y su recorte (ui4g.asm)
                jp og_mousey            ; OVG_MOUSEY (+18): VAR_MOUSE_Y a la fila de 8 lineas que el script del hover espera (ui4g.asm)
                jp og_skipdraw          ; OVG_SKIPDRAW (+21): drawObject de la sala 15 de Monkey: SC+6 = 1 si no se dibuja (ui4g.asm)
                jp og_vline             ; OVG_VLINE (+24): linea de pantalla de un verbo (COMPLETA: con la ventana vertical; ui4g.asm)
                jp og_uewant            ; OVG_UEWANT (+27): ue_want: la linea del verbo si se dibuja, 0 si no (ui4g.asm)
                jp og_ueerase           ; OVG_UEERASE (+30): ue_erase (ui4g.asm)
                jp og_uestrip           ; OVG_UESTRIP (+33): franjas de lo que se acaba de dibujar (COMPLETA; ui4g.asm)
                jp og_ueall             ; OVG_UEALL (+36): borra todo lo dibujado (ui4g.asm)
                jp og_cpltick           ; OVG_CPLTICK (+39): una vez por fotograma en la COMPLETA (ui4g.asm)

; ---------------------------------------------------------------- entrada
og_menu:        ld hl,(VARS+100)        ; VAR_MAINMENU_KEY (variable 50): 0 = el menu esta desactivado
                ld a,h
                or l
                ret z
                push bc
                push de
                push ix
                push iy
                ld a,(WINPG)
                ld c,a
                ld a,OVW_PAGE
                call map_phys           ; la ventana de datos pasa a la pagina de trabajo (conserva BC)
                ld a,c
                ld (og_win),a
                ld a,(mm_vis)
                ld (og_msgp),a
                call sc_hide_sprites    ; los actores son sprites: se verian encima del recuadro
                xor a                   ; sin scroll fino mientras dura el menu: solo mueve las filas de la sala (lineas 0-143) y partiria el recuadro
                ld (2090),a
                ld a,(CURROOM)
                or a
                ld a,0
                jr nz,om_r
                inc a                   ; sala 0: no se puede guardar (saveload.cpp: canWriteGame)
om_r:           ld (og_nosave),a
                call kbd_scan
                ld a,c
                rrca
                or b
                ld (og_kp),a            ; lo que esta pulsado ahora (SHIFT + S) no cuenta como tecla nueva
                call ms_poll
                ld (og_bp),a
                xor a
                ld (og_mode),a
                ld (og_sel),a
                ld (og_pg),a
                call og_main_draw
og_loop:        call wait_vs
                call og_cursor
                call og_input
                or a
                jr z,og_loop
                ld c,a                  ; C = suceso, B = caracter
                ld a,(og_mode)
                or a
                jp nz,og_evl
; ---- pagina principal
                ld a,c
                cp EV_UP
                jr z,em_up
                cp EV_DOWN
                jr z,em_down
                cp EV_OK
                jr z,em_ok
                cp EV_ESC
                jp z,og_done
                cp EV_CHAR
                jr z,em_char
                cp EV_CLICK
                jr z,em_click
                jp og_loop
em_up:          ld a,(og_sel)
                or a
                jr nz,em_u1
                ld a,3
em_u1:          dec a
                jr em_set
em_down:        ld a,(og_sel)
                inc a
                cp 3
                jr c,em_set
                xor a
em_set:         ld c,a
                ld a,(og_sel)
                ld d,a
                ld a,c
                ld (og_sel),a
                ld a,d
                call og_mrow
                ld a,(og_sel)
                call og_mrow
                jp og_loop
em_char:        ld a,b
                ld c,0
                cp 's'
                jr z,em_k
                inc c
                cp 'l'
                jr z,em_k
                inc c
                cp 'p'
                jp nz,og_loop
em_k:           ld a,c
                ld (og_sel),a
em_ok:          ld a,(og_sel)
                or a
                jr z,em_lst
                dec a
                jp nz,og_done           ; Play
                ld a,2
                jr em_go
em_lst:         ld a,1
em_go:          ld (og_mode),a
                xor a
                ld (og_sel),a
                ld (og_pg),a
                call og_list_draw
                jp og_loop
em_click:       ld hl,og_mrows
                ld c,0
em_cl:          ld a,(hl)
                dec a
                ld d,a
                ld a,(cur_y)
                sub d
                cp 10
                jr c,em_hit
                inc hl
                inc c
                ld a,c
                cp 3
                jr c,em_cl
                jp og_loop
em_hit:         jr em_k                 ; (C = la fila; A se rehace en em_k)

; ---- listas (guardar y cargar)
og_evl:         ld a,c
                cp EV_CLICK
                jp z,el_click
                push bc
                call og_title           ; un aviso anterior desaparece
                pop bc
                ld a,c
                cp EV_UP
                jr z,el_up
                cp EV_DOWN
                jr z,el_down
                cp EV_OK
                jp z,el_ok
                cp EV_ESC
                jp z,el_esc
                cp EV_CHAR
                jp z,el_char
                cp EV_BS
                jp z,el_bs
                cp EV_PGUP
                jr z,el_pgup
                cp EV_PGDN
                jr z,el_pgdn
                jp og_loop
el_up:          call og_idx
                or a
                jp z,og_loop
                dec a
                jr el_go
el_down:        call og_idx
                cp 30
                jp nc,og_loop
                inc a
; A = la ranura nueva (0-30): misma pagina: dos filas; otra: la pagina entera
el_go:          ld c,a
                ld a,(og_pg)
                ld b,a
                ld a,c
                rrca
                rrca
                rrca
                and 31
                cp b
                jr nz,el_page
                ld a,(og_sel)
                ld d,a
                ld a,c
                and 7
                ld (og_sel),a
                push de
                call og_selchg
                pop de
                ld a,d
                call og_lrow
                ld a,(og_sel)
                call og_lrow
                jp og_loop
el_page:        ld (og_pg),a
                ld a,c
                and 7
                ld (og_sel),a
                call og_list_draw
                jp og_loop
el_pgup:        ld a,(og_pg)
                or a
                jp z,og_loop
                dec a
                jr el_pg
el_pgdn:        ld a,(og_pg)
                cp 3
                jp nc,og_loop
                inc a
el_pg:          ld (og_pg),a
                cp 3
                jr nz,el_pd
                ld a,(og_sel)
                cp 7
                jr c,el_pd
                ld a,6                  ; la ultima pagina tiene 7 ranuras
                ld (og_sel),a
el_pd:          call og_list_draw
                jp og_loop
el_char:        ld a,(og_mode)
                cp 1
                jp nz,og_loop
                ld a,(og_len)
                cp 24
                jp nc,og_loop
                ld e,a
                ld d,0
                ld hl,og_edit
                add hl,de
                ld (hl),b
                inc hl
                ld (hl),0
                inc a
                ld (og_len),a
                jr el_row
el_bs:          ld a,(og_mode)
                cp 1
                jp nz,og_loop
                ld a,(og_len)
                or a
                jp z,og_loop
                dec a
                ld (og_len),a
                ld e,a
                ld d,0
                nop                     ; que ese ld hl no caiga en $0207 (trampa de cinta de EightyOne; ..\TOOLS\chk_traps.py)
                ld hl,og_edit
                add hl,de
                ld (hl),0
el_row:         ld a,(og_sel)
                call og_lrow
                jp og_loop
el_esc:         ld a,(og_mode)          ; vuelve a la principal con la entrada de la que venia marcada
                dec a
                ld (og_sel),a
                xor a
                ld (og_mode),a
                call og_main_draw
                jp og_loop
el_ok:          ld a,(og_mode)
                cp 1
                jp z,do_save
                jp do_load
el_click:       ld a,(cur_y)
                cp 140
                jr c,ec_rows
                cp 154
                jp nc,og_loop
                ld a,(cur_x)            ; los cuatro botones: Prev, Next, OK y Cancel
                cp 24
                jp c,og_loop
                cp 72
                jp c,el_pgup
                cp 120
                jp c,el_pgdn
                cp 168
                jp c,el_ok
                cp 236
                jp c,el_esc
                jp og_loop
ec_rows:        sub 45
                jp c,og_loop
                ld b,0
ec_d:           sub 12
                jr c,ec_f
                inc b
                jr ec_d
ec_f:           ld a,b                  ; B = fila
                cp 8
                jp nc,og_loop
                ld c,a
                call og_nrows
                ld d,a
                ld a,c
                cp d
                jp nc,og_loop
                ld a,(cur_x)
                cp 24
                jp c,og_loop
                cp 232
                jp nc,og_loop
                ld a,(og_sel)
                cp c
                jr nz,ec_s
                ld a,(og_mode)          ; Load: la fila ya elegida, otra vez = OK
                cp 2
                jp z,el_ok
                jp og_loop
ec_s:           ld a,(og_pg)
                add a,a
                add a,a
                add a,a
                add a,c
                jp el_go

; ---------------------------------------------------------------- guardar y cargar
do_save:        ld a,(og_nosave)
                or a
                jr nz,ds_fail
                ld a,(og_len)
                or a
                jr nz,ds_ok
                ld hl,t_must
                ld a,$0A
                call og_msg
                jp og_loop
ds_ok:          ld hl,t_saving
                ld de,og_edit
                call og_msgn
                call og_wait
                ld hl,og_edit
                ld de,OG_SLNM
                ld bc,32
                ldir
                call og_idx
                inc a
                or $80                  ; la orden "guardar" de sl_main
                ld c,a
                call og_sl
                ld a,h
                or l
                jp z,og_done            ; 0 = guardada
ds_fail:        ld hl,t_nosave
                ld a,$0A
                call og_msg
                jp og_loop
do_load:        ld a,(og_sel)
                ld e,a
                ld d,0
                ld hl,og_ex
                add hl,de
                ld a,(hl)
                or a
                jr z,dl_fail
                ld a,(og_sel)
                call og_rowname
                nop                     ; que no caiga un CALL en $02FF (trampa de cinta de EightyOne; ..\TOOLS\chk_traps.py)
                ex de,hl
                ld hl,t_loading
                call og_msgn
                call og_wait
                call og_idx
                inc a
                or $40                  ; cargar
                ld c,a
                ld a,(og_win)
                call map_phys           ; la ventana de datos como estaba: sl_load rehace el estado
                ld hl,OVC_SLOAD
                call call_ovc
                ld a,h
                or a
                jr nz,dl_bad
                ld a,l
                cp 3
                jp z,og_loaded
dl_bad:         ld a,OVW_PAGE
                call map_phys
dl_fail:        ld hl,t_noload
                ld a,$0A
                call og_msg
                jp og_loop

; C = el byte a del opcode (orden + ranura) -> HL = el resultado de sl_main (guardar: 0 bien, 2 mal)
og_sl:          ld a,(og_win)
                call map_phys
                ld hl,OVC_SLOAD
                call call_ovc
                push hl
                ld a,OVW_PAGE
                call map_phys
                pop hl
                ret

; ---------------------------------------------------------------- salir
; sin cargar: la pantalla vuelve a ser la de la sala
og_done:        ld a,(og_msgp)
                push af
                call og_release
                ld a,(og_win)
                call map_phys           ; (las variables del menu ya no se ven)
                ld a,(hv_cam)
                add a,BX0
                ld c,a                  ; C = primera columna
                ld a,(hv_cam)
                add a,BX1
                ld b,a                  ; B = ultima columna
                ld a,(hv_ytop)
                ld l,a
                add a,BY0
                ld d,a                  ; D = primera linea (de la sala)
                ld a,l
                add a,BY1+1
                jr nc,od_y
                ld a,255
od_y:           ld e,a                  ; E = la linea siguiente a la ultima
                ld a,c
                call ov_mark
                ld a,(hv_ymax)          ; lo que queda por debajo de la sala (no la recompone nadie; la interfaz de las lineas 144-191 se repinta aparte): a negro
                cp BY1+1
                jr nc,od_z
                cp BY0
                jr nc,od_z0
                ld a,BY0
od_z0:          ld c,a
                ld l,a
                ld h,0
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                ld de,HR_BM+BX0
                add hl,de
                ld a,BY1+1
                sub c
                ld c,a                  ; C = lineas
od_zl:          push hl
                ld b,BX1-BX0+1
                xor a
od_zb:          ld (hl),a
                inc hl
                djnz od_zb
                pop hl
                push hl
                ld a,h
                add a,$20
                ld h,a
                ld b,BX1-BX0+1
                xor a
od_za:          ld (hl),a
                inc hl
                djnz od_za
                pop hl
                ld de,32
                add hl,de
                dec c
                jr nz,od_zl
od_z:
                pop af
                or a
                jr z,od_t
                ld a,1
                ld (mm_pend),a          ; el mensaje del juego que estaba en pantalla se dibuja otra vez
od_t:           ld a,(hv_fine)
                ld (2090),a             ; el scroll fino de antes del menu (tras cargar lo pone sl_load)
                jr og_tail
; tras cargar una partida: la pantalla ya la rehizo sl_load
og_loaded:      call og_release
og_tail:        ld a,255
                ld (UIEV),a
                ld a,1
                ld (ui_dirty),a         ; la interfaz (verbos, frase, inventario) se repinta
                ld hl,(aq_stamp)
                inc hl
                ld (aq_stamp),hl        ; los actores vuelven a escribir sus sprites
                xor a
                ld (ik_prev),a
                ld (ib_prev),a
                pop iy
                pop ix
                pop de
                pop bc
                ret

; espera (como mucho 100 fotogramas) a que se suelten las teclas y el raton
og_release:     ld b,100
or_l:           push bc
                call wait_vs
                call ms_poll
                and $30
                push af
                call kbd_scan
                pop af
                or b
                pop bc
                ret z
                djnz or_l
                ret

og_wait:        ld b,30
ow_l:           push bc
                call wait_vs
                pop bc
                djnz ow_l
                ret

; ---------------------------------------------------------------- entrada
og_cursor:      ld a,63                 ; el cursor (sprite 63) siempre a la vista
                ld (2100),a
                ld a,1
                ld (2101),a
                ld a,(cur_x)
                add a,32
                ld l,a
                ld a,0
                adc a,0
                ld h,a
                ld (2102),hl
                ld a,(cur_y)
                add a,32
                ld (2104),a
                ret

; A = suceso (0 ninguno) y B = la tecla
og_input:       call ms_poll            ; A = botones (bit 4 izquierdo, bit 5 derecho); mueve cur_x y cur_y
                ld c,a
                ld a,(og_bp)
                ld b,a
                ld a,c
                ld (og_bp),a
                ld a,b
                cpl
                and c
                ld e,a                  ; E = botones recien pulsados
                push de
                call kbd_scan           ; B = tecla, C = SHIFT (usa D y E)
                pop de
                ld a,c
                rrca
                or b                    ; bit 7 = SHIFT
                ld hl,og_kp
                ld d,(hl)
                ld (hl),a
                ld c,a
                bit 5,e
                ld a,EV_ESC
                ret nz
                bit 4,e
                ld a,EV_CLICK
                ret nz
                ld a,c
                cp d
                jr z,oi_none
                and $7F
                jr z,oi_none
                ld b,a
                bit 7,c
                jr nz,oi_sh
                ld a,b
                cp 13
                ld a,EV_OK
                ret z
                ld a,(og_mode)
                cp 1
                jr z,oi_ch              ; (al editar un nombre Q y A son letras)
                ld a,b
                cp 'q'
                ld a,EV_UP
                ret z
                ld a,b
                cp 'a'
                ld a,EV_DOWN
                ret z
oi_ch:          ld a,EV_CHAR
                ret
oi_sh:          ld a,b
                cp ' '
                ld a,EV_ESC
                ret z
                ld a,b
                cp '7'
                ld a,EV_UP
                ret z
                ld a,b
                cp '6'
                ld a,EV_DOWN
                ret z
                ld a,b
                cp '5'
                ld a,EV_PGUP
                ret z
                ld a,b
                cp '8'
                ld a,EV_PGDN
                ret z
                ld a,b
                cp '0'
                ld a,EV_BS
                ret z
oi_none:        xor a
                ret

; ---------------------------------------------------------------- paginas
og_main_draw:   call og_box
                ld hl,t_menu
                ld c,84
                ld b,36
                ld a,$0E
                call og_put
                xor a
                call og_mrow
                ld a,1
                call og_mrow
                ld a,2
                call og_mrow
                ld hl,t_build           ; la marca de compilacion (V3/TOOLS/gen_build.py)
                ld b,134
                ld c,72
                ld a,$07
                call og_put
                ld hl,t_help1
                ld b,152
                ld c,30
                ld a,$07
                jp og_put

; A = entrada (0-2) de la pagina principal
og_mrow:        ld c,a
                ld e,a
                ld d,0
                ld hl,og_mrows
                add hl,de
                ld b,(hl)               ; B = linea
                ld a,(og_sel)
                cp c
                ld a,$0F
                jr nz,mr1
                ld a,$F0
mr1:            ld (og_att),a
                push bc
                ld c,a
                ld a,b
                ld d,9
                ld e,22
                call og_bar
                pop bc
                ld hl,og_mstr
                ld a,c
                add a,a
                ld e,a
                ld d,0
                add hl,de
                ld e,(hl)
                inc hl
                ld d,(hl)
                ex de,hl
                ld c,100
                ld a,(og_att)
                jp og_put
og_mrows:       defb 72,92,112
og_mstr:        defw t_save,t_load,t_play

og_list_draw:   call og_box
                call og_title
                call og_readpage
                call og_selchg
                xor a
                ld (og_lc),a
ld_r:           call og_nrows
                ld c,a
                ld a,(og_lc)
                cp c
                jr nc,ld_b
                call og_lrow
                ld hl,og_lc
                inc (hl)
                jr ld_r
ld_b:           ld hl,t_prev
                ld c,28
                ld b,142
                ld a,$0F
                call og_put
                ld hl,t_next
                ld c,76
                ld b,142
                ld a,$0F
                call og_put
                ld hl,t_ok
                ld c,124
                ld b,142
                ld a,$0F
                call og_put
                ld hl,t_cancel
                ld c,172
                ld b,142
                ld a,$0F
                call og_put
                ld hl,t_help2
                ld c,30
                ld b,156
                ld a,$07
                jp og_put

; la linea del titulo: "Save" / "Load" y la pagina
og_title:       ld a,$0F
                call og_clrtitle
                ld a,(og_mode)
                cp 1
                ld hl,t_save
                jr z,ot_1
                ld hl,t_load
ot_1:           ld c,30
                ld b,32
                ld a,$0E
                call og_put
                ld hl,t_page
                ld c,170
                ld b,32
                ld a,$07
                call og_put
                ld a,(og_pg)
                add a,'1'
                jp og_char

og_clrtitle:    ld c,a
                ld a,32
                ld d,3
                ld e,28
                jp og_bar

; HL = texto, A = atributo: un aviso en la linea del titulo
og_msg:         push hl
                push af
                ld a,$0F
                call og_clrtitle
                pop af
                pop hl
                ld c,30
                ld b,32
                jp og_put

; HL = texto, DE = nombre: "texto'nombre'"
og_msgn:        push hl
                push de
                ld a,$0F
                call og_clrtitle
                pop de
                pop hl
                push de
                ld c,30
                ld b,32
                ld a,$0E
                call og_put
                pop hl
                call og_str
                ld a,39                 ; '
                jp og_char

; la lista: filas de la pagina en curso
og_nrows:       ld a,(og_pg)
                cp 3
                ld a,8
                ret nz
                ld a,7                  ; 31 ranuras: la ultima pagina tiene 7
                ret

og_idx:         ld a,(og_pg)            ; ranura elegida (0-30)
                add a,a
                add a,a
                add a,a
                ld b,a
                ld a,(og_sel)
                add a,b
                ret

og_slotno:      ld b,a                  ; A = fila -> A = ranura (1-31)
                ld a,(og_pg)
                add a,a
                add a,a
                add a,a
                add a,b
                inc a
                ret

og_rowname:     ld l,a                  ; A = fila -> HL = su nombre
                ld h,0
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                ld de,og_nm
                add hl,de
                ret

; al cambiar de fila en Guardar el nombre que se edita es el de la nueva
og_selchg:      ld a,(og_mode)
                cp 1
                ret nz
                ld a,(og_sel)
                call og_rowname
                ld de,og_edit
                ld bc,32
                ldir
                ld hl,og_edit
                ld b,0
le_l:           ld a,(hl)
                or a
                jr z,le_d
                inc hl
                inc b
                jr le_l
le_d:           ld a,b
                ld (og_len),a
                ret

; A = fila: una fila de la lista (marcada si es la elegida)
og_lrow:        ld (og_ri),a
                ld c,a
                add a,a
                add a,c
                add a,a
                add a,a
                add a,46                ; linea = 46 + 12 * fila
                ld (og_y),a
                ld a,(og_sel)
                cp c
                ld a,$0F
                jr nz,lr1
                ld a,$F0
lr1:            ld (og_att),a
                ld c,a
                ld a,(og_y)
                ld d,3
                ld e,28
                call og_bar
                ld a,(og_ri)
                call og_slotno
                ld hl,0
                ld (og_x),hl
                ld c,a
                ld a,30
                ld (og_x),a
                ld a,c
                call og_num
                ld a,'.'
                call og_char
                ld a,56
                ld (og_x),a
                ld a,(og_ri)
                ld c,a
                ld a,(og_sel)
                cp c
                jr nz,lr_n
                ld a,(og_mode)
                cp 1
                jr nz,lr_n
                ld hl,og_edit           ; Guardar: el nombre que se edita y el cursor
                call og_str
                ld a,(og_len)
                cp 24
                ret nc
                ld a,'_'
                jp og_char
lr_n:           ld a,(og_ri)
                call og_rowname
                jp og_str

; A = numero (0-99) a dos cifras (sin cero a la izquierda)
og_num:         ld b,0
on_t:           cp 10
                jr c,on_o
                sub 10
                inc b
                jr on_t
on_o:           push af
                ld a,b
                or a
                jr z,on_b
                add a,'0'
                call og_char
                jr on_u
on_b:           ld hl,(og_x)
                ld de,6
                add hl,de
                ld (og_x),hl
on_u:           pop af
                add a,'0'
                jp og_char

; ---------------------------------------------------------------- partidas guardadas
og_mkname:      ld hl,og_tpl            ; og_fn = "SAVEnn.SAV" (nn = og_slot)
                ld de,og_fn
                ld bc,11
                ldir
                ld a,(og_slot)
                ld b,'0'-1
mk_t:           inc b
                sub 10
                jr nc,mk_t
                add a,10+'0'
                ld hl,og_fn+4
                ld (hl),b
                inc hl
                ld (hl),a
                ret
og_tpl:         defb "SAVE00.SAV",0
og_magic:       defb "SCV3"

; los nombres de las ranuras de la pagina (cabecera de cada SAVEnn.SAV: 18 bytes y el nombre de 32) y si la partida es de este juego y de este idioma
og_readpage:    ld hl,og_ex
                ld de,og_ex+1
                ld bc,7
                ld (hl),0
                ldir
                ld hl,og_nm
                ld de,og_nm+1
                ld bc,255
                ld (hl),0
                ldir
                xor a
                ld (og_rc),a
rp_l:           call og_nrows
                ld c,a
                ld a,(og_rc)
                cp c
                ret nc
                call og_slotno
                ld (og_slot),a
                call og_mkname
                ld hl,og_fn
                call f_open
                cp $FF
                jr z,rp_n
                ld (og_h),a
                ld hl,og_hdr
                ld de,og_hdr+1
                ld bc,49
                ld (hl),0
                ldir
                ld a,(og_h)
                ld hl,og_hdr
                ld bc,50
                call f_read_n
                ld a,(og_h)
                call f_close
                ld hl,og_hdr
                ld de,og_magic
                ld b,4
rp_c:           ld a,(de)
                cp (hl)
                jr nz,rp_n
                inc hl
                inc de
                djnz rp_c
                ld a,(og_hdr+5)         ; juego
                ld hl,ld_hdr+15
                cp (hl)
                jr nz,rp_n
                ld a,(og_hdr+6)         ; idioma
                ld hl,ld_hdr+7
                cp (hl)
                jr nz,rp_n
                ld a,(og_rc)
                ld e,a
                ld d,0
                ld hl,og_ex
                add hl,de
                ld (hl),1
                ld a,(og_rc)
                call og_rowname
                ex de,hl
                ld hl,og_hdr+18
                ld bc,31
                ldir
                xor a
                ld (de),a
rp_n:           ld hl,og_rc
                inc (hl)
                jp rp_l

; ---------------------------------------------------------------- dibujo
; el recuadro (lineas BY0-BY1, bytes BX0-BX1): a negro, borde blanco
og_box:         ld hl,HR_BM+BY0*32+BX0
                ld c,BY1-BY0+1
ob_l:           push hl
                ld b,BX1-BX0+1
                xor a
ob_b:           ld (hl),a
                inc hl
                djnz ob_b
                pop hl
                push hl
                ld a,h
                add a,$20               ; HR_ATT = HR_BM + $2000
                ld h,a
                ld b,BX1-BX0+1
                ld a,$0F
ob_a:           ld (hl),a
                inc hl
                djnz ob_a
                pop hl
                ld de,32
                add hl,de
                dec c
                jr nz,ob_l
                ld hl,HR_BM+BY0*32+BX0
                ld b,BX1-BX0+1
                ld a,$FF
ob_t:           ld (hl),a
                inc hl
                djnz ob_t
                ld hl,HR_BM+BY1*32+BX0
                ld b,BX1-BX0+1
ob_u:           ld (hl),a
                inc hl
                djnz ob_u
                ld hl,HR_BM+(BY0+1)*32+BX0
                ld b,BY1-BY0-1
ob_s:           ld (hl),$80
                push hl
                ld de,BX1-BX0
                add hl,de
                ld (hl),$01
                pop hl
                ld de,32
                add hl,de
                djnz ob_s
                ret

; una barra de 10 lineas (la linea de texto A y la de encima) de los bytes D a E: bitmap a 0 y atributo C
og_bar:         dec a
                ld l,a
                ld h,0
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                ld a,h
                add a,$A0
                ld h,a
                ld a,l
                add a,d
                ld l,a
                jr nc,oq_1
                inc h
oq_1:           ld a,e
                sub d
                inc a
                ld d,a                  ; D = bytes
                ld e,10
oq_l:           push hl
                ld b,d
                xor a
oq_b:           ld (hl),a
                inc hl
                djnz oq_b
                pop hl
                push hl
                ld a,h
                add a,$20
                ld h,a
                ld b,d
                ld a,c
oq_a:           ld (hl),a
                inc hl
                djnz oq_a
                pop hl
                ld a,l
                add a,32
                ld l,a
                jr nc,oq_n
                inc h
oq_n:           dec e
                jr nz,oq_l
                ret

; HL = texto, C = x, B = linea, A = atributo
og_put:         ld (og_att),a
                ld a,c
                ld (og_x),a
                xor a
                ld (og_x+1),a
                ld a,b
                ld (og_y),a
og_str:         ld a,(hl)
                or a
                ret z
                inc hl
                push hl
                call og_char
                pop hl
                jr og_str

; A = caracter: la letra de la fuente del juego en (og_x, og_y) con el atributo og_att; og_x avanza
og_char:        cp 128
                ret nc
                ld l,a
                ld h,0
                ld d,h
                ld e,a
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,de               ; * 9: avance y 8 filas
                ld de,og_font
                add hl,de
                ld a,(hl)
                or a
                ret z
                push af
                inc hl
                push hl
                pop iy
                ld hl,(og_x)
                ld a,h
                or a
                jr nz,oc_adv            ; a partir de x = 256 no se dibuja
                ld a,l
                and 7
                ld (og_sh),a
                ld a,l
                rrca
                rrca
                rrca
                and 31
                ld (og_col),a
                ld a,(og_y)
                ld l,a
                ld h,0
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                ld a,h
                add a,$A0
                ld h,a
                ld a,(og_col)
                add a,l
                ld l,a
                jr nc,oc_1
                inc h
oc_1:           ld b,8
oc_row:         ld a,(iy+0)
                inc iy
                or a
                jr z,oc_nx
                ld d,a
                ld e,0
                ld a,(og_sh)
                or a
                jr z,oc_s0
                ld c,a
oc_sh:          srl d
                rr e
                dec c
                jr nz,oc_sh
oc_s0:          ld a,d
                or a
                call nz,oc_put
                ld a,e
                or a
                jr z,oc_nx
                ld a,(og_col)
                cp 31
                jr nc,oc_nx
                inc hl
                ld a,e
                call oc_put
                dec hl
oc_nx:          ld de,32
                add hl,de
                djnz oc_row
oc_adv:         pop af
                ld e,a
                ld d,0
                ld hl,(og_x)
                add hl,de
                ld (og_x),hl
                ret
oc_put:         or (hl)
                ld (hl),a
                push hl
                ld a,h
                add a,$20
                ld h,a
                ld a,(og_att)
                ld (hl),a
                pop hl
                ret

; ---------------------------------------------------------------- textos (en ingles, como el menu original)
t_menu:         defb "MONKEY ISLAND",0
t_save:         defb "Save",0
t_load:         defb "Load",0
t_play:         defb "Play",0
t_page:         defb "Page ",0
t_prev:         defb "Prev",0
t_next:         defb "Next",0
t_ok:           defb "OK",0
t_cancel:       defb "Cancel",0
t_saving:       defb "Saving '",0
t_loading:      defb "Loading '",0
t_must:         defb "You must name your SAVE",0
t_nosave:       defb "Game not saved",0
t_noload:       defb "Game not loaded",0
t_help1:        defb "Q/A move  ENTER ok  SHIFT+SPC back",0
t_help2:        defb "SHIFT 7/6 move  5/8 page  0 del",0
                include "buildinfo.inc" ; generado por compila_scumm.bat en la carpeta del montaje
                include "ui4vars.inc"
                include "ui4g.asm"
og_font:        incbin "font4.bin"      ; V4/TOOLS/gen_font4.py: 128 caracteres x (avance + 8 filas)
ovg_code_end:
                IF $ > $2000
                defb EL_OVERLAY_G_NO_CABE_EN_8_KB
                ENDIF
                ENDIF
