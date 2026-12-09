; =====================================================================
;  ovd_act.asm - actores de v3 (fase 8). Se incluye desde ovld.asm (overlay D, pagina 46): una entrada mas, OVD_ACTORS (+12), que el bucle principal
;  llama una vez por fotograma (scumm.asm, despues de gd_update). Solo existe en el programa (PROGRAM = 1): el nucleo de pruebas no tiene pantalla.
;
;  Dibuja a los actores de la sala con los sprites de la placa: un sprite por celda de 8 x 8 del blob del traje (V3/TOOLS/costume3.py), con la
;  mascara de profundidad de la sala por pixel. Semantica (la copia en Python es V3/TOOLS/sprites3.py; la comprobacion, test/check_spr.py):
;    - los actores de la sala (CURROOM), visibles y con traje, de menor a mayor y (el de mas abajo, el ultimo: processActors de ScummVM; empate: el de
;      menor numero primero), reciben los sprites 0, 1, 2... en ese orden (a mayor numero de sprite, mas al frente);
;    - la animacion es fotograma * 4 + direccion antigua (newDirToOldDir de ScummVM) del blob principal del traje (COSTDIR) o, si no esta, del extra
;      (COSTDIR2); si tampoco, la del fotograma de quieto (A_STAND). Sin ninguna: el actor no se dibuja;
;    - la postura es  ((contador * pasos) >> 3) mod pasos  con un contador por actor que vuelve a 0 cuando cambia su fotograma (A_FRAME) y suma 1
;      por fotograma dibujado (ACCNT: ultimo fotograma, contador); si la animacion es de una sola vez (bit 7 de los pasos), desde 8 la ultima;
;    - x de pantalla = x - camara + dx; y = y - elevacion + dy + HR_TOP - ytop (la sala empieza en la linea 16 de la pantalla y se recorta con hv_ytop);
;      las lineas de un sprite fuera de [16, hv_ymax) no se ven (10k-2: hv_ymax = 16 + W; antes 144) (el area de mensajes y la interfaz son del texto);
;    - si no caben todos los sprites de un actor (el 63 es el cursor), no se dibuja: ver D6 en PLAN.md.
;  Cache de firma como en v2: un actor con la misma firma y los mismos sprites que el fotograma anterior no se vuelve a escribir.
; =====================================================================
; (las variables, aq_vars.inc, las incluye scumm.asm: este overlay las lee de scumm.sym)

NOCACHE         equ 0                   ; 1: sin cache (para comparar sprites con y sin ella)

actors_run:     ld a,(gf_have)
                or a
                ret z
                call gf_campx
                ld (aq_cam),hl
                ld hl,(aq_stamp)
                inc hl
                ld (aq_stamp),hl
                xor a
                ld (aq_n),a
                ld (aq_cnt),a
                ld (aq_xn),a
                ld (aq_xm),a
                IF DEFINED V4
                ELSE
                ld hl,ARECT             ; 10p: el rectangulo de cada actor para getActorFromPos (ovb4.asm): ancho 0 (no se puede elegir) si no se dibuja
                ld b,4*NACT             ; (V4: ar_clr, despues de aq_egofront, que mira los del fotograma anterior)
ar_z:           ld (hl),a
                inc hl
                djnz ar_z
                ENDIF
                ld a,(VAR_ROOM_RESOURCE) ; ROOMDIR +27 del RECURSO de la sala (10g-3: las pseudosalas >= 128): 1 = trajes a 3/4 (SMALL_ROOMS)
                ld l,a
                ld h,0
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                ld de,COLD_ROOMDIR+27
                add hl,de
                ld de,aq_small
                ld bc,1
                call cold_rd
                ld a,(aq_hold)          ; sala nueva: los sprites siguen apagados hasta saber donde va la camara
                or a
                jr z,au_run
                IF DEFINED V4
                cp 2
                jr nz,aq_h1
                ld hl,aq_pat            ; sala nueva: el parche de fondo se vuelve a aplicar
                ld (hl),0
aq_h1:
                ENDIF
                dec a
                ld (aq_hold),a
                jp au_hz
au_run:         ld b,1                  ; actor 0 no existe
ao_l:           push bc
                ld a,b
                call actor_ix
                pop bc
                ld a,(CURROOM)
                cp (ix+A_ROOM)
                jr nz,ao_next
                ld a,(ix+A_VIS)
                or a
                jr z,ao_next
                ld a,(ix+A_COST)
                or (ix+A_COST+1)
                jr z,ao_next
                ld d,(ix+A_Y)           ; clave = y
                ld a,(aq_cnt)
                ld c,a                  ; C = lugares ocupados
ao_ins:         ld a,c
                or a
                jr z,ao_put
                dec a
                add a,a
                add a,AL mod 256
                ld l,a
                ld h,AL / 256
                ld a,(hl)               ; la clave del anterior
                cp d
                jr c,ao_put
                jr z,ao_put
                ld a,(hl)               ; si es mayor se desplaza un lugar
                inc hl
                ld e,(hl)
                inc hl
                ld (hl),a
                inc hl
                ld (hl),e
                dec c
                jr ao_ins
ao_put:         ld a,c
                add a,a
                add a,AL mod 256
                ld l,a
                ld h,AL / 256
                ld (hl),d
                inc hl
                ld (hl),b
                ld hl,aq_cnt
                inc (hl)
ao_next:        inc b
                ld a,b
                cp NACT
                jr c,ao_l
                ld a,(aq_cnt)
                or a
                jp z,au_hz
                IF DEFINED V4
                call aq_egofront        ; el protagonista, delante de los que no se le cruzan (mira los rectangulos del fotograma anterior: antes de ar_clr)
                call ar_clr
                ENDIF
                xor a                   ; pasada 1, de delante a atras: cada actor elige su fotograma y se reparte: los que caben en los 63 sprites normales, y cuando uno no cabe
                ld (aq_tot),a           ; ese y todos los que van mas atras a los extra (que tienen menos prioridad que todos los normales: asi el orden de fondo se conserva)
                ld (aq_tx),a
                ld (aq_ovf),a
                IF DEFINED V4
                ld (aq_spl),a
                ld a,AC_MAXSPR
                ld (aq_lim),a
                ENDIF
                ld a,(aq_cnt)
                ld (aq_li),a
p1_l:           ld a,(aq_li)
                dec a
                ld (aq_li),a
                add a,a
                add a,AL mod 256
                ld l,a
                ld h,AL / 256
                inc hl
                ld a,(hl)
                ld (aq_id),a
                call actor_ix
                call aq_sel             ; NC: IY = su fotograma
                IF DEFINED V4
                push af                 ; los parches de fondo de la sala (V4/TOOLS/gfx_patch.py, ovd_patch.asm): despues de aq_sel, que ya ha puesto el contador de la animacion
                call aq_patch           ; C: el parche lleva al actor entero (grupo con el bit 7, sala 29: el humo del caldero): no se dibuja con sprites
                pop hl                  ; (L = las banderas de aq_sel)
                jr nc,p1_np
                set 0,l                 ; como si aq_sel no lo dibujara (C)
p1_np:          push hl
                pop af
                ENDIF
                push af
                call aq_aent            ; HL = su entrada de ASEL
                pop af
                jp c,p1_none
                push hl                 ; 10p: dx, dy, ancho y alto (celdas) del fotograma a ARECT + 4 * actor (ScummVM: _top, _bottom y los bits de uso del dibujo)
                ld a,(aq_id)
                add a,a
                add a,a
                ld e,a
                ld d,ARECT/256
                push iy
                pop hl
                ld bc,4
                ldir
                pop hl
                push iy
                pop de
                ld (hl),e
                inc hl
                ld (hl),d
                inc hl
                ld de,(aq_blob)
                ld (hl),e
                inc hl
                ld (hl),d
                inc hl
                ld a,(aq_cpage)
                ld (hl),a
                inc hl
                ld a,(iy+4)
                ld (hl),a
                inc hl
                ld b,a                  ; B = sprites que pide
                IF DEFINED V4
                call p1_out             ; entero fuera de la ventana: no gasta sprites (sala 35: el trio, fuera de pantalla, dejaba sin sitio al pirata del loro)
                jr c,p1_skip
                ENDIF
                ld a,(aq_ovf)
                or a
                jr nz,p1_x
                ld a,(aq_tot)
                add a,b
                cp AC_MAXSPR+1
                jr nc,p1_ovf
                ld (aq_tot),a
                ld (hl),0               ; normales
                jr p1_next
p1_ovf:         ld a,1
                ld (aq_ovf),a
                IF DEFINED V4
                ld a,AC_MAXSPR          ; el primero que no cabe en los normales se reparte: los que quedan y el resto en los extra (que van debajo de todos
                ld c,a                  ; los normales; el es el de mas atras de los normales). Si tampoco asi cabe, como antes (entero a los extra o nada)
                ld a,(aq_tot)
                neg
                add a,c                 ; A = normales libres
                ld c,a
                ld a,b
                sub c                   ; A = los que van a los extra
                ld d,a
                ld a,(aq_tx)
                add a,d
                cp AC_XMAX+1
                jr nc,p1_x
                ld (aq_tx),a
                ld a,c
                ld (aq_lim),a
                ld a,1
                ld (aq_spl),a
                ld (hl),0               ; normales (repartido)
                jr p1_next
                ENDIF
p1_x:           ld a,(aq_tx)
                add a,b
                cp AC_XMAX+1
                jr nc,p1_skip
                ld (aq_tx),a
                ld (hl),1               ; extra
                jr p1_next
p1_skip:        ld (hl),2               ; no cabe ni en los extra: no se dibuja
                jr p1_next
p1_none:        ld de,5
                add hl,de
                ld (hl),0
                inc hl
                ld (hl),2
p1_next:        ld a,(aq_li)
                or a
                jp nz,p1_l
                xor a                   ; pasada 2: los normales, de atras adelante (sprites 0, 1, 2...)
                ld (aq_xm),a
                ld (aq_li),a
p2_l:           call aq_aent
                ld bc,6
                add hl,bc
                ld a,(hl)
                or a
                jr nz,p2_n
                call aq_load
                call aq_cdraw
                IF DEFINED V4
                xor a                   ; el repartido es el primero que se dibuja aqui (el de mas atras de los normales)
                ld (aq_spl),a
                ld a,AC_MAXSPR
                ld (aq_lim),a
                ENDIF
