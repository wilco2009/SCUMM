; =====================================================================
;  ovd_verbs.asm - V4: el almacen de verbos guardados (overlay D). saveRestoreVerbs guarda copias de los verbos (saveid <> 0); con NVERB = 52 ranuras no
;  cabian las de la sala 77 de Monkey (los 51 verbos de la interfaz guardados + los 9 del dialogo nuevo: verbOps "new" sin ranura libre -> E_RANGE -> el juego
;  caia a la ROM). ScummVM tiene 100 ranuras. Aqui los verbos con saveid <> 0 viven aparte, en la pagina OVV_PAGE (NVS registros de VSZ bytes desde WINDOW):
;  un registro libre tiene V_ID = 0. VERBS (la tabla activa) solo lleva verbos con saveid = 0.
;  Cada entrada pone la pagina del almacen en la ventana (bloque 1) y deja la que habia. Entradas por B, C e IX; resultado en HL. Destruyen BC, DE, IX.
; =====================================================================
T_NMV           equ $3000               ; (ovc9.asm) el tipo de campo "nombres cada VSZ bytes"
sl_sz           equ $979F               ; (ovc9.asm) el tamano del campo que se esta cargando: en T_VST, cuantos registros lleva el fichero

                jp ve_find              ; OVD_VSFIND (+30)
                jp ve_save              ; OVD_VSSAVE (+33)
                jp ve_take              ; OVD_VSTAKE (+36)
                jp ve_del               ; OVD_VSDEL (+39)
                jp ve_count             ; OVD_VSCOUNT (+42)
                jp ve_get               ; OVD_VSGET (+45)
                jp ve_put               ; OVD_VSPUT (+48)
                jp ve_clr               ; OVD_VSCLR (+51)
                jp ve_mig               ; OVD_VSMIG (+54)
                jp vs_fsave             ; OVD_VSFSAVE (+57)
                jp vs_fload             ; OVD_VSFLOAD (+60)

; HL = el cuerpo: la ventana a OVV_PAGE mientras corre y vuelve a la pagina de antes (conserva HL)
vs_wrap:        ld a,(WINPG)
                push af
                ld a,OVV_PAGE
                call map_phys
                ld a,(VSOK)
                or a
                call z,vs_first
                call vs_jp
                pop af
                jp map_phys
vs_jp:          jp (hl)
vs_first:       push hl                 ; la primera vez tras el arranque o el restart (vm_init pone VSOK a 0): el almacen vacio (la RAM no llega a cero)
                call vs_clr
                pop hl
                ld a,1
                ld (VSOK),a
                ret

ve_find:        ld hl,vs_find
                jr vs_wrap
ve_save:        ld hl,vs_save
                jr vs_wrap
ve_take:        ld hl,vs_take
                jr vs_wrap
ve_del:         ld hl,vs_del
                jr vs_wrap
ve_count:       ld hl,vs_count
                jr vs_wrap
ve_get:         ld hl,vs_get
                jr vs_wrap
ve_put:         ld hl,vs_put
                jr vs_wrap
ve_clr:         ld hl,vs_clr
                jr vs_wrap
ve_mig:         ld hl,vs_mig
                jr vs_wrap

; A = n -> HL = 19 * n
vs_m19:         ld l,a
                ld h,0
                ld b,h
                ld c,l
                add hl,hl
                add hl,bc               ; 3 * n
                ld b,h
                ld c,l
                ld l,a
                ld h,0
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,hl
                add hl,bc
                ret

; A = indice (desde 0) -> IX = su registro del almacen
vs_ix:          call vs_m19
                ld bc,WINDOW
                add hl,bc
                push hl
                pop ix
                ret

; B = id, C = saveid -> HL = indice + 1 del registro (0: no esta; el id 0 tampoco)
vs_find:        ld a,b
                or a
                jr z,vf_no
                ld ix,WINDOW
                ld de,VSZ
                ld hl,1
vf_l:           ld a,(ix+V_ID)
                cp b
                jr nz,vf_n
                ld a,(ix+V_SAVE)
                cp c
                ret z
vf_n:           add ix,de
                inc l
                ld a,l
                cp NVS+1
                jr c,vf_l
vf_no:          ld hl,0
                ret

; IX = verbo activo, C = saveid: la copia pasa al primer registro libre (V_SAVE = C) y la ranura activa se libera (como kill_verb, sin suceso). HL = 0 bien, 1 lleno
vs_save:        push ix
                ld ix,WINDOW
                ld de,VSZ
                ld b,NVS
vsv_l:          ld a,(ix+V_ID)
                or a
                jr z,vsv_f
                add ix,de
                djnz vsv_l
                pop ix
                ld hl,1
                ret
