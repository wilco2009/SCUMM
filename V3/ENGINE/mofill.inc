; V4 (Monkey): rutinas que salen del overlay D al residente, que tiene sitio (el D se pasaba de 8 KB por la mascara con tiradas literales y el gnb con la matriz
; en su pagina; ver V4/ESTUDIO_V4.md). Las llaman ovd_act.asm (mk_objs) y geom.asm (gnb).
; HL = fila de la ventana del primer byte (con signo), DE = tira en MKBUF, B = longitud, C = valor: lo escribe recortado a la ventana (aq_rh filas)
                IF PROGRAM              ; (el arnes de pruebas no dibuja actores: no tiene aq_rh)
mo_fill:        bit 7,h
                jr z,mf_p
                ld a,b                  ; empieza antes de la ventana: se quitan las filas de arriba
                add a,l
                ret nc
                ret z
                ld b,a
                ld hl,0
mf_p:           ld a,h
                or a
                ret nz
                ld a,(aq_rh)
                sub l
                ret z
                ret c                   ; empieza despues de la ventana
                cp b
                jr nc,mf_l
                ld b,a                  ; acaba despues: se recorta
mf_l:           add hl,de
                ld a,c
                ld (hl),a
                dec b
                ret z
                ld c,b
                ld b,0
                ld d,h
                ld e,l
                inc de
                ldir
                ret
                ENDIF

gnb_lt:         push hl                 ; carry si HL < DE
                or a
                sbc hl,de
                pop hl
                ret

; (V4) el final de gnb: la matriz estaba en la ventana de datos; vuelve a ella la pagina del script en curso sin perder A ni el acarreo
rw_af:          push af
                call restore_win
                pop af
                ret