p2_n:           ld a,(aq_li)
                inc a
                ld (aq_li),a
                ld hl,aq_cnt
                cp (hl)
                jr c,p2_l
                ld a,1                  ; pasada 3: los extra, de delante atras (el de numero mas bajo gana)
                ld (aq_xm),a
                ld a,(aq_cnt)
                ld (aq_li),a
p3_l:           ld a,(aq_li)
                dec a
                ld (aq_li),a
                call aq_aent
                ld bc,6
                add hl,bc
                ld a,(hl)
                dec a
                jr nz,p3_n
                call aq_load
                call aq_cdraw
p3_n:           ld a,(aq_li)
                or a
                jr nz,p3_l
                IF DEFINED V4
                jr au_hide
au_hz:          call ar_clr             ; sin actores que dibujar: ninguno se puede elegir
                ELSE
au_hz:
                ENDIF
au_hide:        ld a,(aq_xn)            ; sprites extra en uso (POKE 2131: los que sobran dejan de mirarse)
                ld (2131),a
                ld a,(aq_n)             ; los sprites que sobran del fotograma anterior se apagan
                ld b,a
                ld a,(aq_used)
                ld c,a
                ld a,b
                ld (aq_used),a
aq_off:         ld a,b
                cp c
                ret nc
                ld (2100),a
                xor a
                ld (2101),a
                inc b
                jr aq_off

                IF DEFINED V4
; Carry si el fotograma IY del actor IX queda entero fuera de la ventana de 256 pixeles (x de pantalla = x - camara + dx, ancho 8 * celdas). Conserva HL y B
p1_out:         push hl
                push bc                 ; (2026-12-09) IX = el actor otra vez: aq_sel / aq_patch lo dejan apuntando a otro sitio (un registro de script) y el ego andando se tomaba por fuera de la ventana (sala 36)
                ld a,(aq_id)
                call actor_ix
                pop bc
                ld l,(ix+A_X)
                ld h,(ix+A_X+1)
                ld de,(aq_cam)
                or a
                sbc hl,de
                ld e,(iy+0)
                ld d,0
                bit 7,e
                jr z,po_dx
                dec d
po_dx:          add hl,de               ; HL = x0
                ld a,h
                or a
                jr z,po_in              ; 0-255: dentro
                bit 7,h
                jr z,po_out             ; >= 256: a la derecha
                ld a,(iy+2)             ; x0 < 0: fuera si x0 + 8 * ancho <= 0
                add a,a
                add a,a
                add a,a
                ld e,a
                ld d,0
                jr nc,po_w
                inc d
po_w:           add hl,de
                bit 7,h
                jr nz,po_out
                ld a,h
                or l
                jr z,po_out
po_in:          pop hl
                or a
                ret
po_out:         pop hl
                scf
                ret

ar_clr:         ld hl,ARECT            ; 10p: el rectangulo de cada actor para getActorFromPos (ovb4.asm): ancho 0 (no se puede elegir) si no se dibuja
                ld b,4*NACT
                xor a
ar_z:           ld (hl),a
                inc hl
                djnz ar_z
                ret

; ---------------------------------------------------------------------------------------------------------------------------------
;  El protagonista (VAR_EGO) tiene prioridad en el limite de 12 sprites por linea de la FPGA (se quedan los 12 de indice mas alto; los indices van de atras
;  adelante): se adelanta en AL pasando a los actores de delante que no se le cruzan en x (rectangulos del fotograma anterior, ARECT, exactos: con
;  8 pixeles de margen por lado, en la sala $1C junto al fuego Guybrush (x 484-508) se quedaba detras de los piratas de la mesa (x 376-480)), y se para detras del primero que se le cruza (o del que no tiene rectangulo), para que la profundidad entre ellos siga bien. Asi en la sala
;  $1C pierden las lineas las cabezas de los piratas de la mesa y no Guybrush (decision del usuario 2026-12-07). Las claves y de AL dejan de estar ordenadas:
;  despues de esto solo se usa el actor de cada lugar.
EF_X0           equ HR_BM+$1900+80      ; (la zona de ovd_patch.asm, que no se usa hasta la pasada 1)
EF_X1           equ EF_X0+2

aq_egofront:    ld a,(VAR_EGO)
                ld d,a
                ld a,(aq_cnt)
                ld b,a
                ld c,0                  ; C = su lugar en AL
                ld hl,AL+1
ef_f:           ld a,(hl)
                cp d
                jr z,ef_got
                inc hl
                inc hl
                inc c
                djnz ef_f
                ret                     ; no esta en la sala
ef_got:         ld a,d
                push bc
                call ef_rect
                pop bc
                ret z                   ; no se dibujo en el fotograma anterior: el orden de siempre
                ld (EF_X0),hl
                ld (EF_X1),de
ef_l:           ld a,(aq_cnt)
                dec a
                cp c
                ret z                   ; ya es el de mas delante
                ld a,c
                call ef_al
                inc hl
                inc hl
                inc hl
                ld a,(hl)               ; el actor de delante
                push bc
                call ef_rect            ; HL = x0, DE = x1
                pop bc
                ret z
                push de
                ld de,(EF_X1)
                or a
                sbc hl,de               ; x0 de el - x1 del protagonista
                pop de
                bit 7,h
                jr z,ef_sw              ; esta todo a la derecha: no se cruzan
                ld hl,(EF_X0)
                or a
                sbc hl,de               ; x0 del protagonista - x1 de el
                bit 7,h
                ret nz                  ; se cruzan: se queda detras
ef_sw:          ld a,c                  ; intercambia los lugares C y C + 1
                call ef_al
                ld d,h
                ld e,l
                inc de
                inc de
                ld b,2
ef_s:           ld a,(de)
                push af
                ld a,(hl)
                ld (de),a
                pop af
                ld (hl),a
                inc hl
                inc de
                djnz ef_s
                inc c
                jr ef_l

ef_al:          add a,a                 ; A = lugar -> HL = su entrada de AL
                add a,AL mod 256
                ld l,a
                ld h,AL / 256
                ret

; A = actor -> HL = x0, DE = x1 de su rectangulo del fotograma anterior (ARECT: dx, dy, ancho y alto en celdas); Z si no tiene (ancho 0). Cambia BC e IX.
ef_rect:        push af
                call actor_ix
                pop af
                add a,a
                add a,a
                ld l,a
                ld h,ARECT/256
                ld e,(hl)               ; dx
                inc hl
                inc hl
                ld a,(hl)               ; ancho en celdas
                or a
                ret z
                add a,a
                add a,a
                add a,a
                ld c,a
                ld b,0                  ; BC = ancho en pixeles
                ld a,e
                add a,a
                sbc a,a
                ld d,a                  ; DE = dx con signo
                ld l,(ix+A_X)
                ld h,(ix+A_X+1)
                add hl,de               ; HL = x0
                push hl
                add hl,bc
                ex de,hl                ; DE = x1
                pop hl
                or 1                    ; NZ
                ret
                ENDIF

; ---------------------------------------------------------------------------------------------------------------------------------
;  Cache de firma: si un actor tiene la misma firma (camara, posicion, elevacion, fotograma del traje, sala, caja) y los mismos sprites que en el
;  fotograma anterior, sus sprites ya estan bien. Una entrada vale solo si su marca es la del fotograma anterior.
; ---------------------------------------------------------------------------------------------------------------------------------
; HL = la entrada de ASEL del actor aq_li de la lista (6 * aq_li)
aq_aent:        ld a,(aq_li)
                ld l,a
                ld h,0
                add hl,hl
                add hl,hl
                add hl,hl               ; 8 * aq_li
                ld de,ASEL
                add hl,de
                ret

; prepara el actor aq_li de la lista para dibujarlo: aq_id, IX, IY = su fotograma, aq_fr, aq_cpage y la pagina de su traje en la ventana
aq_load:        call aq_aent
                ld e,(hl)
                inc hl
                ld d,(hl)
                inc hl
                ld c,(hl)
                inc hl
                ld b,(hl)
                inc hl
                ld (aq_blob),bc
                ld a,(hl)
                ld (aq_cpage),a
                ld (aq_fr),de
                push de
                pop iy
                ld a,(aq_li)
                add a,a
                add a,AL mod 256
                ld l,a
                ld h,AL / 256
                inc hl
                ld a,(hl)
                ld (aq_id),a
                call actor_ix
                IF DEFINED V4
                jp aq_mapc
                ELSE
                ld a,(aq_cpage)
                jp map_page
                ENDIF

; A = el primer sprite de lo que se va a dibujar: el siguiente normal o, en los extra, 64 + el siguiente extra
aq_cur:         ld a,(aq_xm)
                or a
                ld a,(aq_n)
                ret z
                ld a,(aq_xn)
                add a,64
                ret

aq_cdraw:       call aq_hash            ; IX = actor, IY = su fotograma, la pagina del traje en la ventana (aq_load)
                ld (aq_sg),de
                ld a,(aq_id)
                ld l,a
                ld h,0
                ld d,h
                ld e,l
                add hl,hl
                add hl,de
                add hl,hl               ; 6 * actor
                ld de,ACSIG
                add hl,de
                ld (aq_ent),hl
                IF NOCACHE
                jr acc_miss
                ENDIF
                IF DEFINED V4
                ld a,(aq_spl)           ; el repartido no usa la cache (su entrada solo cuenta los normales): se dibuja y la entrada queda sin valer
                or a
                jr z,acc_c
                call aq_draw
                ld hl,(aq_ent)
                ld de,4
                add hl,de
                xor a
                ld (hl),a
                inc hl
                ld (hl),a
                ret
acc_c:
                ENDIF
                push hl
                ld de,4
                add hl,de
                ld e,(hl)
                inc hl
                ld d,(hl)               ; marca de la entrada
                ld hl,(aq_stamp)
                dec hl
                or a
                sbc hl,de
                pop hl
                jr nz,acc_miss
                ld e,(hl)
                inc hl
                ld d,(hl)               ; firma de la entrada
                inc hl
                push hl
                ld hl,(aq_sg)
                or a
                sbc hl,de
                pop hl
                jr nz,acc_miss
                call aq_cur
                cp (hl)                 ; el mismo primer sprite
                jr nz,acc_miss
                inc hl
                ld a,(hl)               ; cuantos sprites usa
                ld c,a
                ld hl,aq_n
                ld a,(aq_xm)
                or a
                jr z,acc_a
                ld hl,aq_xn
