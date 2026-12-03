; escala.asm: prueba de coste del escalado de una postura de traje en el Z80 (SCUMM/V4/ESTUDIO_ESCALA.md).
; Escala como ScummVM: BORRA columnas y filas segun smallCostumeScaleTable (costume.cpp). Referencia exacta: escala_ref.py.
;
;   SETUP       una vez por escala (y cuando cambia): fija, para cada columna de celdas de origen, la mascara de columnas que se conservan
;               (K), cuantas son (N), donde caen en la fila de salida (PREF), el desplazamiento para colocarlas y la celda que lleva su color;
;               y para cada fila de origen, a que fila de salida va (ROWMAP).
;   SCALE_FRAME una vez por postura: pone en DEST el fotograma escalado (cw', ch' y, por celda, 24 bytes: color[8], pixel[8], mascara[8]).
;
; Variantes (pasmo --equ): PEXT_SW (por omision: bucle de bits), PEXT_NIB (tablas de nibbles), PEXT_HW (puerto: IN/OUT como lo haria una ayuda
; de la FPGA); SHIFT_LOOP (por omision) o SHIFT_TAB (tablas SHL8/SHR8 de 2 y 1,8 KB).
; Memoria del arnes (escala_test.cpp): escala en $8000, blob del traje en $A000, tablas en las paginas $81-$AF (ver abajo).

                IF !DEFINED PEXT_NIB
                IF !DEFINED PEXT_HW
PEXT_SW         equ 1
                ENDIF
                ENDIF

T_SCALE         equ $8000       ; smallCostumeScaleTable (256)
T_K             equ $8100       ; por columna de celdas de origen (0-15): mascara de columnas conservadas (bit 7 = la de la izquierda)
T_N             equ $8200       ; cuantas
T_PREF          equ $8300       ; bits conservados antes de esta celda (0-16)
T_T             equ $8400       ; t = 8 - b - n con b = PREF & 7 (con signo)
T_MIDOFS        equ $8500       ; 24 * celda de salida que lleva su color
T_OCOFS         equ $8600       ; 24 * (PREF >> 3)
T_HPREF         equ $8700       ; filas conservadas entre las 8 * k primeras (k = 0-8)
ROWMAP          equ $8800       ; fila de origen (0-63) -> fila de salida, o $FF si se borra
DROWL           equ $8900       ; fila de salida -> direccion de su celda 0 (parte baja)
DROWH           equ $8A00
NIBT            equ $8B00       ; PEXT_NIB: pext de nibble: (Knib << 4 | nib) -> bits (hasta 4)
SHLT            equ $9000       ; SHIFT_TAB: SHL8[t][v] = v << t (8 paginas)
SHRT            equ $9800       ; SHR8[u][v] = v >> u (paginas 1-7)
DEST            equ $C000
BLOB            equ $A000

V_SX            equ $7F00
V_SY            equ $7F01
V_XI0           equ $7F02
V_YI0           equ $7F03
V_FPTR          equ $7F04   ; direccion del fotograma (entrada de SCALE_FRAME)
V_BASE          equ $7F06   ; direccion de memoria del desplazamiento 0 del blob
V_TAB           equ $7F08   ; desplazamiento de la tabla del fondo de celdas
V_CW            equ $7F0A
V_CH            equ $7F0B
V_NN            equ $7F0C
V_CWO           equ $7F0D
V_CHO           equ $7F0E
V_STR           equ $7F0F   ; cwo * 24
V_REFP          equ $7F10
V_CY8           equ $7F12
V_KC            equ $7F13
V_NC            equ $7F14
V_TC            equ $7F15
V_MID           equ $7F16
V_OCX           equ $7F17
V_PP            equ $7F18   ; pixel[0] del registro de la celda
V_MP            equ $7F1A   ; mascara[0], o 0 si esta llena
V_CP            equ $7F1C   ; color[0] (8 bytes) o el color unico
V_CF            equ $7F1E   ; 1: color unico
V_I             equ $7F1F
V_T             equ $7F20   ; temporal
V_PIXR          equ $7F22
V_MSKR          equ $7F23
V_DST           equ $7F24

                org $4200
