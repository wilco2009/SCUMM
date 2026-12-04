; =====================================================================
;  ovf_scale.asm - escalado de actores de Monkey Island (M3-6 etapa 3, SCUMM/V4/PLAN_M3.md). Se incluye desde ovlf.asm (overlay F, V4).
;  Sale de V4/TOOLS/escala/escala5.asm (91/91 casos iguales a la referencia en Python), con los cambios que pide el motor:
;    - el overlay F es de SOLO LECTURA (bloque 0): no hay codigo que se parchee; la direccion de la fila de salida va en DE' (exx);
;    - tablas FIJAS en el propio overlay (T_SCALE, NIBT, XFT: ovf_tab.bin, V4/TOOLS/gen_scaletab.py); las de desplazamiento (SHLT) se generan en W2;
;    - la pagina de trabajo W2 (RAM, pagina fisica OVS_PAGE, bloque 1 mientras se usa) lleva las tablas variables (por columna de celdas, AoS de 16 B), la
;      receta de cada columna, las variables y 5 BUFERES de posturas escaladas de 768 B (cabecera de fotograma, lista de celdas, transparente y celdas de 40 B);
;    - el origen es SIEMPRE la celda copiada a MKBUF (41 B: banderas, 32 de pixeles, 8 de forma): el escalado de una celda no necesita la ventana de datos.
;  Trabajo por celdas de origen, repartido entre fotogramas (SC_BUDGET unidades por vuelta de actors_run): sc_get (desde aq_sel) devuelve el bufer de la postura
;  escalada si ya esta; si no, sigue la tarea y mientras tanto da la que el actor ya tenia (postura vieja); sin ninguna, la acaba de una vez.
; =====================================================================
                IF NOT DEFINED SC_TOL
SC_TOL          equ 6                   ; diferencia maxima de escala (x e y) para seguir dibujando una postura ya hecha mientras se prepara la nueva
                ENDIF
                IF NOT DEFINED SC_BUDGET
SC_BUDGET       equ 4                   ; unidades de trabajo por vuelta (empezar una tarea = 3, una celda de origen = 1; --equ SC_BUDGET=n para probar otro)
                ENDIF
SC_MARK         equ 255                 ; aq_cpage de un actor escalado: su "pagina" es el bufer de W2
SC_NBUF         equ 3
SC_BSZ          equ 1280                ; tamano de un bufer (5 paginas): cabecera (dx, dy, cw, ch, n), lista (pos, indice) x 30 desde +5, transparente en +65, celdas de 40 B desde +66
SC_MAXC         equ 30                  ; celdas de SALIDA como mucho por postura escalada
SC_TRO          equ 65
SC_CELL0        equ 66

W2              equ $2000
S_COL           equ W2+$000             ; por columna de celdas cx (16 B): K, N, PREF, T, KH, OCOFS, KL, NLO; HPREF de la banda b en +$90+b
S_HP            equ S_COL+$90
ROWMAP          equ W2+$100
ROWL            equ W2+$200
PROWL           equ W2+$300
PROWH           equ W2+$400
SROWL           equ W2+$500
SROWH           equ W2+$600
SRCBUF          equ W2+$700             ; (5 B: la fila de origen y un cero en +4)
RCP             equ W2+$800             ; recetas: 32 bytes por columna de celdas
SHLT            equ W2+$900             ; 8 paginas: (v << t) & 255
S_BUF           equ W2+$1100            ; 3 x 1280 B (hasta $2000 + $2000)
NIBT            equ SC_TAB+$100
T_SCALE         equ SC_TAB
XFT             equ SC_TAB+$300

; ---- variables de la tarea (W2 + $710)
K_COST          equ W2+$710             ; clave de la peticion: traje, pagina del grupo, fotograma (2), escala x, escala y (6 B seguidos, como la clave de cada bufer)
K_GPG           equ K_COST+1
K_FR            equ K_COST+2
K_SCX           equ K_COST+4
K_SCY           equ K_COST+5
J_ACT           equ W2+$716             ; 1: hay una tarea
J_PH            equ W2+$717             ; 0: sin empezar; 1: celdas
J_BUF           equ W2+$718
J_K             equ W2+$719             ; siguiente celda de origen
J_N             equ W2+$71A
J_REFP          equ W2+$71B             ; (2) siguiente referencia (en la pagina del grupo)
J_CTAB          equ W2+$71D             ; (2) tabla de fondos del grupo
J_GBASE         equ W2+$71F             ; (2) direccion del grupo en su pagina
J_DXP           equ W2+$721
J_DYP           equ W2+$722
J_TR            equ W2+$723             ; transparente de la postura = el de la primera celda
J_SIG           equ W2+$724             ; (6) escala x, y, xi0, yi0, cw, ch de la ultima preparacion de tablas
J_MAGIC         equ W2+$72A             ; (2)
J_BUD           equ W2+$72C
J_STMP          equ W2+$72D             ; (2)
J_DIAG          equ W2+$72F             ; 1: alguna postura tuvo celdas con transparente distinto (diagnostico)
S_META          equ W2+$730             ; 5 x 10 B: estado (0 libre, 1 lista, 2 en obras), traje, pagina, fotograma (2), escala x, escala y, marca (2), 1 libre
S_SCA           equ W2+$762             ; 13 x 2: por actor, bufer + 1 y marca (low) de la ultima vez que se dibujo
SC_SIG0         equ $FF

