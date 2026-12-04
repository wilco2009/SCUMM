; =====================================================================
;  ovd_patch.asm - parche de fondo de la sala (V4, M3-6; SCUMM/V4/PLAN_M3.md "Piratas de la sala $1C"). Se incluye desde ovld.asm (overlay D).
;
;  El ROOMnn.GFX puede llevar al final un parche (V4/TOOLS/gfx_patch.py): columnas de la sala con franjas de 8x1 ya compuestas con un actor fijo que no cabe
;  en los sprites. +14 de la cabecera del .GFX = desplazamiento del parche (0: no hay). Formato: u8 columnas; por columna u8 columna de la sala, u8 primera linea,
;  u8 lineas n, n bytes de bitmap y n de atributos. ovd_patch las copia sobre las paginas de la sala (como ov_bake) y marca las columnas sucias para que
;  hr_objupd las recomponga. Sin deshacer: al recargar la sala vuelve el fondo limpio.
; =====================================================================
PT              equ HR_BM+$1900         ; (HR_RECTS: solo la usa hr_objupd, no a la vez que esto)
pt_off          equ PT+0                ; palabra: lo siguiente por leer del parche
pt_c            equ PT+2                ; columna, primera linea, lineas (se leen de golpe: 3 bytes seguidos)
pt_y0           equ PT+3
pt_n            equ PT+4
pt_cnt          equ PT+5
pt_min          equ PT+6
pt_max          equ PT+7

ovd_patch:      ld hl,14
                ld de,pt_off
                ld bc,2
                call hr_fcopy
                ld hl,(pt_off)
                ld a,h
                or l
                ret z                   ; la sala no lleva parche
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