acc_a:          ld a,(hl)
                add a,c
                ld (hl),a
                ld hl,(aq_ent)
                ld de,4
                add hl,de
                ld de,(aq_stamp)
                ld (hl),e
                inc hl
                ld (hl),d
                ret
acc_miss:       call aq_cur
                ld (aq_n0),a
                call aq_draw
                ld hl,(aq_ent)
                ld de,(aq_sg)
                ld (hl),e
                inc hl
                ld (hl),d
                inc hl
                ld a,(aq_n0)
                ld (hl),a
                inc hl
                ld c,a
                call aq_cur
                sub c
                ld (hl),a
                inc hl
                ld de,(aq_stamp)
                ld (hl),e
                inc hl
                ld (hl),d
                ret

; DE = firma del actor IX: lo que aq_draw lee de el, de la camara y del fotograma elegido
aq_hash:        ld hl,(aq_cam)
                ld a,(CURROOM)
                call ach
                ld a,(ix+A_X)
                call ach
                ld a,(ix+A_X+1)
                call ach
                ld a,(ix+A_Y)
                call ach
                ld a,(ix+A_Y+1)
                call ach
                ld a,(ix+A_ELEV)
                call ach
                ld a,(ix+A_WBOX)
                call ach
                ld a,(aq_fr)
                call ach
                ld a,(aq_fr+1)
                call ach
                ld a,(aq_cpage)
                call ach
                ld a,(hv_ytop)
                call ach
                IF DEFINED V4
                ld a,(TXL)              ; las franjas del mensaje (aq_txclip): si cambian, las mascaras tambien
                call ach
                ENDIF
                ex de,hl
                ret
ach:            ld d,h                  ; HL = HL * 31 + A
                ld e,l
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                or a
                sbc hl,de
                add a,l
                ld l,a
                ret nc
                inc h
                ret

; ---------------------------------------------------------------------------------------------------------------------------------
;  Eleccion del fotograma del actor IX (aq_id): carry si no hay nada que dibujar. Actualiza el contador de poses.
; ---------------------------------------------------------------------------------------------------------------------------------
aq_sel:         ld a,(aq_id)            ; contador: vuelve a 0 si cambia el fotograma
                add a,a
                ld e,a
                ld d,0
                ld hl,ACCNT
                add hl,de
                ld a,(ix+A_FRAME)
                cp (hl)
                jr z,as_inc
                ld (hl),a
                inc hl
                ld (hl),0
                jr as_cnt
as_inc:         inc hl
                inc (hl)
as_cnt:         ld a,(ix+A_COST+1)
                or a
                jp nz,as_none
                ld a,(ix+A_COST)
                or a
                jp z,as_none
                cp 129
                jp nc,as_none
                ld (aq_cost),a
                ld l,(ix+A_FACING)
                ld h,(ix+A_FACING+1)
                call aq_olddir
                ld (aq_dir),a
                ld a,(ix+A_FRAME)
                IF DEFINED V4
                call aq_alias           ; el pirata de la sala 49: el fotograma con la cabeza que se vio
                ENDIF
                call aq_find
                jr nc,as_found
                ld a,(ix+A_STAND)       ; el fotograma pedido no esta en el traje: el de quieto
                cp (ix+A_FRAME)
                IF DEFINED V4
                jp z,as_none
                call aq_find
                jp c,as_none
                ELSE
                jr z,as_none
                call aq_find
                jr c,as_none
                ENDIF
as_found:       ld a,(hl)               ; pasos de la animacion (bit 7: de una sola vez)
                and $7F
                jr z,as_none
                ld b,a
                ld c,(hl)
                inc hl
                push hl                 ; la tabla de pasos
                ld a,(aq_id)
                add a,a
                inc a
                ld e,a
                ld d,0
                ld hl,ACCNT
                add hl,de
                ld a,(hl)               ; A = contador
                bit 7,c                 ; 10k-3: de una sola vez (ScummVM se queda en el ultimo paso): al acabar la vuelta (contador 8), la ultima
                jr z,as_lp              ; postura, y el contador se queda en 8 (no da la vuelta a 0)
                cp 8
                jr c,as_lp
                ld (hl),8
                ld a,b
                dec a
                jr as_md
as_lp:          ld hl,0
                ld d,0
                ld e,b
                ld c,b                  ; C = pasos
                ld b,8
as_mul:         add hl,hl
                rlca
                jr nc,as_m2
                add hl,de
as_m2:          djnz as_mul             ; HL = contador * pasos
                srl h
                rr l
                srl h
                rr l
                srl h
                rr l
                ld a,l                  ; (el limite de pasos del conversor es 8: cabe en un byte)
as_mod:         cp c
                jr c,as_md
                sub c
                jr as_mod
as_md:          add a,a
                ld e,a
                ld d,0
                pop hl
                add hl,de
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld a,d
                and e
                inc a
                jr z,as_none            ; $FFFF: sin imagen
                ld hl,(aq_blob)
                add hl,de
                ld (aq_fr),hl
                push hl
                pop iy
                IF DEFINED V4
                call aq_scale           ; M3-6 etapa 3: actor escalado: su fotograma escalado (ovf_scale.asm)
                ld a,(aq_scl)
                cp 255
                jp nz,sc_get
                ld a,(aq_scl+1)
                cp 255
                jp nz,sc_get
                ENDIF
                or a
                ret
as_none:        scf
                ret

                IF DEFINED V4
; aq_alias: A = el fotograma del actor, (aq_cost) = su traje -> A = el fotograma que se busca. Traje 87 (pirata de la sala 49): la cabeza (fotogramas 22-29) persiste en los demas
; fotogramas (V3/TOOLS/costume3.py HEAD_ALIAS): se guarda la ultima cabeza vista (aq_pg+3: la palabra de grupo 3, que ninguna sala con parches usa; el valor se comprueba al usarlo)
; y los fotogramas de la lista (aal_t) se buscan con su cabeza: id = 30 + 8 * cabeza + posicion en la lista
aq_alias:       ld b,a
                ld a,(aq_cost)
                ld hl,aq_al
                cp 44
                jr z,aal_a
                cp 87
                ld a,b
                ret nz
                inc hl                  ; el pirata: aq_al + 1
                sub 22
                cp 8
                jr nc,aal_a
                ld a,b                  ; una cabeza (22-29): se guarda
                ld (aq_pg+3),a
                ret
; el ultimo fotograma de guardia (12 -> 0, 17 -> 1) a (HL): los golpes 14-16 llevan el tronco y las piernas del 17 (costume3.py PRIOR_ALIAS). Ego (44): ids 30-32. Pirata (87): con cada
; cabeza, los de aal_x (cabeza * 3 + posicion). (El 13 no se mira: no lo usa la pelea de espadas)
aal_a:          ld a,b
                cp 12
                ld c,0
                jr z,aal_s
                cp 17
                ld c,1
                jr nz,aal_n
aal_s:          ld (hl),c
aal_n:          ld a,b
                sub 14
                cp 3
                jr nc,aal_f             ; no es un golpe
                ld c,a
                ld a,(hl)
                or a
                jr z,aal_f              ; tras el 12: los de siempre
                ld a,l
                cp (aq_al + 1) mod 256
                jr z,aal_pv
                ld a,c
                add a,30
                ret
aal_pv:         call aal_hd             ; 2 * cabeza
                ld e,a
                srl a
                add a,e                 ; 3 * cabeza
                add a,c
                ld e,a
                ld d,0
                ld hl,aal_x
                add hl,de
                ld a,(hl)
                ret
aal_x:          defb 6,7,8,9,10,11,13,18,19,20,21,62
aal_f:          ld a,l                  ; la lista con cabeza: solo el pirata
                cp (aq_al + 1) mod 256
                ld a,b
                ret nz
                ld hl,aal_t
                ld c,0
aal_l:          ld a,(hl)
                or a
                ld a,b
                ret z                   ; no esta en la lista: el mismo
                cp (hl)
                jr z,aal_k
                inc hl
                inc c
                jr aal_l
aal_k:          call aal_hd             ; 2 * cabeza
                add a,a
                add a,a                 ; 8 * cabeza
                add a,c
                add a,30
                ret
aal_hd:         ld a,(aq_pg+3)          ; A = 2 * la cabeza que se vio (0 si ninguna)
                sub 22
                jr c,aal_0
                cp 8
                jr c,aal_h
aal_0:          xor a
aal_h:          and $FE
                ret
aal_t:          defb 1,2,3,12,14,15,16,17,0
                ENDIF

                IF DEFINED V4
; aq_patch: (V4) la clave del actor IX (traje, fotograma, contador de su animacion) a aq_pk y ovd_patch (overlay D) aplica el parche de fondo que le toque. Conserva IY
aq_patch:       ld a,(aq_pat)
                cp 1
                ret z                   ; la sala no lleva parches
                ld a,(ix+A_COST+1)
                or a
                ret nz
                ld a,(ix+A_COST)
                or a
                ret z
                ld (aq_pk),a
                ld a,(ix+A_FRAME)
                ld (aq_pk+1),a
                ld a,(aq_id)
                add a,a
                inc a
                ld e,a
                ld d,0
                ld hl,ACCNT
                add hl,de
                ld a,(hl)
                ld (aq_pk+2),a
                push iy
                ld hl,OVD_PATCH
                call call_ovd
                pop iy
                ld a,(aq_pk)            ; ovd_patch lo pone a 0 si la entrada del parche lleva al actor entero
                cp 1                    ; C si es 0
                ret

; aq_scale: la escala con la que se dibuja el actor IX -> aq_scl (x, y). Como Actor::prepareDrawActorCostume (version 4): si la caja del actor saca
; la escala de una ranura (BXSC bit 15), se recalcula con la posicion ACTUAL (getScaleFromSlot); si no, la de _scalex / _scaley (setupActorScale)
aq_scale:       ld a,(ix+A_SCX)
                ld (aq_scl),a
                ld a,(ix+A_SCY)
                ld (aq_scl+1),a
                ld a,(NBOXES)
                or a
                ret z
                ld a,(ix+A_WBOX)
                cp $FF
                ret z
                ld hl,NBOXES
                cp (hl)
                jr c,asl_i
                ret nz
                dec a
asl_i:          ld e,a
                ld d,0
                ld hl,BXSC
                add hl,de
                add hl,de
                ld a,(hl)
                inc hl
                ld h,(hl)
                ld l,a
                bit 7,h
                ret z
                res 7,h
                ld a,h
                or a
                ret nz
                ld c,l
                inc c                   ; ranura = resto + 1
                push iy
                ld hl,OVE_SLOTSC
                call call_ove           ; HL = escala (1-255)
                pop iy
                ld a,l
                ld (aq_scl),a
                ld (aq_scl+1),a
                ret
                ENDIF