V_BASE          equ W2+$780
V_SX            equ V_BASE+0
V_SY            equ V_BASE+1
V_XI0           equ V_BASE+2
V_YI0           equ V_BASE+3
V_CW            equ V_BASE+$0A
V_CH            equ V_BASE+$0B
V_CWO           equ V_BASE+$0D
V_CHO           equ V_BASE+$0E
V_STR           equ V_BASE+$0F
V_CY            equ V_BASE+$12
V_NC            equ V_BASE+$13
V_TC            equ V_BASE+$14
V_OCX           equ V_BASE+$15
V_LCELL         equ V_BASE+$16          ; (2) direccion de la celda en curso de la postura (celdas de salida, base del bufer + 42)
V_ROWP          equ V_BASE+$18          ; (2) base de la fila de salida de pixeles que se rellena (para DE')
V_LP            equ V_BASE+$1A          ; (2)
V_T             equ V_BASE+$1C          ; 2 bytes
V_DST           equ V_BASE+$1E          ; (2)
V_ROWI          equ V_BASE+$20
V_MR            equ V_BASE+$21
V_KH            equ V_BASE+$22
V_KL            equ V_BASE+$23
V_NLO           equ V_BASE+$24
V_RP            equ V_BASE+$25          ; (2)
V_LPT           equ V_BASE+$27          ; 16
V_R             equ V_BASE+$37
V_RC            equ V_BASE+$38
V_RI            equ V_BASE+$39
V_SCW           equ V_BASE+$3A
V_SCH           equ V_BASE+$3B
V_RMAX          equ V_BASE+$3C
V_KC            equ V_BASE+$3D
V_Q             equ V_BASE+$3E
V_QE            equ V_BASE+$3F
V_KA            equ V_BASE+$40
V_SL            equ V_BASE+$41          ; 8 bytes: columnas conservadas de la celda
V_Z             equ V_BASE+$70          ; (2)
V_SP            equ V_BASE+$72          ; (2)
V_LCW           equ V_BASE+$74
V_LCH           equ V_BASE+$75
V_PH            equ V_BASE+$76
V_PL            equ V_BASE+$77
V_LBASE         equ V_BASE+$78          ; (2) base del bufer de la ultima tabla de filas de salida (PROWL...)
SC_MKCELL       equ MKBUF               ; la celda de origen: banderas, 32 de pixeles, 8 de forma

; ----------------------------------------------------------------------------------------------------------------------------------------------
;  SETUP: tablas por columnas y filas de celdas para la escala (V_SX, V_SY) y los indices de partida (V_XI0, V_YI0) sobre las V_SCW x V_SCH celdas
; ----------------------------------------------------------------------------------------------------------------------------------------------
sc_setup:       ld a,(V_SCH)
                add a,a
                add a,a
                add a,a
                ld (V_RMAX),a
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
                jr c,su_jk
                ld a,d                  ; escala 255: se conservan todas (la tabla tiene un 255)
                inc a
                jr nz,su_jk
                scf
su_jk:          rl c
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
                ld a,(V_T)              ; DE = S_COL + 16 * cx: K, N, PREF, T, KH, OCOFS, KL, NLO
                add a,a
                add a,a
                add a,a
                add a,a
                ld e,a
                ld d,S_COL/256
                ld a,(V_KC)
                ld (de),a               ; K
                inc e
                ld a,(V_NC)
                ld (de),a               ; N
                inc e
                ld a,(V_T+1)            ; po
                ld (de),a               ; PREF
                inc e
                ld b,a
                and 7
                ld c,a
                ld a,8
                sub c
                ld hl,V_NC
                sub (hl)
                ld (de),a               ; T = 8 - (po & 7) - n
                inc e
                ld a,(V_KC)
                and $F0
                ld (de),a               ; KH
                inc e
                ld a,b
                rrca
                rrca
                rrca
                and $1F
                call mul40
                ld (de),a               ; OCOFS = 40 * (po >> 3)
                inc e
                ld a,(V_KC)
                and $0F
                ld c,a
                add a,a
                add a,a
                add a,a
                add a,a
                ld (de),a               ; KL
                inc e
                ld l,c                  ; NLO = popcount(Klo)
                ld h,NIBT/256+1
                ld a,(hl)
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
                ld a,(V_SCW)            ; PREF[SCW]
                add a,a
                add a,a
                add a,a
                add a,a
                add a,2
                ld e,a
                ld d,S_COL/256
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
                jr c,su_rk
                ld a,(hl)               ; escala 255: se conservan todas
                inc a
                jr nz,su_rk
                scf
su_rk:          ld a,(V_R)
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
                add a,S_HP mod 256
                ld e,a
                ld d,S_HP/256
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
                ld (S_HP),a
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
;  sf_init: empieza una postura: V_CW y V_CH (celdas del fotograma de origen) y V_LCELL (celdas de salida del bufer). Deja V_CWO, V_CHO (celdas de salida) y
;  pone a cero las celdas
; ----------------------------------------------------------------------------------------------------------------------------------------------
sf_init:        ld a,(V_CW)             ; PREF[cw] = columnas de salida
                add a,a
                add a,a
                add a,a
                add a,a
                add a,2
                ld l,a
                ld h,S_COL/256
                ld a,(hl)
                add a,7
                rrca
                rrca
                rrca
                and $1F
                ld (V_CWO),a
                ld a,(V_CH)
                add a,S_HP mod 256
                ld l,a
                ld h,S_HP/256
                ld a,(hl)
                add a,7
                rrca
                rrca
                rrca
                and $1F
                ld (V_CHO),a
                ld c,a                  ; mas de SC_MAXC celdas de salida: no cabe en el bufer
                ld a,(V_CWO)
                ld b,a
                inc b
                dec b
                jr z,sf_oko
                xor a
sf_om:          add a,c
                djnz sf_om
                cp SC_MAXC+1
                jp nc,ss_big
sf_oko:         ld a,(V_CWO)
                call mul40
                ld (V_STR),a
                ld hl,(V_LCELL)         ; las tablas de filas de salida dependen de cw', ch' y de la base
                ld de,(V_LBASE)
                or a
                sbc hl,de
                jr nz,sf_rb
                ld a,(V_CWO)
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
                ld hl,(V_LCELL)
                ld (V_LBASE),hl
                add a,a
                add a,a
                add a,a
                ld (V_T),a
                or a
                jr z,sf_z
                ld hl,(V_LCELL)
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
                ret z
                ld (V_Z),hl             ; L bytes (multiplo de 8)
                ld de,(V_LCELL)
                add hl,de               ; HL = final de las celdas
                ld (V_SP),sp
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
                ret

; ----------------------------------------------------------------------------------------------------------------------------------------------
;  sc_cell: una celda de origen (en SC_MKCELL) en la columna de celdas V_T y la banda V_CY del fotograma: sus filas conservadas a las celdas de salida
; ----------------------------------------------------------------------------------------------------------------------------------------------
sc_cell:        ld a,(V_T)
                add a,a
                add a,a
                add a,a
                add a,a
                ld l,a                  ; HL = S_COL + 16 * cx
                ld h,S_COL/256
                inc l
                ld a,(hl)               ; N
                or a
                ret z
                ld (V_NC),a
                inc l
                inc l
                ld a,(hl)               ; T (+3)
                ld (V_TC),a
                inc l
                ld a,(hl)               ; KH (+4)
                ld (V_KH),a
                inc l
                ld a,(hl)               ; OCOFS (+5)
                ld (V_OCX),a
                inc l
                ld a,(hl)               ; KL (+6)
                ld (V_KL),a
                inc l
                ld a,(hl)               ; NLO (+7)
                ld (V_NLO),a
                ld a,(V_TC)             ; t >= 0: V_PL = pagina de SHL8[t] y V_PH = SHL8[t + nlo] (la forma cabe en un byte de la celda)
                bit 7,a
                jr nz,sf_ns
                add a,SHLT/256
                ld (V_PL),a
                ld hl,V_NLO
                add a,(hl)
                cp SHLT/256+8           ; t + nlo = 8: el nibble alto no aporta bits (b = 0); la pagina 8 ya no es de SHLT: se usa la 0 (su elemento 0 es 0)
                jr c,sf_ph
                ld a,SHLT/256
sf_ph:          ld (V_PH),a
sf_ns:          ld a,(V_T)
                add a,a
                add a,a
                add a,a
                add a,a
                add a,a
                ld (V_RP),a             ; receta: RCP + 32 * cx (RCP es de pagina)
                ld a,RCP/256
                ld (V_RP+1),a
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
                ret z
                inc hl
                ld e,(hl)               ; fila de salida
                inc hl
                ld (V_LP),hl
                ld (V_ROWI),a
                ld d,PROWL/256          ; direccion de la fila de pixeles de salida (para DE')
                ld a,(de)
                ld l,a
                inc d
                ld a,(de)
                ld h,a
                ld (V_ROWP),hl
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
                ld hl,SC_MKCELL+33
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
                ld hl,SC_MKCELL+1
                add hl,bc
                ld de,SRCBUF
                ldi
                ldi
                ldi
                ldi
                ld bc,(V_RP)
                exx
                ld de,(V_ROWP)          ; DE' = base de la fila de salida
                exx
                ld d,SRCBUF/256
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
                exx
                ld l,a
                ld h,0
                add hl,de               ; base de la fila + desplazamiento
                ex af,af'
                or (hl)
                ld (hl),a
                exx
                jp pg_l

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
                ld c,a                  ; u = -t (1-7)
                ld b,a
                ld a,e
pn_sr:          srl a                   ; v >> u
                djnz pn_sr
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

; ----------------------------------------------------------------------------------------------------------------------------------------------
;  Tareas y bufferes. Se llama con W2 en el bloque 1 salvo donde se dice
; ----------------------------------------------------------------------------------------------------------------------------------------------
; sc_chk: tablas de desplazamiento de W2 (la RAM de W2 es basura al encender: marca $A5C3 y dos comprobaciones)
sc_chk:         ld hl,(J_MAGIC)
                ld de,$A5C3
                or a
                sbc hl,de
                jr nz,sk_mk
                ld a,(SHLT+$100+$41)
                cp $82
                jr nz,sk_mk
                ld a,(SHLT+$700+$03)
                cp $80
                ret z
sk_mk:          ld hl,SHLT              ; pagina 0 = identidad; la t + 1 = la t * 2
                xor a
sk_0:           ld (hl),a
                inc l
                inc a
                jr nz,sk_0
                ld d,SHLT/256
sk_1:           ld h,d
                inc h
                ld l,0
                ld e,0
sk_2:           ld a,(de)
                add a,a
                ld (hl),a
                inc e
                inc l
                jr nz,sk_2
                inc d
                ld a,d
                cp SHLT/256+7
                jr nz,sk_1
                ld hl,S_META            ; todo libre, sin tarea, sin tablas hechas
                ld de,S_META+1
                ld bc,5*10+26-1               ; S_META (5 entradas de sitio) + S_SCA
                ld (hl),0
                ldir
                xor a
                ld (J_ACT),a
                ld (J_PH),a
                ld (J_DIAG),a
                ld a,SC_SIG0
                ld hl,J_SIG
                ld b,6
sk_s:           ld (hl),a
                inc hl
                djnz sk_s
                ld hl,0
                ld (V_LBASE),hl
                ld (V_LCW),hl
                ld (J_STMP),hl
                xor a
                ld (SRCBUF+4),a
                ld hl,$A5C3
                ld (J_MAGIC),hl
                ret

; sc_get: el actor IX (aq_id, aq_cost), con su fotograma elegido (IY, en la pagina aq_cpage con el grupo en aq_blob), esta escalado: NC e IY = la cabecera del
; fotograma ESCALADO (en W2, que queda en el bloque 1) con aq_cpage = SC_MARK; carry si no hay nada que dibujar
sc_get:         push iy
                pop de                  ; DE = fotograma
                ld a,OVS_PAGE
                call map_phys
                push de
                call sc_chk
                pop de
                ld a,(aq_cost)          ; la clave de la peticion
                ld (K_COST),a
                ld a,(aq_cpage)
                ld (K_GPG),a
                ld (K_FR),de
                ld a,(aq_scl)
                ld (K_SCX),a
                ld a,(aq_scl+1)
                ld (K_SCY),a
                ld hl,(aq_stamp)        ; presupuesto nuevo en cada vuelta de actors_run
                ld de,(J_STMP)
                or a
                sbc hl,de
                jr z,sg_b
                ld hl,(aq_stamp)
                ld (J_STMP),hl
                ld a,SC_BUDGET
                ld (J_BUD),a
sg_b:           call sc_find
                jr nc,sg_hit
                ld a,(J_ACT)
                or a
                jr nz,sg_run
                call sc_alloc           ; NC: empieza una tarea para la peticion
                jr nc,sg_run
                ld a,(aq_id)            ; sin bufer libre (los usan otros actores y este mismo): este actor suelta el suyo (se acaba la nueva
                add a,a                 ; postura sin limite mas abajo) en vez de quedarse sin dibujar, que parpadeaba (tres actores escalados en la sala 38)
                ld e,a
                ld d,0
                ld hl,S_SCA
                add hl,de
                ld a,(hl)
                or a
                jr z,sg_stale
                ld (hl),0
                call sc_alloc
                jr c,sg_stale
sg_run:         call sc_pump
                call sc_find
                jr nc,sg_hit
sg_stale:       call sc_sca             ; la postura vieja del actor (se renueva su marca: sigue en uso mientras la nueva no este)
                or a
                jr z,sg_sync
                dec a
                ; la postura vieja solo vale si es del mismo fotograma y su escala esta a menos de SC_TOL de la pedida (la escala cambia en cada paso al
                ; andar: con trabajo repartido la tarea acababa siempre con otra escala, y el actor se veia con una postura / tamano muy antiguos)
                push af
                call sc_meta
                ld a,(hl)
                dec a                   ; ¿lista (estado 1)?
                jr nz,sg_far
                inc hl
                ld de,K_COST
                ld b,4                  ; traje, pagina, fotograma (2)
sg_k:           ld a,(de)
                cp (hl)
                jr nz,sg_far
                inc de
                inc hl
                djnz sg_k
                ld b,2                  ; escala x, escala y
sg_d:           ld a,(de)
                sub (hl)
                jr nc,sg_p
                neg
sg_p:           cp SC_TOL+1
                jr nc,sg_far
                inc de
                inc hl
                djnz sg_d
                pop af
                jr sg_hit
sg_far:         pop af
sg_sync:        ld a,(J_ACT)            ; sin imagen: se acaba la tarea sin limite
                or a
                jr z,sg_none            ; (sin tarea y sin bufer: no se dibuja)
                ld a,255
                ld (J_BUD),a
                call sc_pump
                ld a,SC_BUDGET
                ld (J_BUD),a
                jr sg_b                 ; (si la tarea era de otro, ahora se empieza la propia)
sg_none:        scf
                ret
sg_hit:         ld b,a                  ; bufer + marca de uso
                call sc_meta            ; HL = meta del bufer A
                ld de,7
                add hl,de
                ld de,(aq_stamp)
                ld (hl),e
                inc hl
                ld (hl),d
                ld a,(aq_id)
                add a,a
                ld e,a
                ld d,0
                ld hl,S_SCA
                add hl,de
                ld a,b
                inc a
                ld (hl),a
                inc hl
                ld a,(aq_stamp)
                ld (hl),a
                ld a,b
sg_use:         ld c,a                  ; A = bufer -> IY = su cabecera
                add a,a
                add a,a
                add a,c
                add a,S_BUF/256
                ld b,a
                ld c,0
                push bc
                pop iy
                ld a,SC_MARK
                ld (aq_cpage),a
                ld a,(iy+4)             ; sin celdas: nada que dibujar
                or a
                scf
                ret z
                ccf
                ret

; HL = S_META + 10 * A (conserva BC y DE)
sc_meta:        push de
                ld l,a
                ld h,0
                ld e,l
                ld d,h
                add hl,hl
                add hl,hl
                add hl,de
                add hl,hl
                ld de,S_META
                add hl,de
                pop de
                ret

; sc_find: el bufer listo (estado 1) con la clave K_*: NC y A = bufer, o carry
sc_find:        xor a
sfd_n:          push af
                call sc_meta
                ld a,(hl)
                dec a
                jr nz,sfd_nx
                inc hl
                ld de,K_COST
                ld b,4                  ; traje, pagina, fotograma: exactos
sfd_c:          ld a,(de)
                cp (hl)
                jr nz,sfd_nx
                inc de
                inc hl
                djnz sfd_c
                ld b,2                  ; escala x e y: a menos de SC_TOL
sfd_d:          ld a,(de)
                sub (hl)
                jr nc,sfd_p
                neg
sfd_p:          cp SC_TOL+1
                jr nc,sfd_nx
                inc de
                inc hl
                djnz sfd_d
                pop af
                or a
                ret
sfd_nx:         pop af
                inc a
                cp SC_NBUF
                jr c,sfd_n
                scf
                ret

; sc_sca: A = bufer + 1 que el actor aq_id dibujo el fotograma anterior o este (marca >= aq_stamp - 1), 0 si no
sc_sca:         ld a,(aq_id)
                add a,a
                ld e,a
                ld d,0
                ld hl,S_SCA
                add hl,de
                ld a,(hl)
                or a
                ret z
                ld c,a
                inc hl
                ld a,(aq_stamp)
                sub (hl)
                cp 2
                ld a,c
                ret c
                xor a
                ret

; sc_alloc: elige un bufer libre (no lo usa ningun actor hace poco): los vacios primero, si no el de marca mas vieja; y empieza la tarea de la peticion K_*.
; Carry si no hay bufer
sc_alloc:       ld c,0                  ; C = mascara de bufferes en uso (por algun actor dibujado hace poco)
                ld hl,S_SCA
                ld b,13
sa_u:           ld a,(hl)
                inc hl
                or a
                jr z,sa_un
                ld d,a                  ; D = bufer + 1
                ld a,(aq_stamp)
                sub (hl)
                cp 2
                jr nc,sa_un
                ld a,1
sa_sh:          dec d
                jr z,sa_sd
                add a,a
                jr sa_sh
sa_sd:          or c
                ld c,a
sa_un:          inc hl
                djnz sa_u
                ld b,$FF                ; B = el mejor (indice), D = su edad
                ld d,0
                ld e,0                  ; E = el bufer que se mira
scal_l:           ld a,e
                ld l,a                  ; ¿en uso? (bit E de C)
                ld a,c
                inc l
sa_t:           dec l
                jr z,sa_t2
                rrca
                jr sa_t
sa_t2:          bit 0,a
                jr nz,scal_n
                ld a,e
                call sc_meta
                ld a,(hl)
                or a
                jr z,sa_free            ; vacio: el primero que haya
                ld a,l
                add a,7
                ld l,a
                ld a,(aq_stamp)
                sub (hl)                ; edad = aq_stamp - marca (low)
                ld l,a
                ld a,b
                inc a
                jr z,sa_best            ; todavia no hay mejor
                ld a,l
                cp d
                jr c,scal_n               ; menos vieja que la mejor
                jr z,scal_n
sa_best:        ld b,e
                ld d,l
scal_n:           inc e
                ld a,e
                cp SC_NBUF
                jr c,scal_l
                ld a,b
                inc a
                scf
                ret z                   ; ninguno
                jr sa_go
sa_free:        ld b,e
sa_go:          ld a,b                  ; la tarea: bufer B, clave K_*
                ld (J_BUF),a
                call sc_meta
                ld (hl),2               ; en obras
                inc hl
                ex de,hl
                ld hl,K_COST
                ld bc,6
                ldir
                ex de,hl
                ld de,(aq_stamp)
                ld (hl),e
                inc hl
                ld (hl),d               ; (marca: la de la peticion)
                ld hl,(aq_blob)
                ld (J_GBASE),hl
                xor a
                ld (J_PH),a
                inc a
                ld (J_ACT),a
                or a
                ret

; sc_pump: gasta J_BUD unidades en la tarea (empezarla = 3, una celda de origen = 1); al acabar el bufer pasa a listo
sc_pump:        ld a,(J_ACT)
                or a
                ret z
                ld a,(J_BUD)
                or a
                ret z
                ld a,(J_PH)
                or a
                jr nz,scp_c
                call sc_start
                ld hl,J_BUD
                ld a,(hl)
                cp 255
                jr z,sp_nb
                sub 3
                jr nc,sp_b
                xor a
sp_b:           ld (hl),a
sp_nb:          ld a,1
                ld (J_PH),a
                jr sc_pump
scp_c:           ld a,(J_K)
                ld hl,J_N
                cp (hl)
                jp nc,sc_finish         ; ya estan todas (o no hay): acaba (y vuelve)
                call sc_step
                ld hl,J_BUD
                ld a,(hl)
                cp 255
                jr z,sc_pump
                dec (hl)
                jr sc_pump

; ---- sc_start: lee la cabecera del fotograma de origen, prepara las tablas (si cambia la escala o los indices), la postura y las variables de la tarea. Termina con W2 en el bloque 1
sc_start:       ld a,(J_BUF)
                call sc_meta
                inc hl                  ; +1 traje, +2 pagina, +3/+4 fotograma, +5/+6 escalas
                inc hl
                ld a,(hl)               ; pagina del grupo
                inc hl
                ld e,(hl)
                inc hl
                ld d,(hl)
                inc hl
                ld b,(hl)               ; escala x
                inc hl
                ld c,(hl)               ; escala y
                push bc
                ld hl,(J_GBASE)
                push hl
                push de
                call map_page           ; el grupo, a la ventana
                pop iy                  ; IY = fotograma
                pop hl                  ; HL = base del grupo
                inc hl                  ; tabla de fondos = base + u16 en +1
                ld e,(hl)
                inc hl
                ld d,(hl)
                dec hl
                dec hl
                add hl,de
                push hl                 ; CTAB
                ld h,(iy+0)
                ld l,(iy+1)
                push hl                 ; dx, dy
                ld h,(iy+2)
                ld l,(iy+3)
                push hl                 ; cw, ch
                ld l,(iy+4)
                ld h,0
                push hl                 ; n
                push iy
                pop hl
                ld de,5
                add hl,de
                push hl                 ; referencias
                ld a,OVS_PAGE
                call map_phys
                pop hl
                ld (J_REFP),hl
                pop hl
                ld a,l
                ld (J_N),a
                pop hl                  ; cw, ch
                ld a,h
                ld (V_CW),a
                ld (V_SCW),a
                ld a,l
                ld (V_CH),a
                ld (V_SCH),a
                pop hl                  ; dx, dy
                ld a,h
                ld (J_DXP),a            ; (de momento sin escalar)
                ld a,l
                ld (J_DYP),a
                pop hl
                ld (J_CTAB),hl
                pop bc                  ; B = escala x, C = escala y
                ld a,b
                ld (V_SX),a
                ld a,c
                ld (V_SY),a
                xor a
                ld (J_K),a
                ld (J_TR),a
                ld a,(V_CW)             ; solo caben fotogramas de hasta 8 x 8 celdas de origen y SC_MAXC de salida (se comprueba en sf_init): los demas no se dibujan escalados
                or a
                jr z,ss_big
                cp 9
                jr nc,ss_big
                ld b,a
                ld a,(V_CH)
                or a
                jr z,ss_big
                cp 9
                jr nc,ss_big
                jr ss_ok
ss_big:         xor a
                ld (J_N),a
                ld (V_CWO),a
                ld (V_CHO),a
                ld (J_DXP),a
                ld (J_DYP),a
                ret
                ; indices de partida: (256 - |d|) & 255, y el desplazamiento del origen: signo(d) * columnas conservadas de las |d| primeras
ss_ok:          ld a,(J_DXP)
                ld hl,V_SX
                call sc_dxy             ; A = indice, B = desplazamiento
                ld (V_XI0),a
                ld a,b
                ld (J_DXP),a
                ld a,(J_DYP)
                ld hl,V_SY
                call sc_dxy
                ld (V_YI0),a
                ld a,b
                ld (J_DYP),a
                ; tablas: solo si cambia la firma (escala x, y, xi0, yi0, cw, ch)
                ld hl,J_SIG
                ld a,(V_SX)
                cp (hl)
                jr nz,ss_do
                inc hl
                ld a,(V_SY)
                cp (hl)
                jr nz,ss_do
                inc hl
                ld a,(V_XI0)
                cp (hl)
                jr nz,ss_do
                inc hl
                ld a,(V_YI0)
                cp (hl)
                jr nz,ss_do
                inc hl
                ld a,(V_SCW)
                cp (hl)
                jr nz,ss_do
                inc hl
                ld a,(V_SCH)
                cp (hl)
                jr z,ss_sg
ss_do:          call sc_setup
                ld hl,J_SIG
                ld a,(V_SX)
                ld (hl),a
                inc hl
                ld a,(V_SY)
                ld (hl),a
                inc hl
                ld a,(V_XI0)
                ld (hl),a
                inc hl
                ld a,(V_YI0)
                ld (hl),a
                inc hl
                ld a,(V_SCW)
                ld (hl),a
                inc hl
                ld a,(V_SCH)
                ld (hl),a
ss_sg:          ld a,(J_BUF)            ; celdas de salida = bufer + SC_CELL0
                ld c,a
                add a,a
                add a,a
                add a,c
                add a,S_BUF/256
                ld h,a
                ld l,SC_CELL0
                ld (V_LCELL),hl
                jp sf_init

; sc_dxy: A = d (s8: dx o dy), HL = &escala -> A = indice de partida (128 - |d|) & 255, B = desplazamiento escalado (signo(d) x cuantas de las |d| primeras tiras se conservan)
sc_dxy:         ld d,a                  ; D = d con signo
                ld c,(hl)               ; C = escala
                bit 7,a
                jr z,sd_p
                neg
sd_p:           ld e,a                  ; E = |d|
                neg
                xor $80                 ; (128 - |d|) & 255: ScummVM llama a paintCelByleRLECommon con scaletableSize = 128 (costume.cpp), no 256
                ld b,a                  ; B = indice
                push bc                 ; (indice y escala)
                ld l,b
                ld h,T_SCALE/256
                ld b,0                  ; B = cuantas
                ld a,e
                or a
                jr z,sd_e
                ld a,c                  ; escala 255: se conservan todas
                inc a
                jr nz,sd_l
                ld b,e
                jr sd_e
sd_l:           ld a,(hl)
                cp c
                jr nc,sd_k
                inc b
sd_k:           inc l                   ; (el indice da la vuelta en la pagina: & 255)
                dec e
                jr nz,sd_l
sd_e:           bit 7,d
                jr z,sd_r
                ld a,b
                neg
                ld b,a
sd_r:           pop hl                  ; H = indice
                ld a,h
                ret

; ---- sc_step: una celda de origen: su registro (de la pagina del fondo) a SC_MKCELL y sus filas a las celdas de salida. Termina con W2 en el bloque 1
sc_step:        ld a,(J_BUF)
                call sc_meta
                inc hl
                inc hl
                ld a,(hl)               ; pagina del grupo
                ld hl,(J_REFP)
                ld de,(J_CTAB)
                call map_page           ; el grupo (conserva HL y DE)
                ld c,(hl)               ; pos
                inc hl
                ld a,(hl)               ; fondo
                inc hl
                ld b,(hl)               ; indice
                inc hl
                push hl                 ; siguiente referencia
                push bc                 ; C = pos, B = indice
                ld l,a                  ; 3 * fondo + CTAB
                add a,a
                add a,l
                ld l,a
                ld h,0
                add hl,de
                ld a,(hl)               ; pagina del fondo
                inc hl
                ld e,(hl)
                inc hl
                ld d,(hl)               ; DE = direccion del fondo
                call map_page
                pop bc
                push bc
                ld l,b                  ; registro = DE + u16 en (DE + 2 * indice)
                ld h,0
                add hl,hl
                add hl,de
                ld a,(hl)
                inc hl
                ld h,(hl)
                ld l,a
                add hl,de
                ld de,SC_MKCELL
                ld bc,41
                ldir
                ld a,OVS_PAGE
                call map_phys
                pop bc                  ; C = pos
                pop hl
                ld (J_REFP),hl
                ld a,(SC_MKCELL)        ; transparente de la postura = el de la primera celda (los demas deben coincidir: J_DIAG)
                rrca
                rrca
                rrca
                rrca
                and 15
                ld b,a
                ld a,(J_K)
                or a
                jr nz,scs_t
                ld a,b
                ld (J_TR),a
                jr st_g
scs_t:           ld a,(J_TR)
                cp b
                jr z,st_g
                ld a,1
                ld (J_DIAG),a
st_g:           ld a,c
                and 15
                ld (V_T),a
                ld a,c
                rrca
                rrca
                rrca
                rrca
                and 15
                ld (V_CY),a
                call sc_cell
                ld hl,J_K
                inc (hl)
                ret

; ---- sc_finish: acaba la tarea: cabecera, lista de celdas no vacias y transparente del bufer; su meta pasa a lista
sc_finish:      ld a,(J_BUF)
                ld c,a
                add a,a
                add a,a
                add a,c
                add a,S_BUF/256
                ld h,a
                ld l,0
                push hl
                pop iy                  ; IY = el bufer
                ld a,(V_CWO)
                ld (iy+2),a
                ld a,(V_CHO)
                ld (iy+3),a
                ld a,(J_DXP)
                ld (iy+0),a
                ld a,(J_DYP)
                ld (iy+1),a
                ld a,(J_TR)
                ld (iy+SC_TRO),a
                xor a
                ld (V_T),a              ; columna
                ld (V_T+1),a            ; fila
                ld (V_Z),a              ; n (celdas no vacias)
                ld (V_Z+1),a            ; k
                push iy
                pop hl
                ld de,SC_CELL0
                add hl,de               ; HL = la celda k
sfn_l:          ld a,(V_CHO)
                ld b,a
                ld a,(V_T+1)
                cp b
                jr z,sfn_d
                push hl
                ld de,32
                add hl,de
                ld a,(hl)               ; la forma: ¿algun bit?
                inc hl
                or (hl)
                inc hl
                or (hl)
                inc hl
                or (hl)
                inc hl
                or (hl)
                inc hl
                or (hl)
                inc hl
                or (hl)
                inc hl
                or (hl)
                pop hl
                jr z,sfn_e
                push hl                 ; lista: (pos, k)
                ld a,(V_Z)
                add a,a
                add a,5
                ld e,a
                ld d,0
                push iy
                pop hl
                add hl,de
                ld a,(V_T+1)
                rlca
                rlca
                rlca
                rlca
                ld b,a
                ld a,(V_T)
                or b
                ld (hl),a
                inc hl
                ld a,(V_Z+1)
                ld (hl),a
                ld hl,V_Z
                inc (hl)
                pop hl
sfn_e:          ld de,40
                add hl,de
                ld a,(V_Z+1)
                inc a
                ld (V_Z+1),a
                ld a,(V_T)
                inc a
                ld b,a
                ld a,(V_CWO)
                cp b
                jr nz,sfn_x
                ld b,0
                ld a,(V_T+1)
                inc a
                ld (V_T+1),a
sfn_x:          ld a,b
                ld (V_T),a
                jr sfn_l
sfn_d:          ld a,(V_Z)
                ld (iy+4),a
                ld a,(J_BUF)
                call sc_meta
                ld (hl),1
                xor a
                ld (J_ACT),a
                ld (J_PH),a
                ret

                IF $ > $1900
                defb EL_CODIGO_DEL_ESCALADO_NO_CABE
                ENDIF
