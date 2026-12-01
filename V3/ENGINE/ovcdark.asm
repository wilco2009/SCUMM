; =====================================================================
;  ovcdark.asm - 10o: oscuridad y linterna (lights) en HiRes 8x1, en el overlay C (solo en el programa). Como ScummVM v3 (ScummEngine_v5):
;  - isLightOn: bit 1 de VAR_CURRENT_LIGHTS (LIGHTMODE_room_lights_on). Sin el la sala se ve negra (restoreBackground no copia el fondo);
;  - con el bit 2 (LIGHTMODE_flashlight_on) y sin el 1, scummLoop_handleActors llama a drawFlashlight: se ve una ventana de xStrips x yStrips
;    celdas (lights a, b, 1; 7 x 7 de entrada en v3/v4/v5) centrada en el PROTAGONISTA (derefActor(VAR_EGO): solo Zak y Maniac usan el raton),
;    con x & ~7 e y & ~1, recortada (desplazada) a la pantalla y al alto de la pantalla principal (vs->h = MAINH), con las esquinas redondeadas;
;  - los actores y el texto no se tocan (el texto se pinta despues en la pantalla de delante: aqui, dk_mask va antes de ov_apply).
;  Indy3 EGA pone lights 12 (linterna + colores de actor) en el ENCD de las salas 47, 60 y 66 y lights 11 en su EXCD.
;
;  Se oscurece con los ATRIBUTOS: papel y tinta a 0 (negro) en todo lo que queda fuera de la ventana; el bitmap no se toca. hr_makecol (hr.asm) llama a
;  dk_mask (OVC_DKMASK) con la columna ya compuesta, antes del texto, cuando hv_dark vale 1: cualquier dibujado (sala entera, objetos, columnas que
;  entran por el scroll) sale oscurecido. dk_frame (OVC_DARK), una vez por fotograma antes de cam_update y gd_update, pone hv_dark, calcula la ventana
;  y, si ha cambiado, vuelve a componer las columnas de la vieja y de la nueva (las de la pantalla); al encender o apagar la luz, la sala entera.
;  La ventana va en columnas del MUNDO (dk_w0): el scroll no la mueve. Verticalmente es exacta (atributos de 8x1: una linea); horizontalmente, por
;  columnas de 8 pixeles (con xStrips impar, ScummVM la empieza en media celda: aqui, la celda del protagonista en el centro).
;  Esquinas: el redondeo de v2/v3 EGA (v2FwdCurveData / v2BkwdCurveData, 8 x 8 pixeles) deja a oscuras mas de la mitad de la celda de la esquina en las
;  2 primeras lineas y en las 2 ultimas: en las columnas del borde se quitan DK_CRN lineas arriba y abajo (con 3 columnas o mas, como el v2 de dark.asm).
; =====================================================================
DK_CRN          equ 2
dk_ok           equ SV+82               ; 1: hay ventana (linterna encendida, sin luz de sala)
dk_w0           equ SV+83               ; palabra: primera columna del mundo de la ventana
dk_fy           equ SV+85               ; primera linea de la sala de la ventana (ya recortada a [0, MAINH - alto])
dk_xs           equ SV+86               ; columnas y celdas de alto
dk_ys           equ SV+87
dk_l0           equ SV+88               ; lineas de la ventana de la sala (0..W) con luz: [dk_l0, dk_l1); en las columnas del borde, [dk_e0, dk_e1)
dk_l1           equ SV+89
dk_e0           equ SV+90
dk_e1           equ SV+91
dk_pok          equ SV+92               ; lo que hay pintado: dk_ok, dk_w0, dk_fy, dk_xs y dk_ys de la ultima vez
dk_pw0          equ SV+93               ; palabra
dk_pfy          equ SV+95
dk_pxs          equ SV+96
dk_pys          equ SV+97
dk_lo           equ SV+98               ; columnas de pantalla a recomponer: [dk_lo, dk_hi]
dk_hi           equ SV+99

; OVC_DARK: una vez por fotograma (bucle principal, antes de cam_update y gd_update)
dk_frame:       ld hl,255               ; [dk_lo, dk_hi] vacio
                ld (dk_lo),hl
                ld a,(gf_have)
                or a
                jr nz,df_1
                ld (hv_dark),a          ; sin sala: nada a oscuras
                ret
