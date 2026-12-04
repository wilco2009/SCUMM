; =====================================================================
;  ovlf.asm - overlay F de la compilacion V4 (Monkey Island 1, SCUMM v4; M3-6 de SCUMM/V4/PLAN_M3.md): pagina fisica 43, mapeada en el bloque 0 (solo lectura) mientras
;  corre una de sus entradas (call_ovf, vm_core.asm). Lleva los sprites de los actores en formato B (4 bpp, una celda de 32 B por sprite en la hoja del bloque 0
;  con POKE 2129 = 0): ovd_pal.asm y ovd_act.asm con las partes de V4 (busqueda de la animacion por el directorio del traje, celdas de los fondos de celdas,
;  hoja de sprites). El overlay D de V4 ya no lleva los actores. Solo existe con --equ V4=1.
; =====================================================================
                IF DEFINED V4
                include "vm.sym"
                org $0000
                jp actors_run           ; OVF_RUN (+0): los sprites de los actores (una vez por fotograma, desde scumm.asm)
                include "ovd_pal.asm"
                include "ovd_act.asm"
                include "ovf_scale.asm"
                defs (256 - ($ mod 256)) mod 256        ; las tablas fijas del escalado (T_SCALE, NIBT, XFT: 7 paginas) alineadas a 256
SC_TAB:         incbin "ovf_tab.bin"
ovf_code_end:
                IF $ > $2000
                defb EL_OVERLAY_F_NO_CABE_EN_8_KB
                ENDIF
                ENDIF