; A = fotograma -> NC y HL = la lista de pasos de la animacion (con el blob en la ventana de datos: aq_blob, aq_cpage), o carry. Busca en el blob
; principal del traje (COSTDIR) y, si la animacion no esta, en el extra (COSTDIR2) y su cadena (10l). Animacion = fotograma * 4 + direccion antigua (aq_dir)
aq_find:        ld l,a
                ld h,0
                add hl,hl
                add hl,hl
                ld a,(aq_dir)
                ld e,a
                ld d,0
                add hl,de
                ld (aq_anim),hl
                IF DEFINED V4
                jp aq_find4
                ELSE
                ld hl,COLD_COSTDIR
                ld a,(aq_small)
                or a
                jr z,aq_f1
                ld hl,SM_COSTDIR
aq_f1:          call aq_cd
                ret nc
                ld hl,COLD_COSTDIR2
                ld a,(aq_small)
                or a
                jr z,aq_f2
                ld hl,SM_COSTDIR2
aq_f2:          call aq_cd
                ret nc
aq_lnk:         ld a,(aq_ce)            ; 10l: no esta en el extra: el blob siguiente de la cadena. El enlace (pagina, direccion; pagina 0 = fin)
                or a                    ; va tras la tabla de animaciones: blob + 3 + 2 * na (costume3.build_blob, pack_data3.add_chain)
                scf
                ret z                   ; sin blob
                ld hl,(aq_blob)         ; (la pagina del blob sigue en la ventana)
                ld e,(hl)
                ld d,0
                add hl,de
                add hl,de
                inc hl
                inc hl
                inc hl
                ld de,aq_ce
                ld bc,3
                ldir
                call aq_cr
                ret nc
                jr aq_lnk
aq_cd:          ld a,(aq_cost)
                ld e,a
                ld d,0
                ld c,l
                ld b,h                  ; BC = base de la tabla
                ld l,e
                ld h,d
                add hl,hl
                add hl,de               ; 3 * traje
                add hl,bc
                ld de,aq_ce
                ld bc,3
                ld a,(aq_small)
                or a
                jr nz,aq_cs
                call cold_rd
                jr aq_cr
aq_cs:          call cls_open           ; salas a 3/4: las tablas estan en CLS_PG; por la ventana (bloque 1), no por el bloque 0, que es este overlay
                ld a,h                  ; (10g: mapear CLS_PG en el bloque 0 quitaba el overlay D de debajo y el Z80 se iba por encima de $8000)
                add a,WINDOW/256
                ld h,a
                ldir
                call cls_close
                ENDIF
aq_cr:          ld a,(aq_ce)
                or a
                scf
                ret z                   ; sin blob
                ld (aq_cpage),a
                call map_page
                ld hl,(aq_ce+1)
                ld (aq_blob),hl
                ld de,(aq_anim)
                ld a,d
                or a
                scf
                ret nz                  ; la animacion no cabe en el u8 del numero de animaciones
                ld a,e
                cp (hl)
                ccf
                ret c                   ; animacion >= numero de animaciones
                inc hl
                inc hl
                inc hl
                add hl,de
                add hl,de
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld a,d
                or e
                scf
                ret z                   ; lista vacia
                ld hl,(aq_blob)
                add hl,de
                or a
                ret

                IF DEFINED V4
; V4 (formato B, M3-6): COSTDIR[traje] = el directorio (pack_data3 --costumes4): u8 grupos, u8 fondos, u16 animaciones (na), grupos x (u8 pagina, u16 direccion) y el
; grupo de cada animacion (u8, 255 = ninguno). Deja en aq_ce la pagina y direccion del grupo y sigue por aq_cr (lista de pasos de la animacion aq_anim)
aq_find4:       ld a,(aq_cost)
                ld l,a
                ld h,0
                ld e,l
                ld d,h
                add hl,hl
                add hl,de               ; 3 * traje
                ld de,COLD_COSTDIR
                add hl,de
                ld de,aq_ce
                ld bc,3
                call cold_rd
                ld a,(aq_ce)
                or a
                scf
                ret z                   ; el traje no tiene datos
                call map_page           ; el directorio a la ventana
                ld hl,(aq_ce+1)
                ld a,(hl)               ; numero de grupos
                inc hl
                inc hl
                ld c,a
                ld e,(hl)
                inc hl
                ld d,(hl)               ; DE = animaciones
                ld hl,(aq_anim)
                or a
                sbc hl,de
                ccf
                ret c                   ; la animacion no esta (anim >= na)
                ld hl,(aq_ce+1)
                ld de,4
                add hl,de               ; los grupos
                ld a,c
                add a,a
                add a,c                 ; 3 * grupos (el directorio de un traje no pasa de 85)
                ld e,a
                ld d,0
                add hl,de
                ld de,(aq_anim)
                add hl,de
                ld a,(hl)               ; grupo de la animacion
                cp 255
                scf
                ret z
                ld l,a
                ld h,0
                ld e,l
                ld d,h
                add hl,hl
                add hl,de
                ld de,(aq_ce+1)
                add hl,de
                ld de,4
                add hl,de
                ld de,aq_ce
                ld bc,3
                ldir                    ; pagina y direccion del grupo
                jp aq_cr
                ENDIF

; HL = angulo -> A = direccion antigua: newDirToOldDir de ScummVM (util.cpp): 71-109 derecha (1), 109-251 de frente (2), 251-289 izquierda (0), el resto de espaldas (3)
aq_olddir:      ld a,h
                or a
                jr nz,aod_hi
                ld a,l
                cp 71
                jr c,aod_up
                cp 110
                jr c,aod_r
                cp 252
                jr c,aod_dn
aod_l:          xor a                   ; 252-255 (y 256-289 abajo): izquierda
                ret
aod_hi:         dec h                   ; 256 + l: solo 256-289 es izquierda (251-289)
                jr nz,aod_up
                ld a,l
                cp 34
                jr c,aod_l
aod_up:         ld a,3
                ret
aod_r:          ld a,1
                ret
aod_dn:         ld a,2
                ret

; ---------------------------------------------------------------------------------------------------------------------------------
;  Dibujo de las celdas del fotograma IY del actor IX (la pagina de su traje esta en la ventana)
; ---------------------------------------------------------------------------------------------------------------------------------
aq_draw:        call aq_ptab            ; 10n: la paleta del actor (ovd_pal.asm)
                IF DEFINED V4
                call aq_ptr4            ; V4: con paleta propia, el color transparente de sus celdas
                ENDIF
                ld l,(ix+A_X)           ; x de pantalla = x - camara + dx
                ld h,(ix+A_X+1)
                ld de,(aq_cam)
                or a
                sbc hl,de
                ld e,(iy+0)
                ld d,0
                bit 7,e
                jr z,acd_dx
                dec d
acd_dx:         add hl,de
                ld (aq_x),hl
                ld l,(ix+A_Y)           ; fila de la sala = y - elevacion + dy
                ld h,(ix+A_Y+1)
                ld e,(ix+A_ELEV)
                ld d,(ix+A_ELEV+1)
                or a
                sbc hl,de
                ld e,(iy+1)
                ld d,0
                bit 7,e
                jr z,acd_dy
                dec d
acd_dy:         add hl,de
                ld (aq_ry),hl
                ld b,(iy+4)
                IF DEFINED V4
                ld a,(aq_spl)           ; el repartido ya tiene sitio (pasada 1)
                or a
                jr nz,acd_fo
                ENDIF
                ld a,(aq_xm)            ; si no caben todos sus sprites no se dibuja a medias
                or a
                jr nz,acd_fx
                ld a,(aq_n)
                add a,b
                cp AC_MAXSPR+1
                ret nc
                jr acd_fo
acd_fx:         ld a,(aq_xn)
                add a,b
                cp AC_XMAX+1
                ret nc
acd_fo:
                ld hl,(aq_x)            ; 10d: lo que cada celda sumaba a x y a la fila, una vez por actor
                ld de,32
                add hl,de
                ld (aq_x32),hl
                ld hl,(aq_ry)
                ld de,HR_TOP+32
                add hl,de
                ld a,(hv_ytop)
                ld e,a
                ld d,0
                or a
                sbc hl,de
                ld (aq_y32),hl
                call aq_mkdec           ; la mascara de la sala bajo el actor (puede quitar aq_mk)
                IF DEFINED V4
                ld hl,(aq_blob)         ; V4: la tabla de fondos del grupo (u16 en +1: su desplazamiento; nfondos x (pagina, direccion))
                inc hl
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld hl,(aq_blob)
                add hl,de
                ld (aq_ctab),hl
                ld b,(iy+4)
                push iy
                pop hl
                ld de,5
                add hl,de
ac4_cell:       ld a,b
                or a
                jp z,acd_end
                ld a,(hl)               ; referencia: posicion cx | cy << 4, fondo e indice de la celda en el fondo
                ld (aq_pos),a
                ld c,a
                inc hl
                ld a,(aq_cpage)         ; (en un fotograma escalado, de W2: solo posicion e indice)
                cp SC_MARK
                jr z,ac4_s2
                ld e,(hl)
                inc hl
                ld d,(hl)
                inc hl
                jr ac4_s3
ac4_s2:         ld d,(hl)
                inc hl
                ld e,0
ac4_s3:         ld (aq_nx),hl
                push bc
                push de                 ; E = fondo, D = indice
                ld a,c
                and $0F
                add a,a
                add a,a
                add a,a
                ld e,a
                ld d,0
                ld hl,(aq_x32)          ; (aq_x + 32)
                add hl,de
                bit 7,h
                jp nz,ac4_skp
                ld (aq_cx),hl
                ld de,319
                or a
                sbc hl,de
                jp nc,ac4_skp
                ld a,c
                srl a
                and $78                 ; 8 * cy
                ld e,a
                ld d,0
                ld hl,(aq_y32)
                add hl,de
                bit 7,h
                jp nz,ac4_skp
                ld a,h
                or a
                jp nz,ac4_skp
                ld a,l
                ld (aq_cy),a
                call aq_slot4           ; el siguiente sprite: posicion, pagina de la hoja; DE = la celda en la hoja
                jp c,ac4_skp
                pop hl                  ; L = fondo, H = indice
                push de                 ; la celda de la hoja
                ld a,(aq_cpage)
                cp SC_MARK
                jr nz,ac4_ns
                ld l,h                  ; fotograma escalado: la celda de 40 B en W2 = bufer + SC_CELL0 + 40 * indice; el transparente, en bufer + SC_TRO
                ld h,0
                ld e,l
                ld d,h
                add hl,hl
                add hl,hl
                add hl,de
                add hl,hl
                add hl,hl
                add hl,hl
                ld de,(aq_fr)
                add hl,de
                ld de,SC_CELL0
                add hl,de
                ld a,(aq_fr+1)
                ld d,a
                ld a,(aq_fr)
                add a,SC_TRO
                ld e,a
                jr nc,ac4_sd
                inc d
