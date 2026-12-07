; =====================================================================
;  ovd_patch.asm - parches de fondo de la sala (V4, M3-6 y M3-8 H4; SCUMM/V4/PLAN_M3.md "Piratas de la sala $1C" y "H4: parches de fondo"). Se incluye desde ovld.asm (overlay D).
;
;  El ROOMnn.GFX puede llevar al final parches (V4/TOOLS/gfx_patch.py): columnas de la sala con franjas de 8x1 ya compuestas con un actor que no cabe en los sprites.
;  +14 de la cabecera del .GFX = desplazamiento de la tabla de parches (0: no hay). Tabla: u8 n; n entradas de 7 B:
;     traje, fotograma (255 = cualquiera), contador minimo, contador maximo (ACCNT del actor: el paso de la animacion), grupo (0-3; + 128: el parche lleva al actor
;     entero y no se dibuja con sprites, solo en esta sala), desplazamiento del parche (u16)
;  Un parche: u8 columnas; por columna u8 columna de la sala, u8 primera linea, u8 lineas n, n bytes de bitmap y n de atributos. Los parches de un mismo grupo cubren
;  la misma region (compuesta cada uno con el fondo limpio): aplicar uno sustituye al anterior. aq_pg[grupo] guarda el ultimo aplicado + 1 para no repetirlo cada fotograma.
;  ovd_patch (que llama la pasada 1 de ovd_act.asm por cada actor con aq_pk = traje, fotograma, contador) copia el parche de la entrada que coincide sobre las
;  paginas de la sala (como ov_bake) y marca las columnas sucias para que hr_objupd las recomponga. Sin deshacer: al recargar la sala vuelve el fondo limpio.
; =====================================================================
PT              equ HR_BM+$1900         ; (HR_RECTS: solo la usa hr_objupd, no a la vez que esto)
pt_off          equ PT+0                ; palabra: lo siguiente por leer del parche
pt_c            equ PT+2                ; columna, primera linea, lineas (se leen de golpe: 3 bytes seguidos)
pt_y0           equ PT+3
pt_n            equ PT+4
pt_cnt          equ PT+5
pt_min          equ PT+6
pt_max          equ PT+7
pt_tab          equ PT+16               ; la tabla (hasta 8 entradas: 1 + 56 B)

; hr_fcopy deja una pagina de la sala en la ventana de datos: TODA salida tiene que devolver la que habia (hr_unmap). Desde M3-8 H4 (477b107) esto se llama por
; cada actor y cada fotograma y casi siempre sale sin aplicar nada: sin el hr_unmap, los actores siguientes se dibujaban con la ventana equivocada (sala $1C sin sprites).
ovd_patch:      ld a,(aq_pat)
                cp 1
                ret z                   ; la sala no lleva parches (aun no se ha mapeado nada)
                call op_main
                jp hr_unmap

op_main:        ld a,(aq_pat)
                or a
                jr nz,op_tab
                ld hl,14                ; primera vez en la sala: lleva tabla?
                ld de,pt_off
                ld bc,2
                call hr_fcopy
                ld hl,(pt_off)
                ld a,h
                or l
                ld a,1
                jr z,op_set
                ld hl,aq_pg
                xor a
                ld (hl),a
                inc hl
                ld (hl),a
                inc hl
                ld (hl),a
                inc hl
                ld (hl),a
                ld a,2
op_set:         ld (aq_pat),a
                cp 1
                ret z
op_tab:         ld hl,14
                ld de,pt_off
                ld bc,2
                call hr_fcopy
                ld hl,(pt_off)
                ld de,pt_tab
                ld bc,1
                call hr_fcopy
                ld a,(pt_tab)
                or a
                ret z
                ld l,a                  ; n * 7 = n * 8 - n
                ld h,0
                ld d,h
                ld e,l
                add hl,hl
                add hl,hl
                add hl,hl
                or a
                sbc hl,de
                ld b,h
                ld c,l
                ld hl,(pt_off)
                inc hl
                ld de,pt_tab+1
                call hr_fcopy
                ld hl,pt_tab+1
                ld a,(pt_tab)
                ld b,a
                ld c,0                  ; C = indice de la entrada
