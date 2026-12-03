; escala5.asm: escala4.asm con las mejoras de coste bajo y medio (poner a cero con PUSH, tablas de filas de salida solo cuando cambia el tamano,
; forma sin llamadas cuando no desborda a la celda siguiente). La descripcion de abajo es la de escala4.asm.
; escala4.asm: la prueba de escalado en FORMATO B AJUSTADA (escala3.asm es la version sin ajustar). Mismo resultado y mismo formato de salida (celdas de 40 bytes:
; pixeles[32] y forma[8], con cw' y ch' delante). Cambios respecto a escala3.asm:
;   1. SETUP (por escala) ya no hace tablas de nibbles por columna: usa NIBT, una tabla FIJA de pext de 4 bits (Knib << 4 | nib), y solo mira las V_SCW columnas
;      de celdas y las 8 * V_SCH filas que usa el traje (el mayor fotograma), no 8 y 64.
;   2. Los pixeles ya no se mueven de uno en uno por una consulta de desplazamiento: SETUP genera por columna de celdas una RECETA de los bytes de salida
;      (para cada byte: de que byte y mitad de origen sale cada nibble y donde cae), y el bucle de filas solo la recorre (puntero BC, el origen en SRCBUF,
;      tablas XFT de cambio de mitad, la direccion de la fila de salida parcheada en el propio codigo: pg_a1 / pg_a2).
; Tablas fijas que pone el arnes: NIBT (+ POP4), XFT (4 paginas), SHLT, SHRT y el byte cero SRCBUF+4.

T_SCALE         equ $8000
T_K             equ $8100
T_N             equ $8200
T_PREF          equ $8300
T_T             equ $8400
T_KH            equ $8500       ; Khi << 4
T_OCOFS         equ $8600       ; 40 * celda de salida de la forma
T_HPREF         equ $8700
ROWMAP          equ $8800
NIBT            equ $8B00       ; (Knib << 4 | nib) -> pext de 4 bits; NIBT + $100: popcount de un nibble
T_KL            equ $8C00       ; Klo << 4
T_NLO           equ $8D00       ; popcount(Klo)
ROWL            equ $8E00
SHLT            equ $9000
SHRT            equ $9800
BLOB            equ $A000
DEST            equ $C000
PROWL           equ $7200
PROWH           equ $7300
SROWL           equ $7400
SROWH           equ $7500
XFT             equ $7600       ; 4 paginas: forma 0 hi -> hi, 1 hi -> lo, 2 lo -> hi, 3 lo -> lo (forma = origen_bajo * 2 + destino_bajo)
SRCBUF          equ $7A00       ; fila de origen (4 bytes) + un cero en +4
RCP             equ $7C00       ; recetas: 32 bytes por columna de celdas (entradas de 5 bytes: origenA, formaA, origenB, formaB, desplazamiento; $FF al final)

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
V_OCX           equ $7F15
V_PP            equ $7F16
V_MP            equ $7F18
V_LP            equ $7F1A
V_T             equ $7F1C       ; 2 bytes
V_DST           equ $7F1E
V_ROWI          equ $7F20
V_MR            equ $7F21
V_KH            equ $7F22
V_KL            equ $7F23
V_NLO           equ $7F24
V_RP            equ $7F25
V_LPT           equ $7F27       ; 16
V_R             equ $7F37
V_RC            equ $7F38
V_RI            equ $7F39
V_SCW           equ $7F3A       ; columnas de celdas del traje (el mayor fotograma)
V_SCH           equ $7F3B       ; filas de celdas
V_RMAX          equ $7F3C
V_KC            equ $7F3D
V_Q             equ $7F3E
V_QE            equ $7F3F
V_KA            equ $7F40
V_Z             equ $7F70
V_SP            equ $7F72
V_LCW           equ $7F74
V_LCH           equ $7F75
V_PH            equ $7F76
V_PL            equ $7F77
V_SL            equ $7F41       ; 8 bytes: columnas conservadas de la celda (indices de 0 a 7)

                org $4200
; ----------------------------------------------------------------------------------------------------------------------------------------------
SETUP:          ld a,(V_SCH)
                add a,a
                add a,a
                add a,a
                ld (V_RMAX),a
                ; ---- columnas: K, N, PREF, T, OCOFS, KH, KL, NLO y la receta de cada columna de celdas
                ld a,(V_XI0)
                ld e,a
                ld a,(V_SX)
                ld d,a
                xor a
                ld (V_T),a              ; cx
                ld (V_T+1),a            ; PREF acumulado (po)
su_c:           ld h,T_SCALE/256
                ld c,0
                ld b,8
su_j:           ld l,e
                ld a,(hl)
                cp d
                rl c
                inc e
                djnz su_j
                push de                 ; (indice de escala, SX)
                ld a,c
                ld (V_KC),a
                ld hl,V_SL
                ld d,0                  ; n
                ld e,0                  ; j
                ld b,8
su_s:           rlca
                jr nc,su_sk
                ld (hl),e
                inc hl
                inc d
