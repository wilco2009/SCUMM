; escala3.asm: la prueba de coste del escalado en FORMATO B (sprites de 4 bpp; escala2.asm es el formato A). Celdas de 32 bytes de pixeles (8 filas de 4
; bytes, nibble alto = pixel de la izquierda) y 8 de forma; sin color por fila. Misma estructura que escala2.asm (listas de filas, nibbles para la forma)
;   1. por escala (SETUP) se hacen LISTAS DE FILAS conservadas de cada banda de celdas (se saltan las borradas sin mirarlas una a una);
;   2. el pext de un byte son dos consultas de nibble, con tablas por columna de celdas (T_HI | T_LO) que hace SETUP;
;   3. colocar los bits en la fila de salida es una consulta a tablas de desplazamiento (SHLT / SHRT, 2 + 1,8 KB, fijas).
; Resultado: cw', ch' y, por celda, pixeles[32] y forma[8] (se compara con escala_ref_b.py).

T_SCALE         equ $8000
T_K             equ $8100
T_N             equ $8200
T_PREF          equ $8300
T_T             equ $8400
T_MIDOFS        equ $8500
T_OCOFS         equ $8600
T_HPREF         equ $8700
ROWMAP          equ $8800
DROWL           equ $8900
DROWH           equ $8A00
T_HI            equ $8C00       ; [cx*16 + nibble alto] -> bits conservados del nibble alto, ya desplazados nlo
T_LO            equ $8D00       ; [cx*16 + nibble bajo] -> bits conservados del nibble bajo
ROWL            equ $8E00       ; 8 listas (una por banda de celdas de origen) de 32 bytes: pares (i, fila de salida), $FF al final
CTZ4            equ $8F00       ; 16 bytes: bit mas bajo de un nibble (0-3)
SHLT            equ $9000       ; SHL8[t][v], pagina SHLT/256 + t
SHRT            equ $9800       ; SHR8[u][v], pagina SHRT/256 + u
DOFFL           equ $7000       ; [p] -> desplazamiento (parte baja) del pixel de salida p respecto del pixel 0 de la fila: (p >> 3) * 40 + ((p & 7) >> 1)
DOFFH           equ $7100
PROWL           equ $7200       ; fila de salida -> direccion de su primer byte de pixeles (celda 0)
PROWH           equ $7300
SROWL           equ $7400       ; fila de salida -> direccion de su byte de forma (celda 0)
SROWH           equ $7500
BLOB            equ $A000
DEST            equ $C000
UCOL            equ $7E00       ; 8 bytes: color unico replicado
FFMASK          equ $7E08       ; 8 x $FF: mascara llena

V_SX            equ $7F00
V_SY            equ $7F01
V_XI0           equ $7F02
V_YI0           equ $7F03
V_FPTR          equ $7F04
V_BASE          equ $7F06
V_TAB           equ $7F08
V_CW            equ $7F0A
V_CH            equ $7F0B
V_NN            equ $7F0C
V_CWO           equ $7F0D
V_CHO           equ $7F0E
V_STR           equ $7F0F
V_REFP          equ $7F10
V_CY            equ $7F12
V_NC            equ $7F13
V_TC            equ $7F14
V_MID           equ $7F15
V_OCX           equ $7F16
V_PP            equ $7F17       ; pixel[0] de la celda
V_MP            equ $7F19       ; mascara[0]
V_CP            equ $7F1B       ; color[0]
V_LP            equ $7F1D       ; puntero a la lista de filas
V_T             equ $7F1F       ; temporales (2)
V_DST           equ $7F21
V_HB            equ $7F23       ; cx * 16
V_CZ            equ $7F24       ; contribuciones de cada bit de un nibble (4)
V_ROWI          equ $7F28
V_LPT           equ $7F29       ; punteros de escritura de las 8 listas (16)
V_NLO           equ $7F39
V_R             equ $7F3A
V_RC            equ $7F3B
V_RI            equ $7F3C
V_PR            equ $7F3D
V_MR            equ $7F3E
V_PB            equ $7F40
V_PO            equ $7F42
V_KC            equ $7F43
V_SB            equ $7F44

                org $4200
