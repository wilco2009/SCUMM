; =====================================================================
;  ovld.asm - overlay D del interprete v3 (fase 6): pagina fisica 46, mapeada en el bloque 0 (solo lectura) mientras corre una de sus
;  entradas (call_ovd, vm_core.asm). Lleva la geometria de las cajas (geom.asm) y la caminata (walk.asm). Como el B y el C: se ensambla aparte
;  (org $0000) con los simbolos del residente (vm.sym); sus variables estan en el bloque 7 (GW). No tiene despacho por opcode: los cuatro
;  opcodes de caminata (walkActorTo, walkActorToActor, walkActorToObject, waitForActor) leen sus operandos en el overlay C (ovc6.asm) y
;  entran aqui por OVD_STARTWALK / OVD_ADJUST. IX = actor en todas las entradas (se conserva).
; =====================================================================
                include "vm.sym"
                org $0000
                jp ovd_walk             ; OVD_WALK (+0): walkActors (cada fotograma con algun actor de la sala en movimiento)
                jp adjust_xy            ; OVD_ADJUST (+3): adjustXYToBeInBox(IX; WKX, WKY) -> WKX, WKY, WKBOX
                jp start_walk           ; OVD_STARTWALK (+6): startWalkActor(IX; WKX, WKY, WKDIR)
                jp ovd_calcmf           ; OVD_CALCMF (+9): calcMovementFactor(_walkdata.next) (actorOps 2 con el actor en movimiento)
                jp actors_run           ; OVD_ACTORS (+12): los sprites de los actores (fase 8; solo en el programa)
                jp ovd_uitext           ; OVD_UITEXT (+15): 10g-3: print en la zona de los verbos (ovd_ui.asm; solo en el programa)
                jp ovd_uibox            ; OVD_UIBOX (+18): 10g-3: drawBox en la zona de los verbos
                IF DEFINED V4
                jp ovd_setbox           ; OVD_SETBOX (+21): V4: setBox con setupActorScale (C = caja)
                jp ovd_patch            ; OVD_PATCH (+24): V4: el parche de fondo del .GFX de la sala (ovd_patch.asm)
                jp ovd_tmake            ; OVD_TMAKE (+27): V4: A ranuras de texto libres (las lineas mas antiguas se pintan en la sala)
                include "ovd_verbs.asm"     ; OVD_VSFIND (+30) ... OVD_VSFLOAD (+60): el almacen de verbos guardados (V4; el codigo va aqui mismo, tras las entradas)
                ENDIF

                include "geom.asm"
                include "walk.asm"
                IF DEFINED V4
ovd_setbox:     ld a,c
                jp set_box4
                IF PROGRAM
                include "ovd_patch.asm"
                ELSE
ovd_patch:     ret                     ; (arnes de logica: no hay pantalla)
ovd_tmake:     ret
                ENDIF
                ENDIF
                IF PROGRAM
                IF DEFINED V4
actors_run:     ret                     ; V4: los actores (formato B) van en el overlay F (ovlf.asm); OVD_ACTORS ya no se usa
                ELSE
                include "ovd_pal.asm"   ; 10n: la paleta de los actores al dibujar
                include "ovd_act.asm"
                ENDIF
                IF DEFINED V4
ovd_uitext:     ld hl,OVE_UITEXT        ; V4: drawBox y print de la zona de los verbos van en el overlay E (D no cabe)
                jp call_ove
ovd_uibox:      ld hl,OVE_UIBOX
                jp call_ove
                ELSE
                include "ovd_ui.asm"
                ENDIF
                ELSE
actors_run:
ovd_uitext:
ovd_uibox:      ret
                ENDIF
                IF PROGRAM
                IF DEFINED V4
; 2026-12-10: ranuras libres que hacen falta (por ov_rem) en la capa de texto (un print largo son varios trozos de 16 caracteres). Si no hay, la linea del texto mas antiguo
; (todos los trozos con su y) se pinta en el .GFX de la sala como ov_bake (ScummVM lo deja en el bufer de la pantalla) y se libera. Una linea entera a la vez: sus trozos
; comparten celdas de 8 pixeles y componerlos juntos los suma (OV_FLG)
ovd_tmake:      ld a,(ov_rem)           ; trozos de 16 caracteres que hacen falta
                add a,OVT_CHK-1
                rrca
                rrca
                rrca
                rrca
                and 15
                ld (ov_lo),a
                ld a,(ov_ink)
                push af
otm_top:        ld ix,OV_TXT
                ld b,OV_NT
                ld c,0
otm_c:          ld a,(ix+OVT_LEN)
                or a
                jr nz,otm_u
                inc c
otm_u:          ld de,OVT_SZ
                add ix,de
                djnz otm_c
                ld a,(ov_lo)
                cp c
                jp c,otm_ok
                jp z,otm_ok
                ld ix,OV_TXT            ; la linea de arriba (los textos se imprimen de arriba abajo: es la mas antigua)
                ld b,OV_NT
                ld c,255