ac4_sd:         ld a,(de)
                add a,a
                add a,a
                add a,a
                add a,a
                ld (aq_fl),a
                jr ac4_fl
ac4_ns:         ld c,h                  ; C = indice
                ld h,0
                ld e,l
                ld d,h
                add hl,hl
                add hl,de               ; 3 * fondo
                ld de,(aq_ctab)
                add hl,de
                ld a,(hl)               ; pagina del fondo
                inc hl
                ld e,(hl)
                inc hl
                ld d,(hl)               ; DE = su direccion en la ventana
                push bc
                call map_page           ; (conserva HL y DE)
                pop bc
                ld l,c
                ld h,0
                add hl,hl
                add hl,de
                ld a,(hl)
                inc hl
                ld h,(hl)
                ld l,a
                add hl,de               ; HL = el registro de la celda: banderas, 32 B de pixeles, 8 de forma
                ld a,(hl)
                inc hl
                ld (aq_fl),a
ac4_fl:         ld a,(aq_pal)           ; color transparente: con paleta propia el que ella no da; si no, el de la celda (nibble alto de las banderas)
                or a
                ld a,(aq_ptr)
                jr nz,ac4_t
                ld a,(aq_fl)
                rrca
                rrca
                rrca
                rrca
                and 15
ac4_t:          rlca
                rlca
                rlca
                rlca
                ld c,a
                ld a,(aq_cx+1)
                or c
                push hl
                ld hl,(aq_xh)
                ld (hl),a
                pop hl
                pop de                  ; la celda de la hoja (solo llega a la sombra del bloque 0)
                ld a,(aq_pal)
                or a
                jr nz,ac4_pal
                ld bc,32
                ldir
                jr ac4_sh
ac4_pal:        ld b,AQ_PT/256          ; la paleta del actor nibble a nibble (E acaba en multiplo de 32: las celdas estan alineadas)
ac4_pl:         ld a,(hl)
                inc hl
                push af
                rrca
                rrca
                rrca
                rrca
                and 15
                ld c,a
                ld a,(bc)
                rlca
                rlca
                rlca
                rlca
                ex af,af'
                pop af
                and 15
                ld c,a
                ld a,(bc)
                ld c,a
                ex af,af'
                or c
                ld (de),a
                inc de
                ld a,e
                and 31
                jr nz,ac4_pl
ac4_sh:         ld de,aq_mt             ; la forma -> mascara (con la de la sala y el recorte)
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                call acd_mput
                jr ac4_nx
ac4_skp:        pop de
ac4_nx:         call aq_mapc            ; las referencias estan en la pagina del grupo (o en W2)
                ld hl,(aq_nx)
                pop bc
                dec b
                jp ac4_cell
                ELSE
                ld hl,(aq_blob)         ; 10d: la tabla de celdas del traje, una vez por actor
                inc hl
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld hl,(aq_blob)
                add hl,de
                ld (aq_ctab),hl
                ld b,(iy+4)
                push iy
                pop hl
                ld de,5
                add hl,de
acd_cell:       ld a,b
                or a
                jp z,acd_end
                ld a,(hl)               ; referencia: cx | cy << 4 y el indice de la celda en el fondo de celdas del traje
                ld (aq_pos),a
                ld c,a                  ; (y en C)
                inc hl
                ld e,(hl)
                inc hl
                ld (aq_nx),hl           ; la siguiente referencia
                ld d,0
                ld hl,(aq_ctab)
                add hl,de
                add hl,de
                ld a,(hl)
                inc hl
                ld h,(hl)
                ld l,a                  ; HL = offset de la celda (banderas, forma, mascara, color)
                ld de,(aq_blob)
                add hl,de
                push bc
                push hl                 ; la celda (sus banderas: bit 0 mascara completa, bit 1 color uniforme)
                ld a,c
                and $0F
                add a,a
                add a,a
                add a,a
                ld e,a
                ld d,0
                ld hl,(aq_x32)          ; (aq_x + 32)
                add hl,de
                bit 7,h
                jp nz,acd_skp2
                ld (aq_cx),hl
                ld de,319
                or a
                sbc hl,de
                jp nc,acd_skp2
                ld a,c                  ; y de la celda de pantalla = fila de la sala + 8 * cy + HR_TOP - ytop (+32 del sprite)
                srl a
                and $78                 ; 8 * cy
                ld e,a
                ld d,0
                ld hl,(aq_y32)          ; (aq_ry + HR_TOP + 32 - hv_ytop)
                add hl,de
                bit 7,h
                jp nz,acd_skp2
                ld a,h
                or a
                jp nz,acd_skp2
                ld a,l
                ld (aq_cy),a
                sub 32                  ; 10d: directo (aq_drc = 1) si no hay mascara de la sala y las 8 filas caen en [AC_YMIN, AC_YMAX):
                jr c,acd_nd             ; entonces aq_mask_px no se llama y aq_clip no cambia nada (ver aq_clip)
                cp AC_YMIN
                jr c,acd_nd
                add a,7                 ; 10k-2: la ultima fila antes de hv_ymax (16 + W; antes AC_YMAX = 144)
                ld hl,hv_ymax
                cp (hl)
                jr nc,acd_nd
                ld a,(aq_mk)
                or a
                jr nz,acd_nd
                inc a
                jr acd_sd
acd_nd:         xor a
acd_sd:         ld (aq_drc),a
                call aq_slot            ; el siguiente sprite (normal o extra): su posicion escrita y donde van forma, mascara y colores
                jp c,acd_skp2
                pop hl                  ; la celda
                ld a,(hl)               ; banderas (A sobrevive a ldi)
                inc hl
                ld de,(aq_sp)           ; forma
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                push af
                ld c,a
                ld a,(aq_drc)
                or a
                jr z,acd_ms             ; el camino de siempre (aq_mt y acd_mput)
                bit 0,c
                jr nz,acd_df
                ld de,(aq_sm)           ; directo: la mascara de la celda a los registros del sprite
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                jr acd_c0
acd_df:         ex de,hl                ; directo, mascara completa
                ld hl,(aq_sm)
                call acd_ff
                ex de,hl
                jr acd_c0
acd_ms:         bit 0,c
                jr z,acd_m1
                push hl                 ; mascara completa
                ld hl,aq_mt
                call acd_ff
                pop hl
                call acd_mput
                jr acd_c0
acd_m1:         ld de,aq_mt
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                call acd_mput
acd_c0:         pop af
                ld c,a
                ld a,(aq_pal)
                or a
                ld a,c
                jr nz,acd_pc            ; 10n: con paleta del actor los colores pasan por AQ_PT
                bit 1,a
                jr z,acd_c1
                ld a,(hl)               ; color uniforme
                ld hl,(aq_sc)
                call acd_fa
                jr acd_skip
acd_c1:         ld de,(aq_sc)
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                jr acd_skip
acd_pc:         ld de,(aq_sc)
                ld b,8
                bit 1,a
                jr z,acd_p1
                ld a,(hl)               ; color uniforme
                call acd_rm
                ex de,hl
                call acd_fa
                jr acd_skip
acd_p1:         ld a,(hl)
                inc hl
                call acd_rm
                ld (de),a
                inc de
                djnz acd_p1
                jr acd_skip
acd_skp2:       pop hl                  ; (la celda)
acd_skip:       ld hl,(aq_nx)
                pop bc
                dec b
                jp acd_cell
                ENDIF
acd_end:
                IF DEFINED V4
                jp aq_mapc
                ELSE
                ld a,(aq_cpage)         ; la mascara de la sala movio la ventana: el traje vuelve
                jp map_page
                ENDIF
acd_ff:         ld a,$FF                ; 8 bytes desde HL con A ($FF en acd_ff)
acd_fa:         ld (hl),a
                inc hl
                ld (hl),a
                inc hl
                ld (hl),a
                inc hl
                ld (hl),a
                inc hl
                ld (hl),a
                inc hl
                ld (hl),a
                inc hl
                ld (hl),a
                inc hl
                ld (hl),a
                ret

; la mascara de la celda (aq_mt), sin los pixeles que tapa la sala ni las lineas que caen fuera de la sala en pantalla, a los registros del sprite; conserva HL
acd_mput:       push hl
                ld a,(aq_mk)
                or a
                call nz,aq_mask_px
                call aq_clip
                IF DEFINED V4
                call aq_txclip          ; y sin los que tapa el texto de los mensajes
                ENDIF
                ld hl,aq_mt
                ld de,(aq_sm)
                ldi                     ; (10d: 8 ldi en vez de ldir)
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                ldi
                pop hl
                ret

                IF DEFINED V4
; ---------------------------------------------------------------------------------------------------------------------------------
;  El texto de los mensajes delante de los sprites: en la placa los sprites se dibujan siempre encima del bitmap, asi que la celda (aq_mt; posicion aq_cx = x de
;  pantalla + 32, aq_cy = linea + 32) pierde los pixeles que caen en las franjas negras del mensaje (TXL: ui4m.asm tx_add; columnas de la SALA, que se pasan a pantalla
;  con aq_cam). Las franjas son de celdas de 8 pixeles enteras, como el papel negro que pone el mensaje. Cambia AF, BC, DE y HL.
ATX_A           equ HR_BM+$1900+96      ; (la zona de ovd_patch.asm: el parche solo se aplica en la pasada 1)

aq_txclip:      ld a,(TXL+1)
                or a
                ret z
                ld b,a
                ld hl,TXL+2
atx_l:          push bc
                push hl
                call atx_one
                pop hl
                ld de,4
                add hl,de
                pop bc
                djnz atx_l
                ret

