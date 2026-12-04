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
ovd_end:
                IF $ > $2000
                defb EL_OVERLAY_D_NO_CABE_EN_8_KB
                ENDIF
