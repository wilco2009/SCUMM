; ---------------------------------------------------------------------------------------------------------------------------
;  Cache por demanda de las paginas de datos. Las tablas del juego guardan paginas VIRTUALES (dp_first + n de DATA.BIN, cada una de 6 KB
;  en el fichero desde LD_TABLES); la RAM extendida tiene 47 paginas fisicas para ellas (16-62 menos la 50, la del overlay; el indice
;  de la cache es la pagina fisica - 16). map_page_x trae una pagina a la RAM cuando no esta y desaloja con el algoritmo del reloj
;  (un bit de uso por pagina). Asi el juego puede ser mayor que la RAM y el arranque no lee el fichero entero.
; ---------------------------------------------------------------------------------------------------------------------------
DP_PHYS0        equ 16                  ; primera pagina fisica de la cache
                IF DEFINED V4
DP_SKIP0        equ 42                  ; v4: las paginas fisicas 42-52 no son de la cache (42 overlay G (el menu de guardar y cargar), 43 overlay F, 44 pagina de trabajo W, 45 overlay E, 46 overlay D, 47 OBJCLS, 48 overlay C, 49 overlay B, 50 overlay A, 52 almacen de verbos, 51 pagina de trabajo del escalado)
DP_NSKIP        equ 11                  ; los indices que llegan a la 42 saltan once paginas (la 51 es la pagina de trabajo del escalado, OVS_PAGE; la 52 el almacen de verbos, OVV_PAGE)
DP_NIDX         equ 36                  ; indices 0-35: paginas fisicas 16-41 y 53-62 (la 63 es del depurador)
                ELSE
DP_SKIP0        equ 46                  ; v3: las paginas fisicas 46-50 no son de la cache (46 overlay D, 47 OBJCLS, 48 overlay C, 49 overlay B, 50 overlay A)
DP_NSKIP        equ 5                   ; los indices que llegan a la 46 saltan cinco paginas
DP_NIDX         equ 42                  ; indices 0-41: paginas fisicas 16-45 y 51-62 (la 63 es del depurador)
                ENDIF
CMD_FSEEK       equ 54

dp_tab:         defw 0                  ; v3: tamano de la zona de tablas del fichero (cabecera +13): las paginas empiezan ahi
dp_first:       defb 0
dp_n:           defb 0                  ; 0: aun no hay DATA.BIN: map_page es la pagina fisica tal cual
dp_h:           defb 0
dp_on:          defb 0
dp_v:           defb 0
dp_clr:                                 ; lo que se pone a cero al cargar
PMAP:           defs 256                ; pagina virtual -> fisica (0: no esta)
PSLOT:          defs DP_NIDX            ; indice de la cache -> pagina virtual que tiene (0: libre)
PREF:           defs DP_NIDX            ; bit de uso del reloj
dp_hand:        defb 0
DP_CLRLEN       equ $-dp_clr

dp_close:       ld a,(dp_on)            ; cierra el DATA.BIN abierto (restart y salida)
                or a
                ret z
                xor a
                ld (dp_on),a
                ld (dp_n),a
                ld a,(dp_h)
                jp f_close

; A = pagina de datos -> la ventana de datos; conserva BC, DE y HL (v3: el nucleo y los overlays cuentan con BC: en el arnes de pruebas map_page_x solo cambia la pagina)
map_page_x:     push bc
                call map_page_x0
                pop bc
                ret
map_page_x0:    push hl
                push de
                ld e,a                  ; E = pagina virtual
                ld a,(dp_n)
                or a
                jr z,mpx_raw            ; sin DATA.BIN todavia
                ld a,(dp_first)
                ld d,a
                ld a,e
                sub d                   ; A = numero de pagina dentro del fichero
                jr c,mpx_raw
                ld hl,dp_n
                cp (hl)
                jr nc,mpx_raw
                ld d,0
                ld hl,PMAP
                add hl,de
                ld a,(hl)
                or a
                jr z,mpx_miss
                ld c,a                  ; esta: se marca como usada y se mapea
                sub DP_PHYS0
                cp DP_SKIP0-DP_PHYS0
                jr c,mpx_i
                sub DP_NSKIP            ; (indice = pagina fisica - 16, y cinco menos desde la 51)
mpx_i:          ld e,a
                ld hl,PREF
                add hl,de
                ld (hl),1
                ld a,c
                pop de
                pop hl
                jp map_phys
mpx_raw:        ld a,e
                pop de
                pop hl
                jp map_phys

mpx_miss:       ld a,e
                ld (dp_v),a
mpx_ck:         ld a,(dp_hand)          ; el reloj: la primera pagina sin bit de uso (a las usadas se les quita)
                cp DP_NIDX
                jr c,mpx_c2
                xor a
mpx_c2:         ld c,a                  ; C = indice
                inc a
                ld (dp_hand),a
                ld b,0
                ld hl,PREF
                add hl,bc
                ld a,(hl)
                or a
                jr z,mpx_use
                ld (hl),0
                jr mpx_ck
mpx_use:        ld (hl),1
                ld hl,PSLOT
                add hl,bc
                ld a,(hl)               ; la pagina virtual que sale (0: libre)
                or a
                jr z,mpx_free
                ld e,a
                ld d,0
                ld hl,PMAP
                add hl,de
                ld (hl),0
mpx_free:       ld a,(dp_v)
                ld e,a
                ld d,0
                ld hl,PSLOT
                add hl,bc
                ld (hl),a
                ld a,c
                add a,DP_PHYS0
                cp DP_SKIP0
                jr c,mpx_ph
                add a,DP_NSKIP          ; v3: despues de la 45 los indices se desplazan cinco paginas (la 46 pasa a la 51)
mpx_ph:         ld c,a                  ; C = pagina fisica
                ld hl,PMAP
                add hl,de
                ld (hl),c
                ld a,c
                call map_phys           ; la ventana en la pagina que se va a llenar
                ld a,(dp_v)             ; desplazamiento en el fichero = LD_TABLES + 6144 * n = LD_TABLES + ((3 * n) << 11)
                ld hl,dp_first
                sub (hl)
                ld l,a
                ld h,0
                ld d,h
                ld e,l
                add hl,hl
                add hl,de               ; HL = 3 * n
                ld a,l
                and 31
                rlca
                rlca
                rlca
                ld d,a                  ; parte baja: (3n & 31) << 11 = D << 8
                ld b,5
mpx_sh:         srl h
                rr l
                djnz mpx_sh             ; HL = 3n >> 5: la parte alta
                ex de,hl                ; DE = parte alta, H = D de antes
                ld l,0                  ; HL = parte baja
                push de
                ld de,(dp_tab)
                add hl,de
                pop de
                jr nc,mpx_nc
                inc de
mpx_nc:         push de
                push hl
                ld a,CMD_FSEEK
                call mcu_send
                ld a,(dp_h)
                call mcu_send
                pop hl
                ld a,l
                call mcu_send
                ld a,h
                call mcu_send
                pop hl
                ld a,l
                call mcu_send
                ld a,h
                call mcu_send
                call mcu_recv           ; estado
                ld a,(dp_h)
                ld hl,WINDOW
                ld bc,$1800
                call f_read_n
                pop de
                pop hl
                ret