; HL = una franja: columna primera y ultima de la sala, linea de pantalla, lineas
atx_one:        push hl
                inc hl
                inc hl
                ld e,(hl)               ; linea
                inc hl
                ld c,(hl)               ; lineas
                ld d,0
                ld hl,32
                add hl,de               ; (+ 32, como aq_cy)
                ld a,(aq_cy)
                ld e,a
                or a
                sbc hl,de               ; HL = r0: la fila de la celda donde empieza la franja (con signo)
                ld e,c
                ld d,0
                ex de,hl
                add hl,de               ; HL = r1 = r0 + lineas
                call atx_cl
                ld c,a                  ; C = r1 (0..8)
                ex de,hl
                call atx_cl
                ld b,a                  ; B = r0 (0..8)
                pop hl
                ld a,c
                sub b
                ret z
                ret c                   ; la franja no pasa por la celda
                ld c,a                  ; C = filas tapadas
                push bc
                ld e,(hl)               ; columna primera
                inc hl
                ld a,(hl)               ; ultima
                push af
                ld l,e
                ld h,0
                call atx_px
                call atx_cl
                ld (ATX_A),a            ; a = primer pixel de la celda tapado
                pop af
                ld l,a
                ld h,0
                inc hl                  ; (la ultima 255 = fuera por la derecha: 256, sin desbordar)
                call atx_px
                call atx_cl             ; A = b = el siguiente al ultimo tapado
                ld hl,ATX_A
                cp (hl)
                jr z,atx_no
                jr c,atx_no
                ld e,(hl)
                call atx_sr
                ld d,a                  ; $FF >> b
                ld a,e
                call atx_sr             ; $FF >> a
                xor d                   ; los pixeles a..b-1 (bit 7 = el de la izquierda)
                cpl                     ; los que se quedan
                pop bc
                ld e,b
                ld d,0
                ld hl,aq_mt
                add hl,de
                ld b,c
                ld c,a
atx_m:          ld a,(hl)
                and c
                ld (hl),a
                inc hl
                djnz atx_m
                ret
atx_no:         pop bc
                ret

; HL = columna de la sala -> HL = su primer pixel respecto a la celda: 8 * columna - aq_cam (x de pantalla) - (aq_cx - 32)
atx_px:         add hl,hl
                add hl,hl
                add hl,hl
                ld de,32
                add hl,de
                ld de,(aq_cam)
                or a
                sbc hl,de
                ld de,(aq_cx)
                or a
                sbc hl,de
                ret

; HL (con signo) -> A = HL recortado a 0..8 (conserva HL)
atx_cl:         bit 7,h
                jr nz,atc_0
                ld a,h
                or a
                jr nz,atc_8
                ld a,l
                cp 9
                ret c
atc_8:          ld a,8
                ret
atc_0:          xor a
                ret

; A = n (0..8) -> A = $FF >> n (cambia B)
atx_sr:         ld b,a
                ld a,$FF
                inc b
                dec b
                ret z
atx_s1:         srl a
                djnz atx_s1
                ret
                ENDIF

; pone a 0 las filas de la mascara (aq_mt) cuya linea de pantalla esta fuera de [AC_YMIN, AC_YMAX); la y del sprite es aq_cy (linea + 32)
aq_clip:        ld a,(aq_cy)
                sub 32                  ; A = linea de pantalla de la fila 0 (puede ser negativa: carry)
                jr c,acl_neg
                cp AC_YMIN
                jr c,acl_top
                ld b,a                  ; 10k-2: el borde de abajo es hv_ymax (16 + W; antes AC_YMAX = 144)
                ld a,(hv_ymax)
                sub b                   ; filas hasta el borde
                jr c,acl_all
                jr z,acl_all
                cp 8
                ret nc                  ; las 8 filas caben: todas dentro
                jr acl_tail             ; deja las primeras A filas
acl_neg:        neg                     ; A = -linea (1..32): es la linea 0 + (negativa)
                add a,AC_YMIN           ; filas fuera por arriba = AC_YMIN + (-linea)
                jr acl_head
acl_top:        ld b,a
                ld a,AC_YMIN
                sub b                   ; filas fuera por arriba = AC_YMIN - linea
acl_head:       cp 8
                jr nc,acl_all
                ld b,a                  ; B = filas a borrar al principio (1..7)
                ld de,aq_mt
acl_h:          xor a
                ld (de),a
                inc de
                djnz acl_h
                ret
acl_tail:       ld c,a                  ; C = filas que quedan (0..7)
                ld b,0
                ld hl,aq_mt
                add hl,bc
                ld a,8
                sub c
                ld b,a
acl_t:          ld (hl),0
                inc hl
                djnz acl_t
                ret
acl_all:        ld hl,aq_mt
                ld b,8
acl_a:          ld (hl),0
                inc hl
                djnz acl_a
                ret