df_1:           ld a,(hv_dark)
                ld c,a                  ; C = como esta pintada la sala
                ld hl,(VAR_CURRENT_LIGHTS)
                bit 1,l
                jr z,df_dark
                xor a                   ; con luz (isLightOn)
                ld (hv_dark),a
                ld (dk_ok),a
                or c
                jr z,df_rec
                jr df_full              ; estaba a oscuras: la sala entera con luz
df_dark:        ld a,1
                ld (hv_dark),a
                push bc
                call dk_win
                pop bc
                ld a,(hv_drawn)
                or a
                jr z,df_rec             ; la sala aun no se ha dibujado: se dibujara entera con esta ventana
                ld a,c
                or a
                jr nz,df_cmp
df_full:        ld a,(hv_drawn)
                or a
                jr z,df_rec
                ld a,1                  ; cambio de luces: _fullRedraw (gd_update la vuelve a pintar entera)
                ld (gd_pending),a
                ld (gd_full),a
                jr df_rec
df_cmp:         ld hl,dk_ok             ; si ha cambiado la ventana (dk_ok, dk_w0, dk_fy, dk_xs, dk_ys frente a lo pintado)
                ld de,dk_pok
                ld b,6
dc_l:           ld a,(de)
                cp (hl)
                jr nz,df_ch
                inc hl
                inc de
                djnz dc_l
                ret
df_ch:          ld a,(dk_pok)           ; las columnas de la vieja y de la nueva
                or a
                ld hl,(dk_pw0)
                ld a,(dk_pxs)
                call nz,dk_rng
                ld a,(dk_ok)
                or a
                ld hl,(dk_w0)
                ld a,(dk_xs)
                call nz,dk_rng
df_rec:         ld hl,dk_ok             ; lo que hay pintado pasa a ser esto
                ld de,dk_pok
                ld bc,6
                ldir
                ld hl,(dk_lo)           ; L = dk_lo, H = dk_hi
                ld a,h
                cp l
                ret c                   ; nada que recomponer
                ld a,l
df_l:           push af
                ld e,a
                ld d,0
                ld hl,(hv_cam)
                add hl,de
                ex de,hl
                call hr_makecol
                pop af
                push af
                call hr_put
                pop af
                ld hl,dk_hi
                cp (hl)
                jp nc,hr_unmap
                inc a
                jr df_l

; HL = primera columna del mundo, A = columnas: las suma (en columnas de pantalla, 0-31) a [dk_lo, dk_hi]
dk_rng:         ld de,(hv_cam)
                or a
                sbc hl,de
                push hl
                push af
                ld e,31
                call dk_cl
                ld hl,dk_lo
                cp (hl)
                jr nc,dr_1
                ld (hl),a
dr_1:           pop af
                pop hl
                dec a
                ld e,a
                ld d,0
                add hl,de
                ld e,31
                call dk_cl
                ld hl,dk_hi
                cp (hl)
                ret c
                ld (hl),a
                ret

; HL (con signo), E = maximo -> A en [0, E]
dk_cl:          bit 7,h
                jr nz,dl_0
                ld a,h
                or a
                ld a,e
                ret nz
                ld a,l
                cp e
                ret c
                ld a,e
                ret
dl_0:           xor a
                ret
; A - B, a 0 si sale negativo -> E
dk_sub:         sub b
                jr nc,ds_1
                xor a
ds_1:           ld e,a
                ret