; ----------------------------------------------------------------------------------------------------------------------------------------------
SETUP:          ; ---- columnas: K, N, PREF, T, OCOFS, MIDOFS por celda de origen (8 celdas); tablas de nibbles
                ld a,(V_XI0)
                ld e,a
                ld a,(V_SX)
                ld d,a
                ld h,T_SCALE/256
                xor a
                ld (V_T),a              ; cx
                ld (V_T+1),a            ; PREF acumulado
su_c:           ld h,T_SCALE/256
                ld c,0
                ld b,8
su_j:           ld l,e
                ld a,(hl)
                cp d
                rl c
                inc e
                djnz su_j
                push de
                ld a,c
                ld l,0
                ld b,8
su_p:           rrca
                jr nc,su_n
                inc l
su_n:           djnz su_p               ; L = n
                ld a,(V_T)
                ld e,a
                ld a,c
                ld d,T_K/256
                ld (de),a
                ld a,l
                ld d,T_N/256
                ld (de),a
                ld a,(V_T+1)
                ld d,T_PREF/256
                ld (de),a
                ld b,a                  ; B = po
                and 7
                ld c,a
                ld a,8
                sub c
                sub l
                ld d,T_T/256
                ld (de),a
                ld a,b
                rrca
                rrca
                rrca
                and $1F
                call mul40
                ld d,T_OCOFS/256
                ld (de),a
                ld a,b
                add a,l
                ld (V_T+1),a
                ; tablas de nibbles de esta columna: K en T_K[cx]
                ld d,T_K/256
                ld a,(de)
                ld c,a                  ; C = K
                ld a,(V_T)
                add a,a
                add a,a
                add a,a
                add a,a
                ld b,a                  ; B = cx * 16
                call nibtabs
                pop de
                ld a,(V_T)
                inc a
                ld (V_T),a
                cp 8
                jr nz,su_c
                ld a,(V_T+1)
                ld (T_PREF+8),a
                ; ---- filas: ROWMAP, HPREF y listas por banda
                ld hl,V_LPT             ; punteros de escritura de las listas: ROWL + 32 * banda
                ld de,ROWL
                ld b,8
su_l:           ld (hl),e
                inc hl
                ld (hl),d
                inc hl
                ld a,e
                add a,32
                ld e,a
                jr nc,su_l2
                inc d
su_l2:          djnz su_l
                xor a
                ld (V_R),a
                ld (V_RC),a
                ld a,(V_YI0)
                ld (V_RI),a
su_r:           ld a,(V_RI)
                ld l,a
                ld h,T_SCALE/256
                ld a,(hl)
                ld hl,V_SY
                cp (hl)                 ; carry: se conserva
                ld a,(V_R)
                ld e,a
                ld d,ROWMAP/256
                jr nc,su_rd
                ld a,(V_RC)
                ld (de),a
                ld a,(V_R)              ; lista de la banda r >> 3: (i = r & 7, fila de salida)
                rrca
                rrca
                rrca
                and 7
                add a,a
                ld c,a
                ld b,0
                ld hl,V_LPT
                add hl,bc
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld a,(V_R)
                and 7
                ld (de),a
                inc de
                ld a,(V_RC)
                ld (de),a
                inc de
                ld (hl),d
                dec hl
                ld (hl),e
                ld a,(V_RC)
                inc a
                ld (V_RC),a
                jr su_rn
su_rd:          ld a,$FF
                ld (de),a
su_rn:          ld a,(V_R)
                and 7
                cp 7
                jr nz,su_rs
                ld a,(V_R)
                rrca
                rrca
                rrca
                and 7
                inc a
                ld e,a
                ld d,T_HPREF/256
                ld a,(V_RC)
                ld (de),a
su_rs:          ld hl,V_RI
                inc (hl)
                ld hl,V_R
                inc (hl)
                ld a,(hl)
                cp 64
                jr nz,su_r
                xor a
                ld (T_HPREF),a
                ; terminar las listas con $FF
                ld hl,V_LPT
                ld b,8
