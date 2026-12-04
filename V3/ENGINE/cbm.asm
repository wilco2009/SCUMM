; =====================================================================
;  cbm.asm - createBoxMatrix de v4 (ScummEngine::createBoxMatrix: calcItineraryMatrix y el formato comprimido de getNextBox), en el overlay E
;  (se incluye desde ovle.asm). adj (distancia, 255 = infinita) e itin (la caja siguiente) viven en la pagina de trabajo W (bloque 1, 64 x 64 B cada una:
;  ADJ $2000, ITN $3000). La matriz comprimida se escribe encima de adj (u16 con el tamano y los bytes, desde $2000) y MATPG = $FF (la matriz esta en W)
;  para que gnb la lea de alli. Las cajas invisibles quedan fuera de los vecinos. Es lo que mas cuesta de Monkey (Kleene sobre 61 cajas: unos 4 s), pero
;  solo lo llaman 5 sitios. Variables en CBV (GW+98: nunca a la vez que la caminata).
; =====================================================================

; sless16: HL < DE con signo: carry si es menor, Z si igual (destruye H y D)
sless16:        ld a,h
                xor $80
                ld h,a
                ld a,d
                xor $80
                ld d,a
                or a
                sbc hl,de
                ret
; cmpw: (HL) con (DE), palabras con signo: carry si (HL) < (DE), Z si iguales
cmpw:           ld c,(hl)
                inc hl
                ld b,(hl)
                ex de,hl
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld h,b
                ld l,c
                jp sless16
; mnmx: DE, HL -> DE = el menor, HL = el mayor (con signo)
mnmx:           push de
                push hl
                call sless16
                pop hl
                pop de
                ret nc
                ex de,hl
                ret
; cb_row: A = fila, DE = base -> HL = base + 64 * fila
cb_row:         ld l,a
                ld h,0
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,de
                ret
; cb_put: A = fila, C = columna, B = valor, DE = base
cb_put:         push bc
                call cb_row
                pop bc
                ld a,c
                add a,l
                ld l,a
                jr nc,cp_1
                inc h
cp_1:           ld (hl),b
                ret
; abn_box: A = caja, DE = destino de las esquinas -> A = banderas
abn_box:        ld c,a
                ld b,0
                push de
                call box_addr
                pop de
                ld bc,17
                push hl
                add hl,bc
                ld a,(hl)
                pop hl
                push af
                ld bc,16
                ldir
                pop af
                ret
; abn_ptr: A = indice (modulo 4), DE = base -> HL = base + 4 * indice
abn_ptr:        and 3
                add a,a
                add a,a
                ld l,a
                ld h,0
                add hl,de
                ret
; bb_axis: HL = la coordenada (byte bajo) de la primera esquina -> CBX0 = minimo, CBX0+2 = maximo de las cuatro esquinas
bb_axis:        ld e,(hl)
                inc hl
                ld d,(hl)
                ld (CBX0),de
                ld (CBX0+2),de
                ld a,3
                ld (CBX1),a
bb_l:           inc hl
                inc hl
                inc hl
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld (CBX2),de
                push hl
                ld hl,CBX2              ; v < minimo
                ld de,CBX0
                call cmpw
                jr nc,bb_1
                ld hl,(CBX2)
                ld (CBX0),hl
bb_1:           ld hl,CBX0+2            ; maximo < v
                ld de,CBX2
                call cmpw
                jr nc,bb_2
                ld hl,(CBX2)
                ld (CBX0+2),hl
bb_2:           pop hl
                ld a,(CBX1)
                dec a
                ld (CBX1),a
                jr nz,bb_l
                ret
; bb: HL = las cuatro esquinas, DE = destino (xmin, xmax, ymin, ymax)
bb:             push de
                push hl
                call bb_axis
                pop hl
                pop de
                push hl
                ld hl,(CBX0)
                ex de,hl
                ld (hl),e
                inc hl
                ld (hl),d
                inc hl
                ex de,hl
                ld hl,(CBX0+2)
                ex de,hl
                ld (hl),e
                inc hl
                ld (hl),d
                inc hl
                ex de,hl
                pop hl
                inc hl
                inc hl                  ; la coordenada y
                push de
                call bb_axis
                pop de
                ld hl,(CBX0)
                ex de,hl
                ld (hl),e
                inc hl
                ld (hl),d
                inc hl
                ex de,hl
                ld hl,(CBX0+2)
                ex de,hl
                ld (hl),e
                inc hl
                ld (hl),d
                ret