; ----------------------------------------------------------------------------------------------------------------------------------------------
; pext de un byte: A = origen, C = K -> A = bits de A donde K tiene un 1, juntos y alineados a la derecha. Destruye B, D, E.
pext:
                IF DEFINED PEXT_SW
                ld d,a
                ld e,0
                ld b,8
px_l:           sla c
                jr nc,px_s
                sla d
                rl e
                djnz px_l
                ld a,e
                ret
px_s:           sla d
                djnz px_l
                ld a,e
                ret
                ENDIF
                IF DEFINED PEXT_NIB
; K y origen por nibbles: NIBT[(Knib << 4) | nib] = bits conservados (hasta 4), alineados a la derecha. La cuenta del nibble bajo (nlo) sale de
; N_LO[Klo] y el desplazamiento del alto por SHLT/bucle; aqui bucle de hasta 4 (el nibble alto se desplaza nlo bits).
; Entrada: A = origen, C = K. (K se descompone en cada llamada: el coste esta contado.)
                ld d,a
                ld a,c
                and $0F
                ld e,a                  ; E = Klo
                ld a,c
                and $F0
                ld c,a                  ; C = Khi << 4
                ld a,d
                rrca
                rrca
                rrca
                rrca
                and $0F
                or c
                ld l,a
                ld h,NIBT/256
                ld b,(hl)               ; B = resultado del nibble alto
                ld a,e
                add a,a
                add a,a
                add a,a
                add a,a                 ; Klo << 4
                ld c,a
                ld a,d
                and $0F
                or c
                ld l,a
                ld a,(hl)               ; A = resultado del nibble bajo
                ld d,a
                ; nlo = popcount(Klo): tabla en NIBT+$100 + Klo
                ld l,e
                ld h,(NIBT+$100)/256
                ld c,(hl)               ; C = nlo
                inc c
                dec c
                ld a,b
                jr z,pn_e
pn_s:           add a,a
                dec c
                jr nz,pn_s
pn_e:           or d
                ret
                ENDIF
                IF DEFINED PEXT_HW
; K ya cargada por puerto (escribe_k); aqui solo el origen
                out (PORT_SRC),a
                in a,(PORT_SRC)
                ret
                ENDIF

PORT_SRC        equ $F2
PORT_K          equ $F3

; ----------------------------------------------------------------------------------------------------------------------------------------------
; SETUP: tablas por columna y por fila de la escala (V_SX, V_SY, V_XI0, V_YI0)
SETUP:
                ; ---- columnas: 8 celdas (64 columnas)
                ld a,(V_XI0)
                ld e,a                  ; E = indice en la tabla de escala
                ld a,(V_SX)
                ld d,a
                ld h,T_SCALE/256
                xor a
                ld (V_T),a              ; cx
                ld (V_T+1),a            ; PREF acumulado
su_c:           ld c,0
                ld b,8
su_j:           ld l,e
                ld a,(hl)
                cp d                    ; carry = tabla < escala: se conserva
                rl c
                inc e
                djnz su_j
                ; C = K. n = popcount
                push de
                ld a,c
                ld l,0                  ; L = n
                ld b,8
su_p:           rrca
                jr nc,su_n
                inc l
su_n:           djnz su_p
                ld a,(V_T)              ; cx
                ld e,a
                ld a,c
                ld d,T_K/256
                ld (de),a
                ld a,l
                ld d,T_N/256
                ld (de),a
                ld a,(V_T+1)            ; PREF actual (po)
                ld d,T_PREF/256
                ld (de),a
                ld b,a                  ; B = po
                and 7                   ; b = po & 7
                ld c,a
                ld a,8
                sub c
                sub l                   ; t = 8 - b - n
                ld d,T_T/256
                ld (de),a
                ld a,b                  ; po
                rrca
                rrca
                rrca
                and $1F                 ; ocx = po >> 3
                call mul24
                ld d,T_OCOFS/256
                ld (de),a
                ld a,b                  ; po + (n >> 1)
                ld c,l
                srl c
                add a,c
                rrca
                rrca
                rrca
                and $1F                 ; mid = (po + n/2) >> 3
                call mul24
                ld d,T_MIDOFS/256
                ld (de),a
                ld a,b                  ; PREF += n
                add a,l
                ld (V_T+1),a
                pop de
                ld a,(V_T)
                inc a
                ld (V_T),a
                cp 8
                jr nz,su_c
                ; PREF[8] y los demas (para cwo): T_PREF + 8 = total
                ld a,(V_T+1)
                ld (T_PREF+8),a
                ; ---- filas: 64
                ld a,(V_YI0)
                ld e,a
                ld a,(V_SY)
                ld d,a
                ld h,T_SCALE/256
                ld c,0                  ; filas conservadas hasta ahora
                ld b,0                  ; r