vsv_f:          push ix
                pop de                  ; DE = el registro del almacen
                pop hl                  ; HL = el verbo activo
                push hl
                push bc
                ld bc,VSZ
                ldir
                pop bc
                ld (ix+V_SAVE),c
                pop ix
                xor a
                ld (ix+V_ID),a
                ld (ix+V_MODE),a
                ld (ix+V_SAVE),a
                ld (ix+V_NPG),a
                ld h,a
                ld l,a
                ret

; B = ranura activa destino, C = indice + 1: el registro guardado pasa a la ranura con V_SAVE = 0 y su sitio en el almacen se libera
vs_take:        push bc
                ld a,c
                dec a
                call vs_ix              ; IX = el registro guardado
                pop bc
                ld a,b
                call vs_m19
                ld bc,VERBS
                add hl,bc
                ex de,hl                ; DE = la ranura activa
                push ix
                pop hl
                ld bc,VSZ
                ldir
                ld hl,V_SAVE-VSZ        ; (DE = el final del registro copiado)
                add hl,de
                ld (hl),0
                ld (ix+V_ID),0
                ret

; B = indice + 1: lo libera
vs_del:         ld a,b
                dec a
                call vs_ix
                ld (ix+V_ID),0
                ret

; -> HL = registros usados
vs_count:       ld ix,WINDOW
                ld de,VSZ
                ld b,NVS
                ld c,0
vc_l:           ld a,(ix+V_ID)
                or a
                jr z,vc_n
                inc c
vc_n:           add ix,de
                djnz vc_l
                ld l,c
                ld h,0
                ret

; B = n: el n-esimo registro usado (desde 0) a VREC (si no hay tantos, VREC no cambia)
vs_get:         ld ix,WINDOW
                ld de,VSZ
                ld c,NVS
vg_l:           ld a,(ix+V_ID)
                or a
                jr z,vg_n
                ld a,b
                or a
                jr z,vg_f
                dec b
vg_n:           add ix,de
                dec c
                jr nz,vg_l
                ret
vg_f:           push ix
                pop hl
                ld de,VREC
                ld bc,VSZ
                ldir
                ret

; VREC al primer registro libre (si VREC no tiene verbo, o no hay hueco, no hace nada)
vs_put:         ld a,(VREC+V_ID)
                or a
                ret z
                ld ix,WINDOW
                ld de,VSZ
                ld b,NVS
vp_l:           ld a,(ix+V_ID)
                or a
                jr z,vp_f
                add ix,de
                djnz vp_l
                ret
vp_f:           push ix
                pop de
                ld hl,VREC
                ld bc,VSZ
                ldir
                ret

vs_clr:         ld hl,WINDOW
                ld de,WINDOW+1
                ld bc,NVS*VSZ-1
                ld (hl),0
                ldir
                ret

; partidas anteriores al almacen: sus verbos con saveid <> 0 estan en VERBS; pasan al almacen (los que no quepan se quedan, y la interfaz los ignora)
vs_mig:         ld a,1
vm_l:           push af
                call vs_m19
                ld bc,VERBS
                add hl,bc
                push hl
                pop ix
                ld a,(ix+V_ID)
                or a
                jr z,vm_n
                ld c,(ix+V_SAVE)
                inc c
                dec c
                jr z,vm_n
                call vs_save
vm_n:           pop af
                inc a
                cp NVERB
                jr c,vm_l
                ret

; guardar el campo (desde el overlay C: ya escribio el numero de registros): cada uno por sf_save, el registro y luego su nombre
vs_fsave:       call ve_count
                ld a,l
                or a
                ret z
                ld b,a                  ; B = cuantos, C = el que toca
                ld c,0
vfs_l:          push bc
                ld b,c
                call ve_get             ; VREC = el registro C
                ld de,VREC
                ld bc,VSZ
                ld hl,OVC_SFSAVE
                call call_ovc
                ld de,VREC+V_NPG
                ld bc,T_NMV+1
                ld hl,OVC_SFSAVE
                call call_ovc
                pop bc
                inc c
                ld a,c
                cp b
                jr c,vfs_l
                ret

; cargar el campo (sl_sz = cuantos registros lleva el fichero, 0 si es de antes del almacen); al final, las partidas antiguas: sus verbos guardados de VERBS pasan al almacen
vs_fload:       call ve_clr
                ld a,(sl_sz)
                or a
                jp z,ve_mig
                ld b,a
                ld c,0
vfl_l:          push bc
                ld de,VREC
                ld bc,VSZ
                ld hl,OVC_SFLOAD
                call call_ovc
                ld de,VREC+V_NPG
                ld bc,T_NMV+1
                ld hl,OVC_SFLOAD
                call call_ovc
                call ve_put
                pop bc
                inc c
                ld a,c
                cp b
                jr c,vfl_l
                jp ve_mig