; bb_sep: IBB y JBB -> A = 1 si las cajas no pueden ser vecinas (los rectangulos no se tocan)
bb_sep:         ld hl,IBB+2             ; xmax(i) < xmin(j)
                ld de,JBB
                call cmpw
                jr c,bs_y
                ld hl,JBB+2             ; xmax(j) < xmin(i)
                ld de,IBB
                call cmpw
                jr c,bs_y
                ld hl,IBB+6             ; ymax(i) < ymin(j)
                ld de,JBB+4
                call cmpw
                jr c,bs_y
                ld hl,JBB+6             ; ymax(j) < ymin(i)
                ld de,IBB+4
                call cmpw
                jr c,bs_y
                xor a
                ret
bs_y:           ld a,1
                ret
; cb_loadi: carga la caja CBI: esquinas (NAC), banderas (CBS) y rectangulo (IBB)
cb_loadi:       ld a,(CBI)
                ld de,NAC
                call abn_box
                ld (CBS),a
                ld hl,NAC
                ld de,IBB
                jp bb
; abn: areBoxesNeighbors(CBI, CBJ) con la caja i ya cargada (cb_loadi) -> A = 1 si lo son (con una caja invisible: 0)
abn:            ld a,(CBJ)
                ld de,NBC
                call abn_box
                ld hl,CBS
                or (hl)
                and $80                 ; BOX_INVISIBLE
                jr nz,ab_no
                ld hl,NBC
                ld de,JBB
                call bb
                call bb_sep             ; rechazo rapido (casi todos los pares)
                or a
                jr nz,ab_no
                xor a
                ld (CBEA),a
ab_a:           xor a
                ld (CBEB),a
ab_b:           xor a
                ld (CBF),a
                call ab_t
                or a
                jr nz,ab_yes
                ld a,2
                ld (CBF),a
                call ab_t
                or a
                jr nz,ab_yes
                ld hl,CBEB
                inc (hl)
                ld a,(hl)
                cp 4
                jr c,ab_b
                ld hl,CBEA
                inc (hl)
                ld a,(hl)
                cp 4
                jr c,ab_a
ab_no:          xor a
                ret
ab_yes:         ld a,1
                ret
; ab_t: la arista CBEA de la caja i y la CBEB de la j, con la coordenada CBF fija (0 x, 2 y): A = 1 si son colineales y se solapan (los intervalos de la
; otra coordenada, ordenados sin tocar las esquinas, no estan separados; tocarse en un punto no cuenta salvo que alguno sea un punto)
ab_t:           ld a,(CBEA)
                ld de,NAC
                call abn_ptr
                ld (CBP0),hl
                ld a,(CBEA)
                inc a
                ld de,NAC
                call abn_ptr
                ld (CBP1),hl
                ld a,(CBEB)
                ld de,NBC
                call abn_ptr
                ld (CBP2),hl
                ld a,(CBEB)
                inc a
                ld de,NBC
                call abn_ptr
                ld (CBP3),hl
                ld a,(CBF)
                ld c,a
                ld b,0
                ld hl,(CBP0)
                add hl,bc
                ld e,(hl)
                inc hl
                ld d,(hl)               ; DE = la coordenada fija del primer punto
                ld hl,(CBP1)
                add hl,bc
                ld a,(hl)
                cp e
                jp nz,abt_no
                inc hl
                ld a,(hl)
                cp d
                jp nz,abt_no
                ld hl,(CBP2)
                add hl,bc
                ld a,(hl)
                cp e
                jp nz,abt_no
                inc hl
                ld a,(hl)
                cp d
                jp nz,abt_no
                ld hl,(CBP3)
                add hl,bc
                ld a,(hl)
                cp e
                jp nz,abt_no
                inc hl
                ld a,(hl)
                cp d
                jp nz,abt_no
                ld a,(CBF)              ; la otra coordenada: los intervalos
                xor 2
                ld c,a
                ld hl,(CBP0)
                add hl,bc
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld hl,(CBP1)
                add hl,bc
                ld a,(hl)
                inc hl
                ld h,(hl)
                ld l,a
                call mnmx
                ld (CBT0),de            ; ALO, AHI
                ld (CBT0+2),hl
                ld a,(CBF)
                xor 2
                ld c,a
                ld b,0
                ld hl,(CBP2)
                add hl,bc
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld hl,(CBP3)
                add hl,bc
                ld a,(hl)
                inc hl
                ld h,(hl)
                ld l,a
                call mnmx
                ld (CBT0+4),de          ; BLO, BHI
                ld (CBT0+6),hl
                ld hl,CBT0+6            ; BHI < ALO: separadas
                ld de,CBT0
                call cmpw
                jr c,abt_no
                ld hl,CBT0+2            ; AHI < BLO: separadas
                ld de,CBT0+4
                call cmpw
                jr c,abt_no
                ld hl,CBT0+4            ; (BLO == AHI o BHI == ALO) y AHI != ALO y BLO != BHI: solo se tocan: separadas
                ld de,CBT0+2
                call cmpw
                jr z,abt_3
                ld hl,CBT0+6
                ld de,CBT0
                call cmpw
                jr nz,abt_yes