su_r:           ld l,e
                ld a,(hl)
                cp d
                push de
                ld d,ROWMAP/256
                ld e,b
                jr nc,su_rd
                ld a,c
                ld (de),a
                inc c
                jr su_rn
su_rd:          ld a,$FF
                ld (de),a
su_rn:          ; cada 8 filas, HPREF[k] = c
                ld a,b
                and 7
                cp 7
                jr nz,su_rs
                ld a,b
                rrca
                rrca
                rrca
                and 7
                inc a
                ld e,a
                ld d,T_HPREF/256
                ld a,c
                ld (de),a
su_rs:          pop de
                inc e
                inc b
                ld a,b
                cp 64
                jr nz,su_r
                xor a
                ld (T_HPREF),a
                ret

; A = A * 24 (A <= 8, resultado <= 192)
mul24:          push bc
                ld c,a
                add a,a                 ; 2
                add a,c                 ; 3
                add a,a
                add a,a
                add a,a                 ; 24
                pop bc
                ret

; ----------------------------------------------------------------------------------------------------------------------------------------------
; SCALE_FRAME: V_FPTR = direccion del fotograma (dx, dy, cw, ch, n, referencias), V_TAB = desplazamiento de la tabla del fondo de celdas
SCALE_FRAME:
                ld hl,(V_FPTR)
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
                ; cwo = (PREF[cw] + 7) >> 3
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
                ; cho = (HPREF[ch] + 7) >> 3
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
                ; stride = cwo * 24
                ld a,(V_CWO)
                call mul24
                ld (V_STR),a
                ; filas de salida: DROW[orow] = DEST + 2 + (orow >> 3) * stride + (orow & 7)
                ld a,(V_CHO)
                add a,a
                add a,a
                add a,a
                ld (V_T),a              ; 8 * cho filas
                or a
                jr z,sf_z
                ld hl,DEST+2            ; HL = base de la fila de celdas
                ld c,0                  ; C = orow & 7
                ld b,0                  ; B = orow
sf_dr:          ld a,c
                add a,l
                ld e,a
                ld a,h
                adc a,0
                ld d,a                  ; DE = HL + C
                push hl
                ld l,b
                ld h,DROWL/256
                ld (hl),e
                inc h                   ; DROWH = pagina siguiente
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
sf_z:           ; poner a cero DEST+2 .. + cwo*cho*24
                ld a,(V_CHO)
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
sf_cells:       ; ---- celdas de origen
                ld a,(V_NN)
                ld b,a
                or a
                ret z
sf_cell:        push bc
                ld hl,(V_REFP)
                ld a,(hl)               ; pos
                inc hl
                ld c,(hl)               ; indice en el fondo
                inc hl
                ld (V_REFP),hl
                ld b,a                  ; B = pos
                and 15
                ld (V_T),a              ; cx
                ld a,b
                rrca
                rrca
                rrca
                rrca
                and 15                  ; cy
                add a,a
                add a,a
                add a,a
                ld (V_CY8),a
                ; constantes de la columna cx
                ld a,(V_T)
                ld e,a
                ld d,T_N/256
                ld a,(de)
                or a
                jp z,sf_next            ; ninguna columna conservada
                ld (V_NC),a
                ld d,T_K/256
                ld a,(de)
                ld (V_KC),a
                ld d,T_T/256
                ld a,(de)
                ld (V_TC),a
                ld d,T_MIDOFS/256
                ld a,(de)
                ld (V_MID),a
                ld d,T_OCOFS/256
                ld a,(de)
                ld (V_OCX),a
                IF DEFINED PEXT_HW
                ld a,(V_KC)
                out (PORT_K),a
                ENDIF
                ; registro del fondo: offset = u16 en V_TAB + 2 * indice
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
                add hl,de               ; HL = registro
                ld a,(hl)               ; banderas
                inc hl
                ld (V_PP),hl            ; pixel[8]
                ld de,8
                add hl,de
                ld c,a
                bit 0,c
                jr z,sf_m
                ld de,0
                ld (V_MP),de            ; mascara llena
                jr sf_c
