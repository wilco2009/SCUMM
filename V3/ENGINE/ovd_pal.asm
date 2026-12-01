; =====================================================================
;  ovd_pal.asm - 10n (overlay D): la paleta de cada actor (Actor::_palette de ScummVM; Indy3 EGA es GF_OLD_BUNDLE: 16 entradas).
;  Actor::setActorCostume la deja en la identidad (_palette[i] = i) y actorOps 11 (o5_actorOps SO_PALETTE -> Actor::setPalette) cambia una
;  entrada y pide redibujar. Al dibujar, ClassicCostumeRenderer::setPalette usa _palette[color del traje] y _palette[byte de color del traje]
;  = _palette[0]. Antes de la 10n costume3.py metia en el blob los actorOps 11 de TODOS los actores que llevan el traje: el sirviente
;  (traje 36) llevaba los de Indy (6 -> 0) y los del actor 10 (15 -> 14...) y su chaqueta blanca salia amarilla. Ahora el blob va con la
;  identidad (y el byte de color del traje ya convertido en el 0) y el color pasa por la paleta del actor al escribir el sprite.
;  Escriben la paleta actorOps 1 y 11 (ovcpal.asm, overlay C). ACTPAL (vm_core.asm): 8 bytes por actor; el byte j lleva la entrada 2j en el nibble bajo y la 2j+1 en el alto, como P[i] xor i.
; =====================================================================

; HL = ACTPAL + 8 * actor (el de IX). Destruye DE, B (copia de cpal_ad, ovcpal.asm)
pal_ad:         push ix
                pop hl
                ld de,-ACTORS
                add hl,de
                ld b,3
pa_sh:          srl h
                rr l
                djnz pa_sh
                ld de,ACTPAL
                add hl,de
                ret

; aq_ptab (al empezar aq_draw; IX = el actor): aq_pal = 0 si su paleta es la identidad; si no, AQ_PT[k] = el codigo de Chroma con el que sale
; el codigo k del blob: ega2chroma[P[ega2chroma[k]]] (el blob esta en codigos de Chroma, costume3.costume_emap; la permutacion es su propia inversa)
aq_ptab:        call pal_ad
                push hl
                ld b,8
                xor a
apt_or:         or (hl)
                inc hl
                djnz apt_or
                pop hl
                ld (aq_pal),a
                or a
                ret z
                ld c,0                  ; C = i (indice del EGA)
apt_l:          ld a,(hl)
                bit 0,c
                jr z,apt_lo
                rrca
                rrca
                rrca
                rrca
                inc hl
apt_lo:         xor c
                and 15                  ; A = P[i]
                push hl
                ld hl,ega2chroma
                ld e,a
                ld d,0
                add hl,de
                ld a,(hl)               ; P[i] en Chroma
                ld hl,ega2chroma
                ld e,c
                add hl,de
                ld l,(hl)
                ld h,AQ_PT/256          ; AQ_PT[ega2chroma[i]] (AQ_PT alineada a 256)
                ld (hl),a
                pop hl
                inc c
                bit 4,c
                jr z,apt_l
                ret

; A = un byte de color de una celda (tinta << 4 | papel) -> el mismo pasado por AQ_PT. Conserva BC, DE, HL
acd_rm:         push hl
                push bc
                ld c,a
                and 15
                ld l,a
                ld h,AQ_PT/256
                ld b,(hl)               ; papel
                ld a,c
                rrca
                rrca
                rrca
                rrca
                and 15
                ld l,a
                ld a,(hl)               ; tinta
                rlca
                rlca
                rlca
                rlca
                or b
                pop bc
                pop hl
                ret