su_t:           ld e,(hl)
                inc hl
                ld d,(hl)
                inc hl
                ld a,$FF
                ld (de),a
                djnz su_t
                ret

; nibtabs: C = K, B = cx * 16: T_LO[B + n] = pext4(n, Klo) y T_HI[B + n] = pext4(n, Khi) << nlo, n = 0-15, por programacion dinamica:
; pext4(n) = pext4(n sin su bit mas bajo) | contribucion de ese bit (1 << bits conservados por debajo, si el bit se conserva)
nibtabs:        push bc
                ld a,c
                and 15
                ld c,a                  ; Klo
                call contribs           ; A = nlo
                ld (V_NLO),a
                pop bc
                push bc
                ld a,b
                ld l,a
                ld h,T_LO/256
                call filltab
                pop bc
                ld a,c
                rrca
                rrca
                rrca
                rrca
                and 15
                ld c,a                  ; Khi
                push bc
                call contribs
                ld a,(V_NLO)
                or a
                jr z,nt_ns
                ld b,a
nt_sh:          ld hl,V_CZ
                ld a,(hl)
                add a,a
                ld (hl),a
                inc hl
                ld a,(hl)
                add a,a
                ld (hl),a
                inc hl
                ld a,(hl)
                add a,a
                ld (hl),a
                inc hl
                ld a,(hl)
                add a,a
                ld (hl),a
                djnz nt_sh
nt_ns:          pop bc
                ld a,b
                ld l,a
                ld h,T_HI/256
                jp filltab

; contribs: C = Knib (0-15) -> V_CZ[j] = (bit j de Knib ? 1 << cuantos bits de Knib hay por debajo de j : 0), A = popcount(Knib). Conserva C.
contribs:       ld hl,V_CZ
                ld d,0
                ld e,1
                ld b,4
cb_l:           ld a,c
                and e
                jr z,cb_0
                push bc
                ld b,d
                ld a,1
                inc b
cb_s:           dec b
                jr z,cb_ok
                add a,a
                jr cb_s
cb_ok:          pop bc
                ld (hl),a
                inc d
                jr cb_n
cb_0:           ld (hl),0
cb_n:           inc hl
                sla e
                djnz cb_l
                ld a,d
                ret

; filltab: H = pagina, L = cx * 16: T[n] = T[n & (n - 1)] | V_CZ[bit mas bajo de n]
filltab:        ld c,l
                xor a
                ld (hl),a
                ld b,1
ft_l:           ld a,b
                dec a
                and b
                add a,c
                ld e,a
                ld d,h
                ld a,(de)
                ld d,a                  ; D = T[n & (n - 1)]
                push hl
                ld hl,CTZ4
                ld a,b
                add a,l
                ld l,a
                ld a,(hl)               ; j
                ld hl,V_CZ
                add a,l
                ld l,a
                ld a,(hl)
                or d
                pop hl
                ld e,a
                ld a,b
                add a,c
                ld l,a
                ld (hl),e
                inc b
                ld a,b
                cp 16
                jr nz,ft_l
                ret

mul40:          push bc
                ld c,a
                add a,a
                add a,a
                add a,c
                add a,a
                add a,a
                add a,a
                pop bc
                ret