; ---------------------------------------------------------------------------------------------------------------------------------
;  Mascara de profundidad por pixel (TOOLS/lfl2gfx.py mask_blob, en DATA.BIN; CURRD+15 = pagina y direccion). aq_mkdec decide si se usa para el
;  actor IX (la sala la tiene, la caja del actor tiene mascara y el fotograma cabe en la ventana de 8 tiras x 64 filas) y decodifica en MKBUF
;  la ventana que cubre el fotograma: aq_ns = ancho en celdas + 2 tiras de 8 pixeles (la tira k es la s0 + k de la sala) de aq_rh = alto * 8 filas
;  (la primera es la fila aq_ry de la sala). Cada celda toma sus 8 columnas de la tira de su columna y de la siguiente, desplazadas aq_sh bits.
; ---------------------------------------------------------------------------------------------------------------------------------
aq_mkdec:       xor a
                ld (aq_mk),a
                ld a,(CURRD+15)
                or a
                ret z
                ld (aq_mpg),a
                ld hl,(CURRD+16)
                ld (aq_mbl),hl
                bit 3,(ix+A_FLAGS)      ; 10k-3: _forceClip (clase 21, como el salto por el agujero de la sala 183): mascara 1
                jr nz,mk_box
                bit 4,(ix+A_FLAGS)      ; si no, la clase 20 (NeverClip): sin mascara
                ret nz
                ld a,(ix+A_WBOX)
                cp 255                  ; 10a: sin caja (kOldInvalidBox: el actor ignora las cajas, como Indy al salir por la puerta del gimnasio): en v3 la mascara
                jr z,mk_box             ; es 1 (getMaskFromBox de ScummVM, WORKAROUND de los bugs #791 y #897); antes se quedaba sin mascara
                ld hl,NBOXES
                cp (hl)
                ret nc
                ld c,a
                ld b,0
                call box_addr
                ret c
                ld de,16
                add hl,de
                ld a,(hl)               ; mascara de la caja
                or a
                ret z
                IF DEFINED V4
                call mk_plane           ; v4: la mascara de la caja es el plano (1-3) que tapa al actor (Actor::drawCostume: _zbuf = getMaskFromBox, recortada a los planos de la sala)
                ENDIF
mk_box:         ld a,(iy+2)             ; ancho en celdas: con el desplazamiento caben 8 tiras
                cp 7
                ret nc
                add a,2
                ld (aq_ns),a
                ld a,(iy+3)             ; alto en celdas: 64 filas como mucho
                cp 9
                ret nc
                add a,a
                add a,a
                add a,a
                ld (aq_rh),a
                ld hl,(aq_x)            ; columna de la sala del borde izquierdo del fotograma
                ld de,(aq_cam)
                add hl,de
                ld a,l                  ; 10a: la columna puede ser negativa (el actor asoma por el borde izquierdo de la sala: la puerta del gimnasio);
                and 7                   ; antes se quitaba la mascara entera y el actor salia por delante de la pared
                ld (aq_sh),a
                sra h                   ; tira = columna / 8 con signo (hacia abajo)
                rr l
                sra h
                rr l
                sra h
                rr l
                ld a,h
                or a
                jr z,mk_pos
                inc a
                ret nz                  ; menos de -256: fuera
                ld a,l
                cp $F8
                ret c                   ; mas de 8 tiras a la izquierda de la sala: no se ve nada del fotograma
                jr mk_s0
mk_pos:         ld a,l
                cp $F8
                ret nc                  ; (las tiras 248-255 no existen: aq_s0 >= $F8 quiere decir -8..-1)
mk_s0:          ld (aq_s0),a
                ld a,(aq_mpg)
                call map_page
                ld hl,MKBUF
                ld (aq_dd),hl
                xor a
                ld (aq_k),a             ; tira k de la ventana
mk_strip:       ld hl,(aq_dd)           ; la tira, a ceros: 10d, solo sus aq_rh filas (las celdas caen dentro del fotograma: costume3.py
                ld (hl),0               ; las saca de su rejilla de ancho x alto; las filas de mas abajo no se leen)
                ld a,(aq_rh)
                sub 2
                jr c,mk_z
                inc a
                ld c,a
                ld b,0
                ld d,h
                ld e,l
                inc de
                ldir
mk_z:
                ld a,(aq_s0)
                ld hl,aq_k
                add a,(hl)              ; tira de la sala = s0 + k
                ld e,a
                sbc a,a
                ld d,a                  ; D = $FF si la suma ha dado la vuelta
                ld a,(aq_s0)
                cp $F8
                sbc a,a                 ; $FF si s0 >= 0
                xor d                   ; 10a: vale si s0 >= 0 y no da la vuelta, o si s0 < 0 (-8..-1) y la da (la tira ya es >= 0)
                jp z,mk_next
                ld a,e
                ld hl,(aq_mbl)
                cp (hl)
                jp nc,mk_next           ; fuera de la sala
                ld l,a
                ld h,0
                add hl,hl
                ld de,(aq_mbl)
                add hl,de
                inc hl
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld a,d
                or e
                jp z,mk_next            ; tira vacia
                ld hl,(aq_mbl)
                add hl,de
                ld (aq_dp),hl
                ld hl,(aq_ry)
                ld a,h                  ; fila de la ventana por la que va el decodificador = -ry
                cpl
                ld h,a
                ld a,l
                cpl
                ld l,a
                inc hl
                ld (aq_dr),hl
                IF DEFINED V4
                xor a
                ld (aq_dv),a            ; V4: ninguna tirada literal en curso
                ENDIF
mk_run:         ld hl,(aq_dp)
                IF DEFINED V4
; V4 (V4/ESTUDIO_V4.md, mascaras de las salas de 200 filas): tramos como los de ScummVM, 1xxxxxxx v = repetir v xxxxxxx veces; 0nnnnnnn b1..bn = n bytes literales
; (lfl2gfx.mask_blob_objs literal=True). Cada byte literal se trata como un tramo de 1 fila; aq_dv cuenta los que faltan
                ld a,(aq_dv)
                or a
                jr z,mk_hd
                dec a
                ld (aq_dv),a
                ld a,1                  ; un byte literal = un tramo de 1 fila
                jr mk_val
mk_hd:          ld a,(hl)
                or a
                jp z,mk_next
                inc hl
                bit 7,a
                jr nz,mk_rep
                ld (aq_dv),a
                ld (aq_dp),hl
                jr mk_run
mk_rep:         and $7F
mk_val:         ld c,(hl)               ; valor
                inc hl
                ld (aq_dp),hl
                ld e,a
                ELSE
                ld a,(hl)
                or a
                jp z,mk_next
                inc hl
                ld c,(hl)               ; valor
                inc hl
                ld (aq_dp),hl
                ld e,a
                ENDIF
                ld d,0                  ; DE = longitud
                ld hl,(aq_dr)           ; HL = inicio del tramo; el siguiente empieza donde acaba este
                push hl
                add hl,de
                ld (aq_dr),hl           ; HL = fin del tramo
                pop de                  ; DE = inicio
                bit 7,h
                jr nz,mk_run            ; acaba antes de la ventana (fin < 0)
                ld a,h
                or l
                jr z,mk_run             ; fin = 0: tampoco entra
                ld a,c
                or a
                jr z,mk_run             ; valor 0: ya esta a ceros
                bit 7,d
                jr z,mk_s1
                ld de,0                 ; inicio = max(inicio, 0)
mk_s1:          ld a,d
                or a
                jp nz,mk_next           ; empieza a partir de la fila 256: nada mas entra
                ld a,(aq_rh)
                cp e
                jp z,mk_next            ; inicio >= alto de la ventana: la tira ha acabado (los demas tramos empiezan despues)
                jp c,mk_next
                ld a,h                  ; fin = min(fin, alto)
                or a
                jr nz,mk_cap
                ld a,(aq_rh)
                cp l
                jr nc,mk_e1
mk_cap:         ld a,(aq_rh)
                ld l,a
mk_e1:          ld a,l
                sub e                   ; A = filas del tramo dentro de la ventana
                jr z,mk_run
                ld b,a
                ld hl,(aq_dd)
                add hl,de               ; destino = tira + inicio (D = 0)
                ld a,c
mk_f:           ld (hl),a
                inc hl
                djnz mk_f
                jr mk_run
mk_next:        ld hl,(aq_dd)
                ld de,64
                add hl,de
                ld (aq_dd),hl
                ld hl,aq_k
                inc (hl)
                ld a,(aq_ns)
                cp (hl)
                jp nz,mk_strip
                ld a,1
                ld (aq_mk),a
                call mk_objs            ; 10g-3: las mascaras de los objetos que se dibujan sustituyen a la de la sala bajo ellos
                IF DEFINED V4
                jp aq_mapc              ; el traje (o W2, con un actor escalado) vuelve a la ventana de datos
                ELSE
                ld a,(aq_cpage)         ; el traje vuelve a la ventana de datos
                jp map_page
                ENDIF

; 10g-3 (el fallo 3 de la placa: Indy pasaba por delante de las cartas del despacho, sala 2). Mascaras de los objetos, copiado de V2 (ENGINE/mask_px.inc):
; Gdi::decodeMask de ScummVM: al dibujar un objeto, su mascara SUSTITUYE (decompressMaskImg; en EGA transpStrip es siempre falso) a la de la sala en sus
; tiras y filas, ceros incluidos; se aplican en el orden de HR_DLIST (el ultimo dibujado gana). Tras la mascara de la sala (aq_mbl) va la tabla de objetos
; (TOOLS/lfl2gfx.py mask_blob_objs): su desplazamiento esta en la palabra anterior a aq_mbl; por objeto de la sala: tira, tiras, fila, filas y u16 de sus tramos
; (0: nada que aplicar). Variables en aq_mt: +0 objetos que faltan, +1 destino de la tira en MKBUF (0: fuera de la ventana), +3 siguiente tramo, +5 filas hechas
; de la tira, +6 tiras que faltan, +7 tira de la ventana de la primera del objeto (con signo). La pagina de la mascara sigue en la ventana (aq_mkdec)
mk_objs:        ld a,(hv_ndl)
                or a
                ret z
                push ix
                ld (aq_mt),a
mo_obj:         ld a,(hv_ndl)
                ld hl,aq_mt
                sub (hl)
                ld e,a
                ld d,0
                ld hl,HR_DLIST
                add hl,de
                ld a,(hl)               ; objeto (indice en la lista de la sala)
                ld hl,(aq_mbl)
                dec hl
                ld d,(hl)
                dec hl
                ld e,(hl)
                ld hl,(aq_mbl)
                add hl,de               ; HL = tabla de objetos
                ld c,(hl)
                inc hl
                cp c
                jp nc,mo_nx             ; la sala no tiene tantos
                ld e,a
                ld d,0
                push hl
                ld h,d
                ld l,e
                add hl,hl
                add hl,de
                add hl,hl               ; 6 * objeto
                pop de
                add hl,de
                push hl
                pop ix                  ; IX = entrada del objeto
                IF DEFINED V4
                ld hl,NROBJ            ; (2026-12-08) la posicion de AHORA (OB_X, OB_Y * 8 de su registro), como la imagen (hr_osync): drawObject x,y mueve el objeto
                cp (hl)                 ; y la tabla tiene la del fichero (sala 58, el bosque: todos sus trozos estan en 0,0; la mascara del trozo 27 tapaba la cabeza del ego)
                jr nc,mo_tab
                ld l,a
                ld h,0
                ld d,h
                ld e,l
                add hl,hl
                add hl,de
                add hl,hl
                add hl,de
                add hl,hl               ; 14 * objeto
                ld de,(OBJP)
                add hl,de
                inc hl
                inc hl
                ld a,(hl)               ; OB_X (x / 8 = tira)
                ld (aq_osx),a
                inc hl
                ld a,(hl)               ; OB_Y (y / 8)
                cp 32
                jr nc,mo_ty             ; (no cabe en un byte: la del fichero)
                add a,a
                add a,a
                add a,a
                jr mo_sy
mo_tab:         ld a,(ix+0)
                ld (aq_osx),a
mo_ty:          ld a,(ix+2)
mo_sy:          ld (aq_osy),a
                ENDIF
                ld a,(ix+4)
                or (ix+5)
                jp z,mo_nx              ; sin mascara que aplicar
                IF DEFINED V4
                ld a,(aq_osx)
                ELSE
                ld a,(ix+0)             ; (V3: la del fichero; el overlay D no tiene sitio)
                ENDIF
                ld hl,aq_s0
                sub (hl)
                ld (aq_mt+7),a          ; tira de la ventana de su primera tira
                bit 7,a
                jr nz,mo_neg
                ld hl,aq_ns
                cp (hl)
                jp nc,mo_nx             ; empieza despues de la ventana
                jr mo_in
mo_neg:         add a,(ix+1)            ; tira + tiras: con acarreo y distinta de 0 llega a la ventana
                jp z,mo_nx
                jp nc,mo_nx
mo_in:          ld l,(ix+4)
                ld h,(ix+5)
                ld de,(aq_mbl)
                add hl,de
                ld (aq_mt+3),hl
                ld a,(ix+1)
                ld (aq_mt+6),a
mo_strip:       xor a
                ld (aq_mt+5),a
                ld a,(aq_mt+7)          ; destino de la tira: MKBUF + 64 * tira, o 0 si esta fuera de la ventana
                bit 7,a
                jr nz,mo_out
                ld hl,aq_ns
                cp (hl)
                jp nc,mo_nx             ; laberinto: pasada la ventana, las demas tiras del objeto tampoco entran (sus tramos no hace falta recorrerlos)
                rrca
                rrca
                ld d,a
                and $3F
                ld h,a
                ld a,d
                and $C0
                ld l,a
                ld de,MKBUF
                add hl,de
                ld (aq_mt+1),hl
mo_run:         ld hl,(aq_mt+3)
                ld b,(hl)               ; longitud
                inc hl
                ld c,(hl)               ; valor
                inc hl
                ld (aq_mt+3),hl
                ld a,(aq_mt+5)
                ld d,a                  ; filas ya hechas
                add a,b
                ld (aq_mt+5),a
                IF DEFINED V4
                ld a,(aq_osy)           ; fila de la sala del tramo - fila de la sala de la ventana 0
                ELSE
                ld a,(ix+2)
                ENDIF
                add a,d
                ld l,a
                ld a,0
                adc a,a
                ld h,a
                ld de,(aq_ry)
                or a
                sbc hl,de
                ld de,(aq_mt+1)
                call mo_fill
                ld a,(aq_mt+5)
                cp (ix+3)
                jr c,mo_run
mo_ns:          ld hl,aq_mt+7
                inc (hl)
                ld hl,aq_mt+6
                dec (hl)
                jr nz,mo_strip
mo_nx:          ld hl,aq_mt
                dec (hl)
                jp nz,mo_obj
                pop ix
                ret
mo_out:         ld hl,(aq_mt+3)         ; laberinto: tira antes de la ventana: solo se pasa por encima de sus tramos (suman las filas del objeto)
                ld c,(ix+3)
                xor a
mo_sk:          add a,(hl)
                inc hl
                inc hl
                cp c
                jr c,mo_sk
                ld (aq_mt+3),hl
                jr mo_ns

                IF DEFINED V4
; (V4: mo_fill esta en el residente, mofill.inc)
                ELSE
; HL = fila de la ventana del primer byte (con signo), DE = tira en MKBUF, B = longitud, C = valor: lo escribe recortado a la ventana (aq_rh filas)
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

; AND NOT de la mascara de la sala sobre las 8 filas de aq_mt para la celda aq_pos: columna cx y fila cy del fotograma (la ventana empieza en el fotograma)
aq_mask_px:     push hl
                ld a,(aq_pos)
                ld c,a
                and $0F
                ld b,a                  ; B = tira de la ventana
                rrca
                rrca
                ld d,a
                and $3F
                ld h,a
                ld a,d
                and $C0
                ld l,a                  ; HL = 64 * tira
                ld de,MKBUF
                add hl,de
                ld a,c
                srl a
                srl a
                srl a
                srl a
                add a,a
                add a,a
                add a,a                 ; fila de la celda en la ventana
                ld e,a
                ld d,0
                add hl,de
                push iy                 ; fase 10d: IY = la tira siguiente y una variante del bucle por desplazamiento (antes, un bucle de
                push hl                 ; desplazamientos por fila: mp_s, mp_r y mp_a eran un tercio de una vuelta con 6 actores)
                pop iy
                ld bc,64
                add iy,bc
                ld de,aq_mt
                ld a,(aq_sh)
                add a,a
                ld c,a
                ld b,0
                push hl
                ld hl,mp_tab
                add hl,bc
                ld a,(hl)
                inc hl
                ld h,(hl)
                ld l,a
                ex (sp),hl              ; en la pila, la variante; HL = la tira
                ld b,8
                ret
mp_done:        pop iy
                pop hl
                ret
mp_tab:         defw mp_v0,mp_v1,mp_v2,mp_v3,mp_v4,mp_v5,mp_v6,mp_v7
mp_v0:          ld a,(hl)               ; sin desplazamiento: solo la tira
                cpl
                ld c,a
                ld a,(de)
                and c
                ld (de),a
                inc de
                inc hl
                djnz mp_v0
                jp mp_done
mp_v1:          ld c,(iy+0)             ; (tira << 1) | (siguiente >> 7)
                ld a,(hl)
                sla c
                rla
                cpl
                ld c,a
                ld a,(de)
                and c
                ld (de),a
                inc de
                inc hl
                inc iy
                djnz mp_v1
                jp mp_done
mp_v2:          ld c,(iy+0)             ; (tira << 2) | (siguiente >> 6)
                ld a,(hl)
                sla c
                rla
                sla c
                rla
                cpl
                ld c,a
                ld a,(de)
                and c
                ld (de),a
                inc de
                inc hl
                inc iy
                djnz mp_v2
                jp mp_done
mp_v3:          ld c,(iy+0)             ; (tira << 3) | (siguiente >> 5)
                ld a,(hl)
                sla c
                rla
                sla c
                rla
                sla c
                rla
                cpl
                ld c,a
                ld a,(de)
                and c
                ld (de),a
                inc de
                inc hl
                inc iy
                djnz mp_v3
                jp mp_done
mp_v4:          ld c,(iy+0)             ; (tira << 4) | (siguiente >> 4)
                ld a,(hl)
                sla c
                rla
                sla c
                rla
                sla c
                rla
                sla c
                rla
                cpl
                ld c,a
                ld a,(de)
                and c
                ld (de),a
                inc de
                inc hl
                inc iy
                djnz mp_v4
                jp mp_done
mp_v5:          ld c,(iy+0)             ; (tira << 5) | (siguiente >> 3) = byte bajo de (tira:siguiente) >> 3 (10d)
                ld a,(hl)
                srl a
                rr c
                srl a
                rr c
                srl a
                rr c
                ld a,c
                cpl
                ld c,a
                ld a,(de)
                and c
                ld (de),a
                inc de
                inc hl
                inc iy
                djnz mp_v5
                jp mp_done
mp_v6:          ld c,(iy+0)             ; (tira << 6) | (siguiente >> 2) = byte bajo de (tira:siguiente) >> 2 (10d)
                ld a,(hl)
                srl a
                rr c
                srl a
                rr c
                ld a,c
                cpl
                ld c,a
                ld a,(de)
                and c
                ld (de),a
                inc de
                inc hl
                inc iy
                djnz mp_v6
                jp mp_done
mp_v7:          ld c,(iy+0)             ; (tira << 7) | (siguiente >> 1) = byte bajo de (tira:siguiente) >> 1 (10d)
                ld a,(hl)
                srl a
                rr c
                ld a,c
                cpl
                ld c,a
                ld a,(de)
                and c
                ld (de),a
                inc de
                inc hl
                inc iy
                djnz mp_v7
                jp mp_done

                IF DEFINED V4
; V4 (formato B): el siguiente sprite de la pasada: escribe su posicion (x bajo e y; el nibble alto de x lo escribe el dibujo con aq_xh, que es el del transparente)
; y la pagina de su celda en la hoja (campo 29); aq_sm = donde va su mascara. Salida: DE = la celda de la hoja (32 * pagina). Carry si no hay hueco.
; La ranura s (0-62 normales, 63 + j los extra) lleva la pagina aq_shp(s)
aq_slot4:       ld a,(aq_xm)
                or a
                jr nz,s4_x
                ld a,(aq_lim)
                ld c,a
                ld a,(aq_n)
                cp c
                jr c,s4_ok
                ld a,(aq_spl)           ; el repartido sigue en los extra
                or a
                jr nz,s4_x
                scf
                ret
s4_ok:          ld (2100),a
                ld c,a
                inc a
                ld (aq_n),a
                ld a,1
                ld (2101),a
                ld hl,(aq_cx)
                ld a,l
                ld (2102),a
                ld a,(aq_cy)
                ld (2104),a
                ld hl,2103
                ld (aq_xh),hl
                ld hl,2121
                ld (aq_sm),hl
                ld a,c
                call aq_shp
                ld (2130),a
                jr s4_c
s4_x:           ld a,(aq_xn)
                cp AC_XMAX
                jr c,s4_xok
                scf
                ret
s4_xok:         ld c,a                  ; j: su entrada es $0000 + 32 * j y sus campos no cruzan un limite de 256 B
                inc a
                ld (aq_xn),a
                ld a,c
                rrca
                rrca
                rrca
                ld h,a
                and $E0
                ld l,a
                xor h
                ld h,a                  ; HL = 32 * j
                inc l
                ld a,(aq_cx)
                ld (hl),a               ; x bajo (+1)
                inc l
                ld (aq_xh),hl           ; el nibble alto (+2)
                inc l
                ld a,(aq_cy)
                ld (hl),a               ; y (+3)
                ld a,l
                add a,20-3
                ld l,a
                ld (aq_sm),hl           ; la mascara (+20)
                ld a,c
                add a,63
                call aq_shp
                ld c,a
                ld a,l
                add a,29-20
                ld l,a
                ld (hl),c               ; la pagina (+29)
                ld a,c
s4_c:           ld l,a                  ; DE = 32 * pagina
                ld h,0
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                ex de,hl
                or a
                ret
; A = ranura (0-77) -> A = su pagina en la hoja del bloque 0 (libres: 16-62, 67-95 y 224-239; las 63-66 son los POKE de la FPGA)
aq_shp:         cp 47
                jr nc,ash_1
                add a,16
                ret
ash_1:          cp 76
                jr nc,ash_2
                add a,20
                ret
ash_2:          add a,148
                ret
; la pagina del traje del actor que se dibuja (aq_cpage) a la ventana de datos; con SC_MARK (actor escalado), la pagina de trabajo W2. Conserva HL y DE
aq_mapc:        ld a,(aq_cpage)
                cp SC_MARK
                jp nz,map_page
                ld a,OVS_PAGE
                jp map_phys
; aq_pal != 0: aq_ptr = el primer codigo de 0-15 que la paleta del actor (AQ_PT) no da: su color transparente
aq_ptr4:        ld a,(aq_pal)
                or a
                ret z
                ld c,0
apr_l:          ld hl,AQ_PT
                ld b,16
apr_s:          ld a,(hl)
                cp c
                jr z,apr_n
                inc hl
                djnz apr_s
                ld a,c
                ld (aq_ptr),a
                ret
apr_n:          inc c
                ld a,c
                cp 16
                jr c,apr_l
                xor a
                ld (aq_ptr),a
                ret
                ENDIF
; el siguiente sprite de la pasada (normal: POKEs 2100-2104; extra: su entrada en la sombra, {hoja 0, j, campo} = $0000 + 32 * j, que lee la FPGA con POKE 2129 = 0 y 2131 = numero de extras):
; escribe su posicion (aq_cx, aq_cy) y deja en aq_sp, aq_sm y aq_sc donde van la forma, la mascara y los colores. Carry si no hay hueco
aq_slot:        ld a,(aq_xm)
                or a
                jr nz,sl_x
                ld a,(aq_n)
                cp AC_MAXSPR
                jr c,sl_ok
                scf
                ret
sl_ok:          ld (2100),a
                inc a
                ld (aq_n),a
                ld hl,(aq_cx)
                ld (2102),hl
                ld a,(aq_cy)
                ld (2104),a
                ld a,1
                ld (2101),a
                ld a,(aq_sp+1)          ; 10d: los punteros de los normales ya estan (los de los extra estan por debajo de $0400)
                cp 2113/256
                jr z,slo_r
                ld hl,2113
                ld (aq_sp),hl
                ld hl,2121
                ld (aq_sm),hl
                ld hl,2105
                ld (aq_sc),hl
slo_r:          or a
                ret
sl_x:           ld a,(aq_xn)
                cp AC_XMAX
                jr c,sl_xok
                scf
                ret
sl_xok:         ld c,a                  ; j. 10d: la entrada es $0000 + 32 * j y sus campos (+1..+29) no cruzan un limite de 256 B
                inc a
                ld (aq_xn),a
                ld a,c
                rrca
                rrca
                rrca
                ld h,a
                and $E0
                ld l,a
                xor h
                ld h,a                  ; HL = 32 * j
                inc l
                ld de,(aq_cx)
                ld (hl),e               ; x (+1, +2: el bit 8) e y (+3)
                inc l
                ld (hl),d
                inc l
                ld a,(aq_cy)
                ld (hl),a
                ld a,l
                add a,29-3
                ld l,a
                ld (hl),0               ; formato A
                sub 29-4
                ld l,a
                ld (aq_sc),hl           ; +4
                add a,8
                ld l,a
                ld (aq_sp),hl           ; +12
                add a,8
                ld l,a
                ld (aq_sm),hl           ; +20
                or a
                ret
                IF DEFINED V4
; A = mascara de la caja: el plano 2 (ROOMDIR +22: pagina y direccion) o el 3 (+25: direccion, en la misma pagina) si la sala los tiene; si no, el 1 (CURRD+15), que ya esta puesto
mk_plane:       cp 2
                ret c
                ld c,a
                ld a,(CURRD+22)
                or a
                ret z                   ; la sala no tiene mas planos
                ld (aq_mpg),a
                ld hl,(CURRD+23)
                ld a,c
                cp 3
                jr c,mp_s
                ld de,(CURRD+25)
                ld a,d
                or e
                jr z,mp_s               ; no hay plano 3: el 2
                ex de,hl
mp_s:           ld (aq_mbl),hl
                ret
                ENDIF