abt_3:          ld hl,CBT0+2
                ld de,CBT0
                call cmpw
                jr z,abt_yes
                ld hl,CBT0+4
                ld de,CBT0+6
                call cmpw
                jr z,abt_yes
abt_no:         xor a
                ret
abt_yes:        ld a,1
                ret

; cb_emit: A = byte -> la salida (CBOP); E_RANGE si llega a itin ($3000)
cb_emit:        ld hl,(CBOP)
                ld (hl),a
                inc hl
                ld (CBOP),hl
                ld a,h
                cp $30
                ret c
                jp err_range

; ove_cbm: createBoxMatrix (matrixOps 4). Conserva IX
ove_cbm:        push ix
                ld a,(NBOXES)
                ld (CBN),a
                ld a,OVW_PAGE
                call map_phys
                ld hl,ADJ
                ld de,ADJ+1
                ld bc,4095
                ld (hl),255
                ldir
                ld hl,ITN
                ld de,ITN+1
                ld bc,4095
                ld (hl),255
                ldir
                xor a
                ld (CBI),a
cb_i:           ld a,(CBN)
                ld c,a
                ld a,(CBI)
                cp c
                jp nc,cb_k0
                ld c,a                  ; adj[i][i] = 0, itin[i][i] = i
                ld b,0
                ld de,ADJ
                call cb_put
                ld a,(CBI)
                ld c,a
                ld b,a
                ld de,ITN
                call cb_put
                call cb_loadi
                ld a,(CBI)
                inc a
                ld (CBJ),a
cb_j1:          ld a,(CBN)
                ld c,a
                ld a,(CBJ)
                cp c
                jr nc,cb_in
                call abn
                or a
                jr z,cb_jn
                ld a,(CBI)              ; i y j vecinas: adj = 1 e itin = el otro, en los dos sentidos
                ld hl,CBJ
                ld c,(hl)
                ld b,1
                ld de,ADJ
                call cb_put
                ld a,(CBI)
                ld hl,CBJ
                ld c,(hl)
                ld b,c
                ld de,ITN
                call cb_put
                ld a,(CBJ)
                ld hl,CBI
                ld c,(hl)
                ld b,1
                ld de,ADJ
                call cb_put
                ld a,(CBJ)
                ld hl,CBI
                ld c,(hl)
                ld b,c
                ld de,ITN
                call cb_put
cb_jn:          ld hl,CBJ
                inc (hl)
                jr cb_j1
cb_in:          ld hl,CBI
                inc (hl)
                jp cb_i
cb_k0:          xor a
                ld (CBK),a
cb_k:           ld a,(CBN)              ; Kleene: para k y las parejas i < j (adj es simetrica): si adj[i][k] + adj[k][j] < adj[i][j], mejora (cb_imp)
                ld c,a
                ld a,(CBK)
                cp c
                jp nc,cb_out
                xor a
                ld (CBI),a
cb_ki:          ld a,(CBN)
                ld c,a
                ld a,(CBI)
                inc a
                cp c
                jp nc,cb_kn             ; (la ultima fila no tiene j > i)
                ld a,(CBI)
                ld de,ADJ
                call cb_row
                ld (CBRI),hl            ; adj[i][0]
                ld a,(CBK)
                ld c,a
                ld b,0
                add hl,bc
                ld a,(hl)
                cp 255                  ; adj[i][k] infinita: nada que mejorar
                jr z,cb_in2
                ld (CBA),a
                ld a,(CBI)
                ld de,ITN
                call cb_row
                ld a,(CBK)
                ld c,a
                ld b,0
                add hl,bc
                ld a,(hl)
                ld (CBIK),a             ; itin[i][k]
                ld a,(CBK)
                ld de,ADJ
                call cb_row             ; HL = adj[k][0]
                ex de,hl                ; DE = adj[k][0]
                ld hl,(CBRI)            ; HL = adj[i][0]
                ld a,(CBI)
                inc a                   ; j empieza en i + 1
                ld c,a
                ld b,0
                add hl,bc
                ex de,hl
                add hl,bc
                ex de,hl                ; HL = adj[i][i + 1], DE = adj[k][i + 1]
                ld a,(CBN)
                sub c
                ld b,a                  ; B = n - i - 1
                ld a,(CBA)
                ld c,a                  ; C = adj[i][k]