; ----------------------------------------------------------------------------------------------------------------------------------------------
SCALE_FRAME:    ld hl,(V_FPTR)
                inc hl
                inc hl
                ld a,(hl)
                ld (V_CW),a
                inc hl
                ld a,(hl)
                ld (V_CH),a
                inc hl
                ld a,(hl)
                ld (V_NN),a
                inc hl
                ld (V_REFP),hl
                ld a,(V_CW)
                ld l,a
                ld h,T_PREF/256
                ld a,(hl)
                add a,7
                rrca
                rrca
                rrca
                and $1F
                ld (V_CWO),a
                ld (DEST),a
                ld a,(V_CH)
                ld l,a
                ld h,T_HPREF/256
                ld a,(hl)
                add a,7
                rrca
                rrca
                rrca
                and $1F
                ld (V_CHO),a
                ld (DEST+1),a
                ld a,(V_CWO)
                call mul40
                ld (V_STR),a
                ; tablas de filas de salida: pixeles (PROW) y forma (SROW)
                ld a,(V_CHO)
                add a,a
                add a,a
                add a,a
                ld (V_T),a
                or a
                jr z,sf_z
                ld hl,DEST+2            ; HL = base de la fila de celdas
                ld c,0                  ; C = orow & 7
                ld b,0                  ; B = orow
sf_dr:          ld a,c                  ; pixeles: base + 4 * c
                add a,a
                add a,a
                add a,l
                ld e,a
                ld a,h
                adc a,0
                ld d,a
                push hl
                ld l,b
                ld h,PROWL/256
                ld (hl),e
                inc h
                ld (hl),d
                pop hl
                push hl                 ; forma: base + 32 + c
                ld a,c
                add a,32
                add a,l
                ld e,a
                ld a,h
                adc a,0
                ld d,a
                ld l,b
                ld h,SROWL/256
                ld (hl),e
                inc h
                ld (hl),d
                pop hl
                inc c
                ld a,c
                cp 8
                jr nz,sf_dk
                ld c,0
                ld a,(V_STR)
                add a,l
                ld l,a
                jr nc,sf_dk
                inc h
sf_dk:          inc b
                ld a,(V_T)
                cp b
                jr nz,sf_dr
sf_z:           ld a,(V_CHO)
                ld b,a
                ld hl,0
                ld a,(V_STR)
                ld e,a
                ld d,0
                inc b
                dec b
                jr z,sf_zd
sf_zl:          add hl,de
                djnz sf_zl
sf_zd:          ld a,h
                or l
                jr z,sf_cells
                ld b,h
                ld c,l
                ld hl,DEST+2
                ld d,h
                ld e,l
                inc de
                ld (hl),0
                dec bc
                ld a,b
                or c
                jr z,sf_cells
                ldir
sf_cells:       ld a,(V_NN)
                ld b,a
                or a
                ret z
sf_cell:        push bc
                ld hl,(V_REFP)
                ld a,(hl)               ; pos
                inc hl
                ld c,(hl)               ; indice
                inc hl
                ld (V_REFP),hl
                ld b,a
                and 15
                ld (V_T),a              ; cx
                ld a,b
                rrca
                rrca
                rrca
                rrca
                and 15
                ld (V_CY),a             ; banda
                ld a,(V_T)
                ld e,a
                ld d,T_N/256
                ld a,(de)
                or a
                jp z,sf_next
                ld (V_NC),a
                ld d,T_T/256
                ld a,(de)
                ld (V_TC),a
                ld d,T_OCOFS/256
                ld a,(de)
                ld (V_OCX),a
                ld d,T_K/256
                ld a,(de)
                ld (V_KC),a
                ld d,T_PREF/256
                ld a,(de)
                ld (V_PO),a
                ld a,(V_T)
                add a,a
                add a,a
                add a,a
                add a,a
                ld (V_HB),a
                ; registro del fondo: pixeles[32] y forma[8]
                ld hl,(V_TAB)
                ld b,0
                add hl,bc
                add hl,bc
                ld de,(V_BASE)
                add hl,de
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld hl,(V_BASE)
                add hl,de
                ld (V_PP),hl
                ld de,32
                add hl,de
                ld (V_MP),hl
                ld a,(V_CY)
                add a,a
                add a,a
                add a,a
                add a,a
                add a,a
                ld l,a
                ld h,ROWL/256
                ld (V_LP),hl
