; =====================================================================
;  ovlc.asm - overlay C del interprete v3: pagina fisica 48, mapeada en el bloque 0 (solo lectura) mientras corre uno de sus manejadores
;  (call_ovc, vm_core.asm). Como el B (ovlb.asm): se ensambla aparte (org $0000) con los simbolos del residente (vm.sym) y las variables van en
;  la RAM del nucleo. Su despacho por opcode es ovc_lo/ovc_hi (ovctab.inc, generada por gen_vmtables3.py desde OVC_HANDLERS).
; =====================================================================
                include "vm.sym"
                org $0000
                jp ovc_op               ; OVC_OP (+0): el manejador de OPC en la tabla ovc_lo/ovc_hi
                jp ovc_sent             ; OVC_SENT (+3): checkAndRunSentenceScript (cada fotograma con frases en cola)
                jp ovc_start            ; OVC_START (+6): startScene (C = sala)
                jp ovc_room             ; OVC_ROOM (+9): load_room_state (C = sala, B = 1: con cajas)
                jp ovc_sentadd          ; OVC_SENTADD (+12): doSentence desde fuera (APIVERB, APIN = a, APIA = b)
                jp ovc_movecam          ; OVC_MOVECAM (+15): moveCamera (fase 5b; cada fotograma con la sala en uso)
                IF PROGRAM
                jp sl_entry             ; OVC_SLOAD (+18): guardar / cargar desde fuera de un script (C = el byte a del opcode; el bucle principal con DBG_SAVE; fase 9)
                jp sl_name1             ; OVC_NAME1 (+21): saveLoadVars 2: el nombre de una partida en una cadena (SC+9 = id; SC+4 = el primero del rango; fase 9)
                jp dbg_room             ; OVC_DBGROOM (+24): ir a la sala APIN (DBG_ROOM del bucle principal; 10g)
                jp gf_load_room         ; OVC_GLR (+27): 10k-2: la imagen de la sala EVARGS (ev_handler, EV_ROOM_LOAD; ovcgf.asm)
                ELSE
                ret                     ; (el nucleo de pruebas no guarda: el resultado del opcode es el del modelo sin partidas)
                nop
                nop
                ret
                nop
                nop
                ret
                nop
                nop
                ret                     ; (10n: OVC_GLR, para que las entradas siguientes caigan igual en los dos montajes)
                nop
                nop
                ENDIF
                jp ovc_setpal           ; OVC_SETPAL (+30): 10n: actorOps 11 (ovcpal.asm)
                jp ovc_palrst           ; OVC_PALRST (+33): 10n: la paleta del actor IX a la identidad (actorOps 1)
                IF PROGRAM
                jp dk_frame             ; OVC_DARK (+36): 10o: oscuridad y linterna, una vez por fotograma (ovcdark.asm)
                jp dk_mask              ; OVC_DKMASK (+39): 10o: la columna compuesta, fuera de la linterna a negro (hr_makecol)
                ELSE
                ret
                nop
                nop
                ret
                nop
                nop
                ENDIF
                IF PROGRAM
                IF DEFINED V4
                jp sf_save              ; OVC_SFSAVE (+42): V4: un campo de la partida (DE = direccion, BC = tamano + tipo; lo llama ovd_verbs.asm)
                jp sf_load              ; OVC_SFLOAD (+45)
                ENDIF
                ENDIF

ovc_op:         ld a,(OPC)
                ld l,a
                ld h,ovc_lo/256
                ld c,(hl)
                inc h
                ld b,(hl)
                push bc
                ret

                include "ovc1.asm"
                include "ovc5.asm"
                include "ovc6.asm"
                include "ovc7.asm"
                include "ovcpal.asm"    ; 10n: la paleta de los actores
                IF PROGRAM
                include "ovc9.asm"      ; fase 9: guardar y cargar
                include "ovcgf.asm"     ; 10k-2: la carga de la imagen de la sala y la disposicion de la pantalla (salen del residente)
                include "ovcdark.asm"   ; 10o: oscuridad y linterna (lights)
                ENDIF
ovc_code_end:
                include "ovctab.inc"
ovc_end:
                IF $ > $2000
                defb EL_OVERLAY_C_NO_CABE_EN_8_KB
                ENDIF