otm_v:          ld a,(ix+OVT_LEN)
                or a
                jr z,otm_vn
                ld a,(ix+OVT_Y)
                cp c
                jr nc,otm_vn
                ld c,a
otm_vn:         ld de,OVT_SZ
                add ix,de
                djnz otm_v
                ld a,c
                inc a
                jp z,otm_ok
                ld a,c
                ld (ov_hi),a
                ld a,(gf_have)
                or a
                jp z,otm_fr
                ld a,255
                ld (ov_msk),a           ; primera columna de la linea
                xor a
                ld (ov_cnt),a           ; ultima
                ld iy,OV_TXT
                ld b,OV_NT
otm_r:          ld a,(iy+OVT_LEN)
                or a
                jr z,otm_rn
                ld a,(iy+OVT_Y)
                ld hl,ov_hi
                cp (hl)
                jr nz,otm_rn
                push bc
                ld l,(iy+OVT_X)
                ld h,(iy+OVT_X+1)
                call ov_col
                ld hl,ov_msk
                cp (hl)
                jr nc,otm_r1
                ld (hl),a
otm_r1:         ld l,(iy+OVT_X)
                ld h,(iy+OVT_X+1)
                ld a,(iy+OVT_LEN)
                call ov_lastc
                ld hl,ov_cnt
                cp (hl)
                jr c,otm_r2
                ld (hl),a
otm_r2:         pop bc
otm_rn:         ld de,OVT_SZ
                add iy,de
                djnz otm_r
                ld a,(ov_msk)
                ld (ov_xx),a
otm_l:          ld a,(ov_cnt)
                ld hl,ov_xx
                cp (hl)
                jp c,otm_fr             ; pasada la ultima columna
                ld a,(hl)
                ld l,a
                ld h,0
                ld de,(gf_cols)
                or a
                sbc hl,de
                jp nc,otm_fr            ; fuera de la sala
                ld a,(ov_xx)
                ld l,a
                ld h,0
                ld (hv_w),hl
                add hl,hl
                add hl,hl
                add hl,hl
                ld (ov_cx),hl
                ld hl,OV_FLG            ; ningun texto ha puesto bits aun en esta columna
                ld de,OV_FLG+1
                ld bc,HR_WMAX-1
                ld (hl),0
                ldir
                call hr_coloff
                ld a,h
                rlca
                rlca
                rlca
                and 7
                call hr_map
                ld a,h
                and $1F
                or $20
                ld h,a
                ld a,(hv_hh)
                ld c,a
                ld b,0
                push hl
                push bc
                ld de,HR_COLBUF
                ldir
                pop bc
                pop hl
                push hl
                push bc
                call obk_at
                ld de,HR_CATT
                ldir
                ld ix,OV_TXT
                ld b,OV_NT
otm_t:          ld a,(ix+OVT_LEN)
                or a
                jr z,otm_tn
                ld a,(ix+OVT_Y)
                ld hl,ov_hi
                cp (hl)
                jr nz,otm_tn
                push bc
                call ov_text_col
                pop bc
otm_tn:         ld de,OVT_SZ
                add ix,de
                djnz otm_t
                pop bc
                pop hl
                push hl
                push bc
                ex de,hl
                ld hl,HR_COLBUF
                ldir
                pop bc
                pop hl
                call obk_at
                ex de,hl
                ld hl,HR_CATT
                ldir
                ld hl,ov_xx
                inc (hl)
                jp otm_l
otm_fr:         call hr_unmap
                xor a
                ld (ov_fok),a           ; OV_FLG puede quedar sucio: ov_apply lo borra
                ld iy,OV_TXT
                ld b,OV_NT
otm_x:          ld a,(iy+OVT_LEN)
                or a
                jr z,otm_xn
                ld a,(iy+OVT_Y)
                ld hl,ov_hi
                cp (hl)
                jr nz,otm_xn
                push bc                 ; sus columnas se recomponen desde la sala
                ld l,(iy+OVT_X)
                ld h,(iy+OVT_X+1)
                call ov_col
                ld c,a
                ld l,(iy+OVT_X)
                ld h,(iy+OVT_X+1)
                ld a,(iy+OVT_LEN)
                call ov_lastc
                ld b,a
                ld a,(iy+OVT_Y)
                call ov_markt
                pop bc
                ld (iy+OVT_LEN),0
                ld (iy+OVT_GH),0
otm_xn:         ld de,OVT_SZ
                add iy,de
                djnz otm_x
                jp otm_top
otm_ok:         pop af
                ld (ov_ink),a
                ret
                ENDIF
                ENDIF
ovd_end:
                IF $ > $2000
                defb EL_OVERLAY_D_NO_CABE_EN_8_KB
                ENDIF