; la ventana de la linterna (drawFlashlight): dk_ok (0: no hay), dk_w0, dk_fy, dk_xs, dk_ys y las lineas dk_l0, dk_l1, dk_e0, dk_e1
dk_win:         xor a
                ld (dk_ok),a
                ld hl,(VAR_CURRENT_LIGHTS)
                bit 2,l                 ; LIGHTMODE_flashlight_on
                ret z
                ld a,(fl_xs)
                xor 7
                ret z                   ; xStrips == 0 || yStrips == 0: no hay
                ld (dk_xs),a
                ld a,(fl_ys)
                xor 7
                ret z
                ld (dk_ys),a
                ld hl,(VAR_EGO)         ; derefActor(VAR_EGO)
                ld a,h
                or a
                ret nz
                ld a,l
                cp NACT
                ret nc
                push ix
                call actor_ix
                ld l,(ix+A_X)
                ld h,(ix+A_X+1)
                ld e,(ix+A_Y)
                ld d,(ix+A_Y+1)
                pop ix
                push de
                sra h                   ; columna del protagonista (x & ~7) / 8
                rr l
                sra h
                rr l
                sra h
                rr l
                ld a,(dk_xs)
                ld b,a
                srl a
                ld e,a
                ld d,0
                or a
                sbc hl,de               ; menos la mitad de la ventana
                ld de,(hv_cam)
                or a
                sbc hl,de               ; en columnas de pantalla, recortada a [0, 32 - xStrips]
                ld a,32
                call dk_sub
                call dk_cl
                ld l,a
                ld h,0
                ld de,(hv_cam)
                add hl,de
                ld (dk_w0),hl
                ld a,(dk_ys)
                add a,a
                add a,a
                ld c,a                  ; C = la mitad del alto en lineas
                add a,a
                ld b,a                  ; B = el alto
                pop hl                  ; y & ~1, menos la mitad del alto, recortada a [0, MAINH - alto]
                res 0,l
                ld e,c
                ld d,0
                or a
                sbc hl,de
                ld a,(MAINH)
                call dk_sub
                call dk_cl
                ld (dk_fy),a
                ld e,a                  ; las lineas de la ventana: linea de la sala - hv_ytop, recortadas a [0, W]
                ld d,0
                ld a,(hv_ytop)
                ld l,a
                ld h,d
                ex de,hl
                or a
                sbc hl,de               ; HL = primera (con signo)
                ld c,0
                ld de,dk_l0
                call dk_cw
                ld c,DK_CRN
                ld de,dk_e0
                call dk_cw
                ld c,b                  ; la siguiente a la ultima
                ld de,dk_l1
                call dk_cw
                ld a,b
                sub DK_CRN
                ld c,a
                ld de,dk_e1
                call dk_cw
                ld a,1
                ld (dk_ok),a
                ret
; (DE) = HL + C recortada a [0, W]; conserva HL y B
dk_cw:          push hl
                push de
                ld e,c
                ld d,0
                add hl,de
                ld a,(hv_wh)
                ld e,a
                call dk_cl
                pop de
                ld (de),a
                pop hl
                ret

; OVC_DKMASK: hr_makecol, con la columna del mundo hv_w compuesta en HR_COLBUF / HR_CATT y hv_dark = 1: los atributos de las lineas
; [0, W) que quedan fuera de la linterna, a 0 (negro)
dk_mask:        ld a,(dk_ok)
                or a
                jr z,dm_out             ; sin ventana: todo negro
                ld hl,(hv_w)
                ld de,(dk_w0)
                or a
                sbc hl,de               ; columna dentro de la ventana
                ld a,(dk_xs)
                ld b,a
                ld a,h
                or a
                jr nz,dm_out            ; a la izquierda (o muy a la derecha)
                ld a,l
                cp b
                jr nc,dm_out            ; a la derecha
                ld hl,(dk_l0)           ; L = dk_l0, H = dk_l1
                ld c,a
                ld a,b
                cp 3
                jr c,dm_go              ; las esquinas solo se quitan con 3 columnas o mas
                ld a,c
                or a
                jr z,dm_edge
                inc a
                cp b
                jr nz,dm_go
dm_edge:        ld hl,(dk_e0)           ; columna del borde: L = dk_e0, H = dk_e1
                jr dm_go
dm_out:         ld a,(hv_wh)            ; [W, W): todo negro
                ld l,a
                ld h,a
dm_go:          ld de,HR_CATT           ; [0, L): arriba
                ld a,l
                or a
                jr z,dm_b
                ld b,a
                xor a
dm_t:           ld (de),a
                inc e
                djnz dm_t
dm_b:           ld a,(hv_wh)            ; [H, W): abajo
                sub h
                ret z
                ret c
                ld b,a
                ld e,h
                xor a
dm_u:           ld (de),a
                inc e
                djnz dm_u
                ret
