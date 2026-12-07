; =====================================================================
;  ui4w.asm - M3-5: la fuente de la interfaz de Monkey (901.LFL, charset 1; V4/TOOLS/gen_font4.py) y la anchura de un nombre: lo usan la interfaz (ui4.asm, solo el
;  programa) y el rectangulo de los verbos (OVE_VWIDTH, tambien en el arnes). Incluido desde ovle.asm.
; =====================================================================
; B = bytes del nombre (UIBUF) -> DE = su anchura en pixeles (suma de los avances)
ue_width:       ld a,b                  ; sin bytes (un nombre vacio, p. ej. una cadena vacia de verbOps 20): anchura 0 (con B = 0 el djnz daria 256 vueltas)
                or a
                ld de,0
                ret z
                ld hl,UIBUF
xw_l:           ld a,(hl)
                inc hl
                cp $FF
                jr nz,xw_c
                dec b
                ret z
                ld a,(hl)
                dec a                   ; $FF 01: salto de linea: la anchura vuelve a 0 (la de la ultima fila; ScummVM se queda con la mayor, pero las flechas
                jr nz,xw_s              ; del inventario, el unico verbo de varias filas, las tienen iguales)
                ld d,a
                ld e,a
xw_s:           inc hl
                dec b
                jr nz,xw_l
                ret
xw_c:
                push hl
                push de
                call ue_fp
                ld a,(hl)
                pop de
                pop hl
                add a,e
                ld e,a
                jr nc,xw_n
                inc d
xw_n:           djnz xw_l
                ret

; A = caracter (0-127) -> HL = su entrada en font4 (avance y 8 filas)
ue_fp:          ld l,a
                ld h,0
                ld e,a
                ld d,h
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,de
                ld de,font4
                add hl,de
                ret


; OVE_VWIDTH (+39): B = bytes del nombre convertido en UIBUF (ovb_vname) -> HL = su anchura en pixeles, con tope de 255 (V_LEN del verbo: findVerbAtPos usa [left, left + V_LEN)).
; (call_ove conserva BC, DE y HL, no A)
ove_vwidth:     call ue_width
                ld hl,255
                ld a,d
                or a
                ret nz
                ld l,e
                ret

font4:          incbin "font4.bin"      ; V4/TOOLS/gen_font4.py: 128 caracteres x (avance + 8 filas)
