; =====================================================================
;  ovcpal.asm - 10n (overlay C, en el programa y en el nucleo): actorOps 1 y 11 escriben la paleta del actor (ACTPAL, vm_core.asm). El dibujo
;  la aplica en el overlay D (ovd_pal.asm, donde esta la explicacion). Aqui y no en D porque D no tiene sitio.
; =====================================================================

; HL = ACTPAL + 8 * actor (el de IX: su registro esta en ACTORS + 64 * actor). Destruye DE, B
cpal_ad:         push ix
                pop hl
                ld de,-ACTORS
                add hl,de
                ld b,3
cpa_sh:          srl h
                rr l
                djnz cpa_sh
                ld de,ACTPAL
                add hl,de
                ret

; OVC_PALRST (actorOps 1): la paleta del actor IX vuelve a la identidad. Conserva BC
ovc_palrst:     push bc
                call cpal_ad
                ld b,8
cpr_l:           ld (hl),0
                inc hl
                djnz cpr_l
                pop bc
                jr cpal_inv

; OVC_SETPAL (actorOps 11): i y j del script (DE, que vuelve adelantado); i en 0..31 (assertRange) y _needRedraw. Los trajes de 16 colores
; solo usan las entradas 0..15 (las 16..31 no se guardan) y el color se queda con sus 4 bits bajos (el EGA tiene 16)
ovc_setpal:
                IF DEFINED V4
                ld hl,OVE_SETPAL        ; v4: la paleta del traje decide la entrada (overlay E, ove_setpal)
                jp call_ove
                ELSE
                call rd_vb1
                push bc
                call rd_vb2
                pop hl                  ; HL = i, C = j
                ld a,h
                or a
                jp nz,err_range
                ld a,l
                cp 32
                jp nc,err_range
                set 0,(ix+A_FLAGS)      ; _needRedraw
                cp 16
                ret nc
                push de                 ; el script
                xor c
                and 15
                ld c,a                  ; C = (j xor i) & 15
                push hl
                call cpal_ad             ; HL = la paleta del actor
                pop de                  ; E = i
                ld a,$F0                ; i par: el nibble bajo (se conserva el alto)
                bit 0,e
                jr z,csp_ev
                ld a,c                  ; i impar: el nibble alto
                rlca
                rlca
                rlca
                rlca
                ld c,a
                ld a,$0F
csp_ev:          srl e
                ld d,0
                add hl,de
                and (hl)
                or c
                ld (hl),a
                pop de
                ENDIF
cpal_inv:
                IF PROGRAM
                ld hl,(aq_stamp)        ; la cache de firmas no mira la paleta: el fotograma siguiente se vuelven a escribir todos los actores
                inc hl
                ld (aq_stamp),hl
                ENDIF
                ret