su_sk:          inc e
                djnz su_s
                ld a,d
                ld (V_NC),a
                ld a,(V_T)
                ld e,a                  ; E = cx
                ld a,(V_KC)
                ld d,T_K/256
                ld (de),a
                and $F0
                ld d,T_KH/256
                ld (de),a
                ld a,(V_KC)
                and $0F
                add a,a
                add a,a
                add a,a
                add a,a
                ld d,T_KL/256
                ld (de),a
                ld a,(V_KC)             ; POP4 en NIBT + $100: la pagina siguiente, indice = Klo
                and $0F
                ld l,a
                ld h,NIBT/256+1
                ld a,(hl)
                ld d,T_NLO/256
                ld (de),a
                ld a,(V_NC)
                ld d,T_N/256
                ld (de),a
                ld a,(V_T+1)            ; po
                ld d,T_PREF/256
                ld (de),a
                ld b,a
                and 7
                ld c,a
                ld a,8
                sub c
                ld hl,V_NC
                sub (hl)
                ld d,T_T/256
                ld (de),a               ; t = 8 - b - n
                ld a,b
                rrca
                rrca
                rrca
                and $1F
                call mul40
                ld d,T_OCOFS/256
                ld (de),a
                ld a,(V_NC)
                or a
                call nz,genrec          ; (una columna de celdas sin columnas conservadas no tiene receta)
                ld a,(V_T+1)
                ld hl,V_NC
                add a,(hl)
                ld (V_T+1),a
                pop de
                ld a,(V_T)
                inc a
                ld (V_T),a
                ld hl,V_SCW
                cp (hl)
                jp nz,su_c
                ld a,(V_SCW)
                ld e,a
                ld d,T_PREF/256
                ld a,(V_T+1)
                ld (de),a
                ; ---- filas: ROWMAP, HPREF y listas por banda
                ld hl,V_LPT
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
                cp (hl)
                ld a,(V_R)
                ld e,a
                ld d,ROWMAP/256
                jr nc,su_rd
                ld a,(V_RC)
                ld (de),a
                ld a,(V_R)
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
                ld hl,V_RMAX
                cp (hl)
                jr nz,su_r
                xor a
                ld (T_HPREF),a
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

; mul40: A = A * 40 (A <= 6)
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

; genrec: la receta de la columna de celdas V_T (K y n en V_NC, columnas conservadas en V_SL, po en V_T+1). Una entrada por byte de salida que toca:
; (origenA, formaA, origenB, formaB, desplazamiento): el nibble alto sale del origen A y el bajo del B (el byte cero SRCBUF + 4 si ese nibble no es de esta columna)
genrec:         ld a,(V_T)
                add a,a
                add a,a
                add a,a
                add a,a
                add a,a
                ld l,a
                ld h,RCP/256
                push hl
                pop ix
                ld a,(V_T+1)
                srl a
                ld (V_Q),a              ; primer byte de salida
                ld a,(V_T+1)
                ld b,a
                ld a,(V_NC)
                add a,b
                dec a
                srl a
                ld (V_QE),a             ; ultimo
gr_l:           ld a,(V_Q)
                add a,a
                ld c,a
                ld a,(V_T+1)
                ld b,a
                ld a,c
                sub b                   ; kA = 2q - po
                ld (V_KA),a
                call gr_nib
                ld (ix+0),d
                ld a,e
                add a,a
                add a,XFT/256
                ld (ix+1),a
                ld a,(V_KA)
                inc a
                call gr_nib
                ld (ix+2),d
                ld a,e
                add a,a
                add a,XFT/256+1
                ld (ix+3),a
                ld a,(V_Q)              ; desplazamiento: (q >> 2) * 40 + (q & 3)
                ld b,a
                and 3
                ld c,a
                ld a,b
                rrca
                rrca
                and $3F
                call mul40
                add a,c
                ld (ix+4),a
                ld de,5
                add ix,de
                ld a,(V_Q)
                inc a
                ld (V_Q),a
                ld b,a
                ld a,(V_QE)
                cp b
                jr nc,gr_l
                ld (ix+0),$FF
                ret

; gr_nib: A = k (indice del nibble conservado, puede ser negativo) -> D = byte de origen, E = mitad (0 alta, 1 baja); k fuera de 0..n-1: el byte cero
gr_nib:         ld hl,V_NC
                cp (hl)
                jr nc,gn_d
                ld hl,V_SL
                add a,l
                ld l,a
                ld a,(hl)               ; j = columna de la celda
                ld e,a
                srl a
                ld d,a
                ld a,e
                and 1
                ld e,a
                ret
gn_d:           ld d,4
                ld e,0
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
                ld a,(V_CWO)            ; las tablas de filas de salida solo dependen de cw' y ch'
                ld hl,V_LCW
                cp (hl)
                jr nz,sf_rb
                ld a,(V_CHO)
                inc hl
                cp (hl)
                jp z,sf_z
sf_rb:          ld a,(V_CWO)
                ld (V_LCW),a
                ld a,(V_CHO)
                ld (V_LCH),a
                add a,a
                add a,a
                add a,a
                ld (V_T),a
                or a
                jr z,sf_z
                ld hl,DEST+2
                ld c,0
                ld b,0
