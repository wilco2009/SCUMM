; =====================================================================
;  ui4v.asm - verbOps 20 de v4 (SO_VERB_NAME_STR), overlay E: copia la cadena en el pozo VNPOOL (vm_core.asm). IX = verbo, DE = el script; SC+1 = la ranura.
; =====================================================================
; verbOps 20 (SO_VERB_NAME_STR, script_v5.cpp:3237; loadPtrToResource): el nombre del verbo es una COPIA de la cadena (luego la cadena cambia y el verbo no).
; Va a una entrada del pozo VNPOOL (V_NPG = NMPOOL); sin cadena, o en la ranura 0, el verbo se queda sin nombre. Mas de VNSZ - 1 caracteres se recortan.
ove_vnstr:      call rd_vw1             ; BC = id de cadena (palabra); DE = el script tras el operando
                push de
                ld a,(SC+1)
                or a
                jr z,vns_0
                ld a,b
                or a
                jr nz,vns_0
                ld a,c
                cp NSTR
                jr nc,vns_0
                ld e,a
                ld d,0
                ld hl,STRLEN
                add hl,de
                ld a,(hl)
                or a
                jr z,vns_0              ; la cadena no existe
                push af                 ; A = su longitud con el 0 final
                ld l,e                  ; HL = el origen: STRHEAP + STRPOS[id] (str_ptr esta en B)
                ld h,0
                add hl,hl
                ld bc,STRPOS
                add hl,bc
                ld c,(hl)
                inc hl
                ld b,(hl)
                ld hl,STRHEAP
                add hl,bc
                push hl
                call vns_entry          ; DE = destino
                pop hl
                pop bc                  ; B = longitud
                dec b                   ; los caracteres, sin el 0
                ld a,b
                cp VNSZ-1
                jr c,vns_k
                ld b,VNSZ-1
vns_k:          ld c,b
                ld b,0
                push de
                ld a,c
                or a
                jr z,vns_z
                ldir
vns_z:          xor a
                ld (de),a
                pop de
                ld (ix+V_NPG),NMPOOL
                ld (ix+V_NAD),e
                ld (ix+V_NAD+1),d
                jr vns_t
vns_0:          ld (ix+V_NPG),0
vns_t:          res 1,(ix+V_FLG)        ; type = texto
                xor a
                ld (ix+V_IMG),a
                ld (ix+V_IMG+1),a
                pop de
                ret

; vns_entry: IX = verbo -> DE = su entrada del pozo: la que ya tiene, o la primera que ningun verbo usa (E_RANGE si estan todas en uso)
vns_entry:      ld a,(ix+V_NPG)
                cp NMPOOL
                jr nz,vse_n
                ld e,(ix+V_NAD)
                ld d,(ix+V_NAD+1)
                ret
vse_n:          ld de,VNPOOL
                ld c,VNN
vse_l:          ld hl,VERBS+V_NPG
                ld b,NVERB
vse_s:          ld a,(hl)
                cp NMPOOL
                jr nz,vse_x
                inc hl
                ld a,(hl)
                inc hl
                cp e
                jr nz,vse_y
                ld a,(hl)
                cp d
                jr z,vse_u              ; esta usada
vse_y:          dec hl
                dec hl
vse_x:          push de
                ld de,VSZ
                add hl,de
                pop de
                djnz vse_s
                ret
vse_u:          ld hl,VNSZ
                add hl,de
                ex de,hl
                dec c
                jr nz,vse_l
                jp err_range