cb_j:           ld a,(de)
                add a,c
                jr c,cb_jx
                cp (hl)
                jr nc,cb_jx
                push bc
                push de
                push hl
                call cb_imp
                pop hl
                pop de
                pop bc
cb_jx:          inc hl
                inc de
                djnz cb_j
cb_in2:         ld hl,CBI
                inc (hl)
                jp cb_ki
cb_kn:          ld hl,CBK
                inc (hl)
                jp cb_k
; cb_imp: A = la distancia nueva, HL = &adj[i][j] (i = CBI, k = CBK): adj[i][j] = adj[j][i] = A; itin[i][j] = itin[i][k]; itin[j][i] = itin[j][k]
cb_imp:         ld (hl),a
                ld (CBD),a
                ld a,l
                and 63
                ld (CBJ),a              ; j
                ld a,h                  ; itin[i][j] esta $1000 mas arriba (el mismo desplazamiento)
                add a,$10
                ld h,a
                ld a,(CBIK)
                ld (hl),a
                ld a,(CBJ)
                ld de,ADJ
                call cb_row
                ld a,(CBI)
                ld c,a
                ld b,0
                add hl,bc
                ld a,(CBD)
                ld (hl),a               ; adj[j][i]
                ld a,(CBJ)
                ld de,ITN
                call cb_row
                push hl
                ld a,(CBK)
                ld c,a
                ld b,0
                add hl,bc
                ld a,(hl)               ; itin[j][k]
                pop hl
                ld e,a
                ld a,(CBI)
                ld c,a
                add hl,bc
                ld (hl),e               ; itin[j][i]
                ret
cb_out:         ld hl,ADJ+2             ; la salida encima de adj (que ya no hace falta), tras el u16 del tamano
                ld (CBOP),hl
                xor a
                ld (CBI),a
cb_o1:          ld a,(CBN)
                ld c,a
                ld a,(CBI)
                cp c
                jr nc,cb_fin
                ld a,$FF
                call cb_emit
                ld a,(CBI)
                ld de,ITN
                call cb_row
                ld (CBRI),hl            ; itin[i][0]
                xor a
                ld (CBJ),a
cb_oj:          ld a,(CBN)
                ld c,a
                ld a,(CBJ)
                cp c
                jr nc,cb_on
                ld hl,(CBRI)
                ld c,a
                ld b,0
                add hl,bc
                ld a,(hl)
                cp 255
                jr z,cb_ojn
                ld (CBIT),a
                ld a,(CBJ)              ; empieza el tramo en j
                call cb_emit
cb_ox:          ld a,(CBN)              ; mientras j < n - 1 y itin[i][j + 1] == it: j++
                dec a
                ld c,a
                ld a,(CBJ)
                cp c
                jr nc,cb_oe
                ld hl,(CBRI)
                ld c,a
                ld b,0
                add hl,bc
                inc hl
                ld a,(CBIT)
                cp (hl)
                jr nz,cb_oe
                ld hl,CBJ
                inc (hl)
                jr cb_ox
cb_oe:          ld a,(CBJ)              ; ... acaba en j, y la caja siguiente
                call cb_emit
                ld a,(CBIT)
                call cb_emit
cb_ojn:         ld hl,CBJ
                inc (hl)
                jr cb_oj
cb_on:          ld hl,CBI
                inc (hl)
                jr cb_o1
cb_fin:         ld a,$FF
                call cb_emit
                ld hl,(CBOP)            ; el tamano: lo escrito tras el u16
                ld de,ADJ+2
                or a
                sbc hl,de
                ld (ADJ),hl
                ld a,$FF                ; la matriz esta en W
                ld (MATPG),a
                ld a,1                  ; (y se rehace al cargar una partida: MATNEW va en ella)
                ld (MATNEW),a
                ld hl,ADJ
                ld (MATP),hl
                pop ix
                jp restore_win
