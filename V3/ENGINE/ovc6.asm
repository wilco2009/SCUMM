; =====================================================================
;  ovc6.asm - fase 6, overlay C (se incluye desde ovlc.asm): los cuatro opcodes de caminata. Leen sus operandos aqui y entran en el overlay D
;  (ovld.asm: geom.asm + walk.asm) por call_ovd, con el actor en IX y los argumentos en WKX, WKY y WKDIR.
;  Semantica: ScummVM (script_v5.cpp, script_v3.cpp) como la transcribe V3/TOOLS/vmmodel3.py.
; =====================================================================

; walkActorTo: B1 W2 W3
b_walkActorTo:  call rd_vb1
                call chk_actor          ; IX (derefActor antes de leer lo demas, como el modelo)
                call rd_vw2
                ld (WKX),bc
                call rd_vw3
                ld (WKY),bc
                ld (SPTR),de
wk_go:          ld hl,$FFFF             ; sin direccion final
                ld (WKDIR),hl
wk_start:       ld hl,OVD_STARTWALK
                jp call_ovd

; walkActorToObject: B1 W2. Si el objeto esta (en la sala o en el inventario), camina a su punto de acercamiento y acaba mirando en su
; direccion (getObjectXYPos: un objeto del inventario sin registro en la sala es E_BADOBJ)
b_walkActorToObject:
                call rd_vb1
                call chk_actor
                call rd_vw2
                ld (SPTR),de
                call wio
                inc a
                ret z                   ; WIO_NOT_FOUND
                call obj_index
                jp nz,err_badobj
                ld de,OB_WX
                add hl,de
                ld e,(hl)
                inc hl
                ld d,(hl)
                inc hl
                ld (WKX),de
                ld e,(hl)
                inc hl
                ld d,(hl)
                inc hl
                ld (WKY),de
                ld a,(hl)               ; direccion del actor (0-7)
                and 3
                add a,a
                ld e,a
                ld d,0
                ld hl,wk_dirs
                add hl,de
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld (WKDIR),de
                jr wk_start
wk_dirs:        defw 270,90,180,0       ; oldDirToNewDir

; walkActorToActor: B1 B2 b. Los dos tienen que ser actores validos y estar en la sala. Camina hasta `dist` del otro por el lado en que
; esta (dist $FF: la anchura del que anda mas la mitad de la del otro), con el punto ajustado a las cajas (v3)
b_walkActorToActor:
                call rd_vb1
                push bc
                call rd_vb2
                ld a,(de)
                inc de
                ld (SPTR),de
                ld (SC+0),a             ; dist
                pop hl                  ; HL = el que anda, BC = el otro
                push bc
                ld b,h
                ld c,l
                call is_act13
                or a
                jr z,wta_x
                ld a,c
                call actor_ix
                call in_room
                jr nz,wta_x
                push ix
                pop iy                  ; IY = el que anda
                pop bc
                call is_act13
                or a
                ret z
                ld a,c
                call actor_ix           ; IX = el otro
                call in_room
                ret nz
                ld a,(SC+0)
                ld l,a
                ld h,0
                cp $FF
                jr nz,wta_d
                IF DEFINED V4
                ld hl,OVE_WTADIST       ; v4: con la escala de cada actor (overlay E)
                call call_ove
                ELSE
                ld l,(ix+A_WIDTH)
                srl l
                ld a,(iy+A_WIDTH)
                add a,l
                ld l,a
                ld a,0
                adc a,0
                ld h,a
                ENDIF
wta_d:          ex de,hl                ; DE = dist
                ld l,(ix+A_Y)
                ld h,(ix+A_Y+1)
                ld (WKY),hl
                ld l,(ix+A_X)
                ld h,(ix+A_X+1)
                push hl
                push de
                ld e,(iy+A_X)
                ld d,(iy+A_X+1)
                call sless              ; el otro esta a la izquierda?
                pop de
                pop hl
                jr c,wta_add
                or a
                sbc hl,de
                jr wta_s
wta_add:        add hl,de
wta_s:          ld (WKX),hl
                push iy
                pop ix
                IF DEFINED V4
                ELSE
                ld hl,OVD_ADJUST
                call call_ovd           ; adjustXYToBeInBox(a, x, y)
                ENDIF
                jp wk_go
wta_x:          pop bc
                ret

; waitForActor (o3_waitForActor, Indy3): B1. Si el actor se esta moviendo, la instruccion se repite en el fotograma siguiente
                IF DEFINED V4
; wait (o5_wait, v4: con subopcode): 1 actor (B1; si no existe o no se mueve, sigue), 2 mensaje (VAR_HAVE_MSG), 3 camara (cur / 8 == dest / 8), 4 frase (como
; waitForSentence). Si no se cumple, la instruccion entera se repite en el fotograma siguiente (break_here). waitForActor y waitForSentence no existen en v4
b_matrixOps:    ld hl,OVE_MATRIX        ; v4: matrixOps en el overlay E
                jp call_ove
b_wait:         dec de
                ld (SC+0),de            ; el opcode (donde se repite)
                inc de
                ld a,(de)
                inc de
                ld (OPC),a
                ld (SPTR),de            ; (tras el subopcode; el 1 lo cambia tras su operando)
                and $1F
                cp 2
                jr z,wt_2
                jr c,wt_1
                cp 5
                jp nc,err_badsub
                cp 4
                jr z,wt_4
                ld hl,(CAMCUR)          ; 3: cur / 8 == dest / 8 (con signo) <=> cur xor dest no tiene bits por encima del 2
                ld de,(CAMDEST)
                ld a,h
                xor d
                jr nz,wt_rep
                ld a,l
                xor e
                and $F8
                ret z
wt_rep:         ld hl,(SC+0)
                ld (SPTR),hl
                jp break_here
wt_1:           call rd_vb1
                ld (SPTR),de
                ld a,b
                or a
                ret nz                  ; no es un actor valido: sigue
                ld a,c
                cp NACT
                ret nc
                call actor_ix
                ld a,(ix+A_MOVING)
                or a
                ret z
                jr wt_rep
wt_2:
                ld hl,(VAR_HAVE_MSG)
                ld a,h
                or l
                ret z
                jr wt_rep
wt_4:           ld a,(SENTN)
                or a
                jr z,wt_4e
                dec a
                ld l,a
                ld h,0
                ld b,h
                ld c,l
                add hl,hl
                add hl,hl
                add hl,hl
                or a
                sbc hl,bc               ; 7 * (n - 1)
                ld bc,SENTQ+SQ_FRZ
                add hl,bc
                ld a,(hl)
                or a
                jr z,wt_rep             ; la ultima no esta congelada: esperar
wt_4e:          ld hl,(VAR_SENTENCE_SCRIPT)
                call script_in_use
                or a
                jr nz,wt_rep
                ret
                ELSE
b_waitForActor: ld h,d
                ld l,e
                dec hl
                push hl                 ; el opcode
                call rd_vb1
                ld (SPTR),de
                call chk_actor
                pop hl
                ld a,(ix+A_MOVING)
                or a
                ret z
                ld (SPTR),hl
                jp break_here
                ENDIF