sf_row:         ld hl,(V_LP)
                ld a,(hl)               ; i
                cp $FF
                jp z,sf_next
                inc hl
                ld e,(hl)               ; fila de salida
                inc hl
                ld (V_LP),hl
                ld (V_ROWI),a
                ld d,PROWL/256          ; base de los pixeles de esa fila de salida
                ld a,(de)
                ld l,a
                inc d
                ld a,(de)
                ld h,a
                ld (V_PB),hl
                ld d,SROWL/256          ; byte de forma de la celda ocx
                ld a,(de)
                ld l,a
                inc d
                ld a,(de)
                ld h,a
                ld a,(V_OCX)
                add a,l
                ld l,a
                jr nc,sf_o1
                inc h
sf_o1:          ld (V_DST),hl
                ; ---- forma: pext + colocar
                ld a,(V_ROWI)
                ld c,a
                ld b,0
                ld hl,(V_MP)
                add hl,bc
                ld a,(hl)
                ld (V_MR),a
                ld a,(V_HB)
                ld b,a
                ld a,(V_MR)
                call pextn
                ld hl,(V_DST)
                call putn
                ; ---- pixeles: se recorren los 4 bytes de origen y los nibbles conservados van a su pixel de salida
                ld a,(V_ROWI)
                add a,a
                add a,a
                ld c,a
                ld b,0
                ld hl,(V_PP)
                add hl,bc
                push hl
                pop iy                  ; IY = fila de origen (4 bytes)
                ld a,(V_KC)
                ld c,a                  ; C = K
                ld a,(V_PO)
                ld e,a                  ; E = pixel de salida
                ld b,4
gb_l:           ld a,(iy+0)
                inc iy
                ld d,a                  ; D = byte (dos pixeles)
                sla c
                jr nc,gb_nh
                ld a,d
                rrca
                rrca
                rrca
                rrca
                and $0F
                call put_pix
gb_nh:          sla c
                jr nc,gb_nl
                ld a,d
                and $0F
                call put_pix
gb_nl:          djnz gb_l
                jp sf_row
sf_next:        pop bc
                dec b
                jp nz,sf_cell
                ret

; put_pix: A = nibble (0-15), E = pixel de salida p, V_PB = direccion de la fila de pixeles de salida (celda 0). Pone el nibble en su pixel y p = p + 1. Destruye A, HL y AF'; conserva BC, D
put_pix:        ex af,af'
                ld l,e
                ld h,DOFFL/256
                ld a,(hl)
                inc h
                ld h,(hl)
                ld l,a                  ; HL = desplazamiento
                push de
                ld de,(V_PB)
                add hl,de
                pop de
                bit 0,e
                jr nz,pp_lo
                ex af,af'
                rlca
                rlca
                rlca
                rlca                    ; pixel izquierdo: nibble alto
                or (hl)
                ld (hl),a
                inc e
                ret
pp_lo:          ex af,af'
                or (hl)
                ld (hl),a
                inc e
                ret

; pextn: A = byte, B = cx * 16 -> A = bits conservados juntos (dos consultas de nibble). Destruye C, HL y AF'
pextn:          ld c,a
                and $0F
                or b
                ld l,a
                ld h,T_LO/256
                ld a,(hl)
                ex af,af'
                ld a,c
                rrca
                rrca
                rrca
                rrca
                and $0F
                or b
                ld l,a
                ld h,T_HI/256
                ld a,(hl)
                ld c,a
                ex af,af'
                or c
                ret

; putn: A = valor (N bits a la derecha), HL = byte de forma de la celda ocx; V_TC = t: OR de v << t en (HL) o, con t < 0, v >> u en (HL) y v << (8 - u) en (HL + 40)
putn:           ld e,a
                ld a,(V_TC)
                bit 7,a
                jr nz,pn_neg
                add a,SHLT/256
                ld d,a
                ld a,(de)
                or (hl)
                ld (hl),a
                ret
pn_neg:         neg
                ld c,a                  ; C = u
                add a,SHRT/256
                ld d,a
                ld a,(de)
                or (hl)
                ld (hl),a
                ld a,8
                sub c
                add a,SHLT/256
                ld d,a
                ld a,(de)
                ld bc,40
                add hl,bc
                or (hl)
                ld (hl),a
                ret
