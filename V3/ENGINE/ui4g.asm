; ui4g.asm - partes de la interfaz de Monkey (ui4.asm) que no caben en el overlay E: se incluye desde ovlg.asm (overlay G) y se llama con call_ovg
; (OVG_VTOP desde ui4.asm y find_verb, OVG_UENL desde ui4.asm). call_ovg conserva DE, BC e IX; los flags y A no valen a la vuelta

; vtop: DE = la linea de arriba (V_TOP) del verbo IX. V4: el inventario de Monkey (verbos 101-106, en 152, 160 ... 192) va en filas de 7 lineas desde la 149
; (149, 156 ... 184): la pantalla acaba en la 191 y la sexta casilla no se veia (sala 32, decision del usuario 2026-12-07). Lo usan el dibujo y el clic (find_verb, por OVG_VTOP)
; Las flechas del inventario (107 en 153 y 108 en 176) son de 3 filas de 2 letras (FE 01 entre filas): la de abajo acabaria en la 199 y va en la 168 (decision del usuario
; 2026-12-07). VTH = las lineas que se pueden pulsar del verbo (24 en las flechas, 8 los demas)
og_vtop:        ld e,(ix+V_TOP)
                ld d,(ix+V_TOP+1)
                ld a,8
                ld (VTH),a              ; lineas que se pueden pulsar (find_verb)
                ld a,(ix+V_ID)
                cp 107
                jr z,vt_ar
                cp 108
                jr nz,vt_i
                ld a,e                  ; la flecha de abajo, 8 lineas mas arriba: 168-191 (la de arriba se queda en 153: no pisa la frase)
                sub 8
                ld e,a
vt_ar:          ld a,24                 ; las flechas son de 3 filas (FE 01 en el nombre)
                ld (VTH),a
                ret
vt_i:           sub 101
                cp 6
                ret nc
                ld a,d
                or a
                ret nz
                ld a,e
                sub 152
                ret c
                rrca
                rrca
                rrca
                and $1F                 ; k = (top - 152) / 8
                cpl
                sub 2                   ; -k - 3
                add a,e
                ld e,a
                ret

; salto de linea: x a la del principio, la fila 8 lineas mas abajo. E = 1 si ya no se ve (call_ovg no conserva los flags)
og_uenl:          ld hl,(ue_sg)
                ld (ue_x),hl
                ld hl,(ue_rb)
                ld de,256
                add hl,de
                ld (ue_rb),hl
                ld hl,ue_w
                inc (hl)
                ld a,(ue_y)
                add a,8
                ld (ue_y),a
                ld c,a
                ld e,1
                ld a,192
                sub c
                ret c
                ret z
                dec e
                cp 8
                jr c,nl_r
                ld a,8
nl_r:           ld (ue_rows),a
                ret