sf_dr:          ld a,c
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
                push hl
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
                ld (V_Z),hl             ; L bytes (multiplo de 8)
                ld de,DEST+2
                add hl,de               ; HL = final del destino
                ld (V_SP),sp
                di
                ld sp,hl
                ld hl,(V_Z)
                srl h
                rr l
                srl h
                rr l
                srl h
                rr l
                ld b,l                  ; L / 8 vueltas (<= 255)
                ld hl,0
sf_zl2:         push hl
                push hl
                push hl
                push hl
                djnz sf_zl2
                ld sp,(V_SP)
                ei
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
                ld d,T_KH/256
                ld a,(de)
                ld (V_KH),a
                ld d,T_KL/256
                ld a,(de)
                ld (V_KL),a
                ld d,T_NLO/256
                ld a,(de)
                ld (V_NLO),a
                ld a,(V_TC)             ; t >= 0: V_PL = pagina de SHL8[t] y V_PH = SHL8[t + nlo] (la forma cabe en un byte de la celda)
                bit 7,a
                jr nz,sf_ns
                add a,SHLT/256
                ld (V_PL),a
                ld hl,V_NLO
                add a,(hl)
                ld (V_PH),a
sf_ns:          ld a,(V_T)
                add a,a
                add a,a
                add a,a
                add a,a
                add a,a
                ld (V_RP),a             ; receta: RCP + 32 * cx (RCP es de pagina)
                ld a,RCP/256
                ld (V_RP+1),a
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
                ld d,PROWL/256          ; direccion de la fila de pixeles de salida: se parchea en el bucle de recetas
                ld a,(de)
                ld (pg_a1+1),a
                inc d
                ld a,(de)
                ld (pg_a2+1),a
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
                ; ---- forma: pext (tablas fijas) + colocar
                ld a,(V_ROWI)
                ld c,a
                ld b,0
                ld hl,(V_MP)
                add hl,bc
                ld a,(hl)
                ld c,a
                ld a,(V_TC)
                bit 7,a
                jr nz,sf_sp
                ld a,c                  ; sin desbordamiento: resultado posicionado con dos consultas de SHL8
                rrca
                rrca
                rrca
                rrca
                and $0F
                ld hl,V_KH
                or (hl)
                ld l,a
                ld h,NIBT/256
                ld b,(hl)               ; bits del nibble alto
                ld a,c
                and $0F
                ld hl,V_KL
                or (hl)
                ld l,a
                ld h,NIBT/256
                ld c,(hl)               ; bits del nibble bajo
                ld a,(V_PH)
                ld h,a
                ld l,b
                ld a,(hl)
                ld b,a
                ld a,(V_PL)
                ld h,a
                ld l,c
                ld a,(hl)
                or b
                ld hl,(V_DST)
                or (hl)
                ld (hl),a
                jr sf_px
sf_sp:          ld a,c
                call pext2
                ld hl,(V_DST)
                call putn
sf_px:
                ; ---- pixeles: la fila de origen (4 bytes) a SRCBUF y la receta de la columna
                ld a,(V_ROWI)
                add a,a
                add a,a
                ld c,a
                ld b,0
                ld hl,(V_PP)
                add hl,bc
                ld de,SRCBUF
                ldi
                ldi
                ldi
                ldi
                ld d,SRCBUF/256
                ld bc,(V_RP)
pg_l:           ld a,(bc)
                cp $FF
                jp z,sf_row
                inc bc
                ld e,a
                ld a,(de)
                ld l,a
                ld a,(bc)
                inc bc
                ld h,a
                ld a,(hl)               ; nibble A en su mitad
                ex af,af'
                ld a,(bc)
                inc bc
                ld e,a
                ld a,(de)
                ld l,a
                ld a,(bc)
                inc bc
                ld h,a
                ld a,(hl)               ; nibble B en su mitad
                ld l,a
                ex af,af'
                or l                    ; byte de salida
                ex af,af'
                ld a,(bc)
                inc bc
pg_a1:          add a,0
                ld l,a
                ld a,0
pg_a2:          adc a,0
                ld h,a
                ex af,af'
                or (hl)
                ld (hl),a
                jp pg_l
sf_next:        pop bc
                dec b
                jp nz,sf_cell
                ret

; pext2: A = byte -> A = bits conservados (K de la columna: V_KH = Khi << 4, V_KL = Klo << 4, V_NLO = cuantos de Klo) con la tabla fija NIBT. Destruye BC, HL
pext2:          ld c,a
                rrca
                rrca
                rrca
                rrca
                and $0F
                ld hl,V_KH
                or (hl)
                ld l,a
                ld h,NIBT/256
                ld b,(hl)               ; bits del nibble alto
                ld a,c
                and $0F
                ld hl,V_KL
                or (hl)
                ld l,a
                ld h,NIBT/256
                ld c,(hl)               ; bits del nibble bajo
                ld a,(V_NLO)
                add a,SHLT/256
                ld h,a
                ld l,b
                ld a,(hl)               ; alto desplazado nlo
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
                ld c,a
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