sf_m:           ld (V_MP),hl
                add hl,de
sf_c:           ld (V_CP),hl
                ld a,c
                and 2
                rrca
                ld (V_CF),a
                ; ---- 8 filas
                xor a
                ld (V_I),a
sf_row:         ld a,(V_CY8)
                ld hl,V_I
                add a,(hl)
                ld l,a
                ld h,ROWMAP/256
                ld a,(hl)               ; orow
                cp $FF
                jp z,sf_rnext
                ld e,a                  ; E = orow
                ld d,DROWL/256
                ld a,(de)
                ld l,a
                ld d,DROWH/256
                ld a,(de)
                ld h,a                  ; HL = celda 0 de esa fila de celdas, fila orow & 7
                ld a,(V_OCX)
                add a,l
                ld l,a
                jr nc,sf_o1
                inc h
sf_o1:          ld (V_DST),hl           ; HL = byte "color" de la celda ocx (pixel +8, mascara +16)
                ; pixel
                ld hl,(V_PP)
                ld a,(V_I)
                ld e,a
                ld d,0
                add hl,de
                ld a,(hl)
                ld c,a
                ; mascara
                ld hl,(V_MP)
                ld a,h
                or l
                ld a,$FF
                jr z,sf_mk
                ld a,(V_I)
                ld e,a
                ld d,0
                add hl,de
                ld a,(hl)
sf_mk:          ld (V_MSKR),a
                ; pext del pixel
                ld a,c
                ld hl,(V_KC)
                ld c,l                  ; C = K (V_KC en L)
                call pext
                ld (V_PIXR),a
                ld a,(V_MSKR)
                ld hl,(V_KC)
                ld c,l
                call pext
                ld (V_MSKR),a
                ; colocar pixel y mascara: t = V_TC (con signo)
                ld hl,(V_DST)
                ld de,8
                add hl,de
                ld a,(V_PIXR)
                call put_bits
                ld hl,(V_DST)
                ld de,16
                add hl,de
                ld a,(V_MSKR)
                call put_bits
                ; color: si la mascara de la fila no es 0, va a la celda que lleva el color
                ld a,(V_MSKR)
                or a
                jr z,sf_rnext
                ld hl,(V_CP)
                ld a,(V_CF)
                or a
                jr nz,sf_cu
                ld a,(V_I)
                ld e,a
                ld d,0
                add hl,de
sf_cu:          ld c,(hl)               ; color
                ld hl,(V_DST)
                ld a,(V_OCX)
                ld e,a
                ld a,(V_MID)
                sub e                   ; (24*mid - 24*ocx)
                add a,l
                ld l,a
                jr nc,sf_o2
                inc h
sf_o2:          ld (hl),c
sf_rnext:       ld a,(V_I)
                inc a
                ld (V_I),a
                cp 8
                jp nz,sf_row
sf_next:        pop bc
                dec b
                jp nz,sf_cell
                ret

; put_bits: A = valor (N bits a la derecha), HL = direccion del byte de la celda ocx; t = V_TC = 8 - b - n (con signo): OR en (HL) y, si desborda, en (HL+24)
put_bits:
                ld c,a
                ld a,(V_TC)
                bit 7,a
                jr nz,pb_neg
                ; t >= 0: v << t
                ld b,a
                ld a,c
                inc b
                dec b
                jr z,pb_or
pb_sl:          add a,a
                djnz pb_sl
pb_or:          or (hl)
                ld (hl),a
                ret
pb_neg:         neg                     ; u = -t (1-7): hi = v >> u ; lo = v << (8 - u)
                ld b,a                  ; B = u
                ld a,8
                sub b
                ld d,a                  ; D = 8 - u
                ld a,c
                ld e,b
pb_sr:          srl a
                djnz pb_sr
                or (hl)
                ld (hl),a
                ld a,c
                ld b,d
pb_sl2:         add a,a
                djnz pb_sl2
                ld de,24
                add hl,de
                or (hl)
                ld (hl),a
                ret