op_l:           push hl
                ld a,(aq_pk)
                cp (hl)
                jr nz,op_n
                inc hl
                ld a,(hl)
                cp 255
                jr z,op_f
                ld e,a
                ld a,(aq_pk+1)
                cp e
                jr nz,op_n
op_f:           inc hl
                ld a,(aq_pk+2)
                cp (hl)
                jr c,op_n               ; contador < minimo
                inc hl
                ld e,(hl)
                cp e
                jr z,op_m
                jr nc,op_n              ; contador > maximo
op_m:           inc hl
                ld a,(hl)               ; grupo (bit 7: el parche lleva al actor entero, que no se dibuja con sprites: aq_pk = 0 para aq_patch de ovd_act.asm)
                bit 7,a
                jr z,op_g
                and 3
                ld e,a
                xor a
                ld (aq_pk),a
                ld a,e
op_g:
                inc hl
                ld e,(hl)
                inc hl
                ld d,(hl)               ; DE = desplazamiento del parche
                pop hl                  ; (la entrada ya no hace falta)
                add a,aq_pg mod 256
                ld l,a
                ld h,aq_pg / 256
                ld a,c
                inc a
                cp (hl)
                ret z                   ; ya es el que esta puesto
                ld (hl),a
                ex de,hl
                jr op_apply
op_n:           pop hl
                ld de,7
                add hl,de
                inc c
                djnz op_l
                ret

op_apply:       ld (pt_off),hl          ; HL = el parche
                ld de,pt_cnt
                ld bc,1
                call hr_fcopy
                ld hl,(pt_off)
                inc hl
                ld (pt_off),hl
                ld a,255
                ld (pt_min),a
                xor a
                ld (pt_max),a
pp_l:           ld a,(pt_cnt)
                or a
                jp z,pp_m
                dec a
                ld (pt_cnt),a
                ld hl,(pt_off)
                ld de,pt_c
                ld bc,3
                call hr_fcopy
                ld hl,(pt_off)
                ld bc,3
                add hl,bc
                ld (pt_off),hl
                ld a,(pt_n)             ; el bitmap -> HR_COLBUF
                ld c,a
                ld b,0
                ld de,HR_COLBUF
                call hr_fcopy
                ld a,(pt_n)
                ld c,a
                ld b,0
                ld hl,(pt_off)
                add hl,bc
                ld (pt_off),hl
                ld de,HR_CATT           ; los atributos -> HR_CATT
                call hr_fcopy
                ld a,(pt_n)
                ld c,a
                ld b,0
                ld hl,(pt_off)
                add hl,bc
                ld (pt_off),hl
                ld a,(pt_c)             ; la columna en las paginas de la sala
                ld l,a
                ld h,0
                ld (hv_w),hl
                call hr_coloff          ; HL = bitmap de la columna desde hv_ytop
                ld a,(hv_ytop)
                ld e,a
                ld d,0
                or a
                sbc hl,de               ; (desde la linea 0 del .GFX)
                ld a,(pt_y0)
                ld e,a
                ld d,0
                add hl,de               ; + la primera linea del parche
                ld a,h
                rlca
                rlca
                rlca
                and 7
                push hl
                call hr_map
                pop hl
                ld a,h
                and $1F
                or $20
                ld h,a                  ; HL = la posicion en la ventana
                push hl
                ex de,hl
                ld hl,HR_COLBUF
                ld a,(pt_n)
                ld c,a
                ld b,0
                ldir
                pop hl
                ld a,(hv_lines)
                ld e,a
                ld d,0
                add hl,de
                ex de,hl
                ld hl,HR_CATT
                ld a,(pt_n)
                ld c,a
                ld b,0
                ldir
                ld a,(pt_c)
                ld hl,pt_min
                cp (hl)
                jr nc,pp_a
                ld (hl),a
pp_a:           ld hl,pt_max
                cp (hl)
                jp c,pp_l
                ld (hl),a
                jp pp_l
pp_m:           call hr_unmap
                ld a,(pt_max)
                ld b,a
                ld a,(pt_min)
                ld de,255               ; las lineas: todas
                ld d,0
                jp ov_mark
