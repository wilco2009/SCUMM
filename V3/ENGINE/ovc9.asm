; =====================================================================
;  ovc9.asm - fase 9 (overlay C; solo en el programa, PROGRAM = 1): guardar y cargar partidas. Se incluye desde ovlc.asm.
;  ScummEngine_v4::o4_saveLoadGame (script_v4.cpp) y ScummEngine::saveState / loadState / saveLoadWithSerializer (saveload.cpp). El modelo es
;  vmmodel3.CoreVM.save_game / load_game / save_load_game / load_save_names; las pruebas, en FASE3.md ("Fase 9" y "Fase 10m").
;
;  El opcode (a = ranura en los 5 bits bajos y la orden en los 3 altos):  $00 numero de ranuras (100)   $20 unidad (3)
;  $40 cargar (3 bien, 5 mal)   $80 guardar (0 bien, 2 mal)   $C0 existe? (6 si, 7 no). Los ficheros son SAVEnn.SAV con nn = ranura (2 cifras, sin "_"),
;  en la carpeta actual (la del juego). En v3 la ranura va de 1 en adelante y el nombre de la partida es la cadena 9 + ranura (STRINGID_SAVENAME1 = 10),
;  que el script del dialogo de Indy3 (sala 14) llena antes de guardar.
;
;  10m: FORMATO LOGICO Y VERSIONADO (como saveload.cpp de ScummVM): el fichero no depende ni del mapa de RAM ni del montaje de DATA.BIN.
;   cabecera (18): "SCV3", version del formato (SLV), juego (DATA.BIN +15), idioma (DATA.BIN +7), campos que lleva, 10 a 0
;   nombre (32)
;   campos, en el orden de sl_desc (la tabla de descriptores: direccion, tamano y tipo): cada uno u16 tamano + los datos. Al cargar, cada campo va a
;   la direccion que tiene AHORA; si el del fichero es mas corto, el resto a 0; si es mas largo, lo que sobra se salta; los que no estan (partida de
;   una version anterior: campos anadidos al final de la tabla) quedan a 0 (los nombres, sin nombre). Un campo nuevo va SIEMPRE al final y sube SLV.
;  Sin direcciones de codigo ni del montaje de DATA.BIN:
;   - ranuras de script y punteros de beginOverride: numero + donde (ScummVM: where) + desplazamiento desde el inicio del script (vm.slot[].offs,
;     cutScenePtr); al cargar, pagina, direccion y SL_BIG se rehacen con los directorios del DATA.BIN actual (sv_base: SCRDIR / BIGDIR, los
;     locales de la sala, el ENCD / EXCD de la sala y el OBCD del objeto). CUTPG no se guarda
;   - MSGPTR y MSGEND, relativos a MSGBUF
;   - los nombres (setObjectName, actorOps 13, verbOps name) apuntan al texto en el script: van como TEXTO (ScummVM guarda rtObjectName,
;     rtActorName y rtVerb); al cargar el texto va a la pagina CLS_PG desde NM_OFF y los nombres apuntan alli por una pagina virtual mas
;     alla del final de DATA.BIN (sl_vfake: PMAP de dp_cache.inc a la pagina fisica CLS_PG)
;   - la sala: CURRD, RBLOB, OBJP... se rehacen con load_room_state (ROOMRES) y encima van las cajas y los objetos guardados (ScummVM guarda
;     rtMatrix y _objs) si su numero coincide
;   - no se guardan: SCRDIR, BIGDIR, CURRD ni las caches (sprites, firmas, MKBUF, aq_*, la capa de texto: se rehacen al cargar), ni lo que es
;     del momento (pila de la API, pagina del overlay, RAI, RESV, DELTA, el suceso de entrada y el raton, SC, ARGS, ESTK...): sigue como esta
;  Al cargar se rehace lo que el estado no lleva: la sala se vuelve a pintar (gf_load_room con CURROOM), la paleta, las filas de texto, los
;  verbos, los objetos y los sprites; el sonido para y empieza otra vez el que sonaba. El script en marcha sigue por donde dice su ranura (se
;  guardo con update_ptr: justo despues del saveLoadGame) y el resultado (3) se escribe en la variable del cargar, como ScummVM (setResult tras
;  loadState).
; =====================================================================
CMD_FWRITE      equ 56
CMD_FCREATE     equ 71
                IF DEFINED V4
SLV             equ 3                   ; version del formato (10m; 2 desde la 10n: la paleta de los actores; 3: el almacen de verbos guardados, T_VST)
                ELSE
SLV             equ 2                   ; version del formato (10m; 2 desde la 10n: la paleta de los actores)
                ENDIF
T_CLS           equ $1000               ; tipo de campo (los 4 bits altos del tamano): 0 tal cual, T_CLS por la ventana con CLS_PG,
T_NM3           equ $2000               ; T_NM3 / T_NMV nombres (pagina y direccion de 3 en 3 o de VSZ en VSZ; el tamano es cuantos), T_ROOM la sala
T_NMV           equ $3000
T_ROOM          equ $4000
T_VST           equ $5000               ; V4: el almacen de verbos guardados (ovd_verbs.asm): el u16 del campo es cuantos registros lleva; cada uno son dos campos (el registro y su nombre)
NM_OFF          equ $1710               ; en CLS_PG: el texto de los nombres cargados (tras COSTDIR4, que acaba en 5894 = $1706)
SL_NAME         equ $9740               ; "SAVEnn.SAV" + 0 (11 bytes)
sl_h            equ $974B               ; manejador del fichero
sl_slot         equ $974C
slp_sid         equ $974D
wr_err          equ $974E
wr_h            equ $974F
SL_TMP          equ $9762               ; cabecera (18); a continuacion, SL_NM (juntos: 50 bytes para leer el nombre sin mas)
SL_NM           equ $9774               ; el nombre (32)
wr_src          equ $9794               ; palabra
wr_cnt          equ $9796               ; palabra
sl_ccur         equ $9798               ; 10a: CUR al empezar a cargar ($FF: desde el bucle principal) y, desde sl_cpos, por donde va el script que carga:
sl_cpos         equ $9799               ; pagina (SL_PAGE), SL_BIG y SPTR (justo despues del opcode)
sl_i            equ $979D               ; 10m: campo en curso
sl_nf           equ $979E               ; campos del fichero
sl_sz           equ $979F               ; palabra: tamano del campo en el fichero (lo que queda de el)
sl_n1           equ $97A1               ; palabra: tamano del campo en RAM (o cuantos nombres)
sl_ad           equ $97A3               ; palabra: su direccion
sl_ty           equ $97A5               ; su tipo (byte alto)
sl_b            equ $97A6               ; un byte para el fichero
sl_wf           equ $97A7               ; 0 contar / 1 escribir (nombres); sentido de sv_cp
sl_tp           equ $97A8               ; palabra: donde va el siguiente nombre en la ventana (CLS_PG)
sl_vf           equ $97AA               ; la pagina virtual de los nombres cargados (0: no hay)
sl_win          equ $97AB               ; la pagina de la ventana al empezar
sv_big          equ $97AC               ; sv_base: indice + 1 en BIGDIR (0: no es grande)
sv_np           equ $97AD               ; paginas del script grande
sv_pg           equ $97AE
sv_pt           equ $97AF               ; palabra
sl_n2           equ $97B1               ; palabra
SL_BAK          equ $97B8               ; 115 B: los punteros vivos mientras se guarda (sv_cp); hasta $982B (UIVB empieza en $98F0)
SL_SNDV         equ sd_qr+1-snd_mt      ; las variables del reproductor (SV+154..SV+177)
                IF SL_PTR-SL_PAGE-1
                defb SL_PAGE_SL_PTR_SEGUIDOS
                ENDIF

; la tabla de descriptores (el orden es el del fichero; lo nuevo, al final y con SLV + 1)
sl_desc:        defw VARS, 512
                defw OBJST, NOBJ
                defw OBJOWN, OWNSZ
                defw WINDOW, T_CLS+3*NOBJ       ; OBJCLS (pagina fria CLS_PG)
                defw SENTN, 1+NSENT*SSZ         ; la cola de frases
                defw RESMAP, 128
                defw ROOMRES, 1                 ; (antes que la sala)
                defw P3Y, 2*NACT
                defw ROOMPAL, 32                ; y SHADOWPAL
                defw SLOTS, NSLOT*16            ; SL_PAGE = 0, SL_PTR = desplazamiento, SL_BIG = 0
                defw LOCALS, NSLOT*NLOCAL*2
                defw NEST, MAXNEST*4
                defw CUTDATA, MAXCUT*2
                defw CUTPTR, MAXCUT*2           ; desplazamientos (0: no hay)
                defw CUTSCR, MAXCUT
                defw CUR, 1
                defw NESTN, 1
                defw CUTSP, 1
                defw CUTIDX, 1
                defw CURROOM, 1
                defw RNDST, 2
                defw CAMCUR, 2
                defw CAMDEST, 2
                defw CAMMODE, 1
                defw CAMFOL, 1
                defw CAMMOV, 1
                defw SSTRIP, 2
                defw HAVEMSG, 1
                defw KEEPTXT, 1
                defw USETALK, 1
                defw TALKDLY, 2
                defw LASTSND, 2
                defw EGOPOS, 1
                defw INVSL, 2*NINV
                defw USERPUT, 2
                defw CURSTATE, 2
                defw MAINTOP, 2
                defw MAINH, 2
                defw STRLEN, NSTR
                defw STRPOS, 2*NSTR
                defw STREND, 2
                defw STRSL, 44
                defw WRK, 11
                defw MSGPTR, 2                  ; relativo a MSGBUF
                defw MSGCNT, 2
                defw MSGEND, 2                  ; relativo a MSGBUF
                defw CHARCOL, 1
                defw ACTORS, NACT*ASIZE
                defw NEWNAMES, 2*NNAMES         ; los objetos con nombre nuevo
                defw NEWNAMES+2*NNAMES, T_NM3+NNAMES
                defw ACTNAMES, T_NM3+NACT
                defw VERBS, NVERB*VSZ           ; (V_NPG / V_NAD los pone el campo siguiente)
                defw VERBS+V_NPG, T_NMV+NVERB
                defw STRHEAP, STRMAX
                defw snd_mt, SL_SNDV
                defw MSGBUF, MSG_MAX
                defw RBLOB, T_ROOM              ; las cajas y los objetos de la sala (RBLOB+1 y OBJP)
                defw ACTPAL, 8*NACT             ; 10n (SLV 2): la paleta de los actores (en una partida anterior queda a 0 = identidad)
                IF DEFINED V4
                defw BITS2, BITS+80-BITS2       ; V4: los bits (con el hueco de entre medias)
                defw EXT, 208                   ; V4: las variables 256-359
                defw SCSLOT, 200                ; V4: las ranuras de escala
                defw BXSC, 128                  ; V4: la escala de cada caja
                defw MATNEW, 1                  ; V4: la matriz de cajas la hizo createBoxMatrix (al cargar se rehace desde las banderas guardadas)
                defw VREC, T_VST+1              ; V4 (SLV 3): el almacen de verbos guardados (OVV_PAGE); en una partida anterior no esta y los guardados estan en VERBS (vs_mig)
                ENDIF
sl_desc_end:
NF              equ (sl_desc_end-sl_desc)/4
sl_magic:       defb "SCV3"

; sl_main: A = el byte a del opcode -> HL = el resultado
sl_main:        ld c,a
                and $1F
                ld (sl_slot),a
                ld a,c
                and $E0
                ld hl,100
                ret z                   ; 0: numero de ranuras
                cp $20
                ld l,3
                ret z                   ; 1: unidad
                cp $40
                jp z,sl_load
                cp $80
                jp z,sl_save
                cp $C0
                jp z,sl_test
                ld hl,0
                ret

; la entrada fija OVC_SLOAD (la usa el bucle principal con DBG_SAVE): C = el byte a
sl_entry:       ld a,c
                jr sl_main

; SAVEnn.SAV con nn = ranura
sl_name:        ld hl,sl_tpl
                ld de,SL_NAME
                ld bc,11
                ldir
                ld a,(sl_slot)
                ld b,'0'-1
sln_t:          inc b
                sub 10
                jr nc,sln_t
                add a,10+'0'
                ld hl,SL_NAME+4
                ld (hl),b
                inc hl
                ld (hl),a
                ret
sl_tpl:         defb "SAVE00.SAV",0

; SL_NM = el nombre de la partida de la ranura: la cadena 9 + ranura (hasta 31 caracteres), o vacio
sl_getname:
                IF DEFINED V4
                ELSE
                ld hl,SL_NM
                ld de,SL_NM+1
                ld bc,31
                ld (hl),0
                ldir
                ld a,(sl_slot)
                add a,9
                cp NSTR
                ret nc
                ld (slp_sid),a
                call sl_strp            ; HL = su direccion; Z si no existe
                ret z
                ld de,SL_NM
                ld b,31
sgn_l:          ld a,(hl)
                or a
                ret z
                ld (de),a
                inc hl
                inc de
                djnz sgn_l
                ret
                ENDIF

; sl_strp: slp_sid = id de cadena -> HL = su direccion en STRHEAP, C = su longitud (con el 0); Z si la cadena no existe (id < NSTR)
sl_strp:        ld a,(slp_sid)
                ld e,a
                ld d,0
                ld hl,STRLEN
                add hl,de
                ld c,(hl)
                ld a,c
                or a
                ret z
                ld hl,STRPOS
                add hl,de
                add hl,de
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld hl,STRHEAP
                add hl,de
                or 1                    ; NZ
                ret

; A = (sl_h): escribe BC bytes desde HL
sl_wr:          ld a,(sl_h)
                jp f_write_n

; A = (sl_h): lee BC bytes en HL
sl_rd:          ld a,(sl_h)
                jp f_read_n

; ---------------------------------------------------------------- guardar
sl_save:        call update_ptr         ; el puntero del script en marcha va a su ranura: al cargar sigue justo despues de este opcode
                call sl_name
                ld hl,SL_NAME
                call f_create
                cp $FF
                ld hl,2
                ret z
                ld (sl_h),a
                ld a,(WINPG)
                ld (sl_win),a
                xor a
                ld (wr_err),a
                ld hl,SL_TMP            ; la cabecera
                ld de,SL_TMP+1
                ld bc,17
                ld (hl),a
                ldir
                ld hl,sl_magic
                ld de,SL_TMP
                ld bc,4
                ldir
                ex de,hl
                ld (hl),SLV
                inc hl
                ld a,(ld_hdr+15)        ; juego
                ld (hl),a
                inc hl
                ld a,(ld_hdr+7)         ; idioma
                ld (hl),a
                inc hl
                ld (hl),NF
                IF DEFINED V4
                ELSE
                call sl_getname         ; (V4: el nombre ya esta en SL_NM)
                ENDIF
                ld hl,SL_TMP
                ld bc,50
                call sl_wr
                xor a
                call sv_cp              ; los punteros vivos a SL_BAK...
                call sv_log             ; ... y en su sitio, desplazamientos
                ld hl,sl_desc
sls_f:          ld e,(hl)
                inc hl
                ld d,(hl)
                inc hl
                ld c,(hl)
                inc hl
                ld b,(hl)
                inc hl
                push hl
                call sf_save
                pop hl
                ld de,sl_desc_end
                or a
                sbc hl,de
                add hl,de
                jr nz,sls_f
                ld a,1
                call sv_cp              ; vuelven los punteros vivos
                ld a,(sl_h)
                call f_close
                ld a,(sl_win)
                call map_phys
                ld hl,0
                ld a,(wr_err)
                or a
                ret z
                ld hl,2
                ret

; un campo: DE = direccion, BC = tamano + tipo
sf_save:        call sf_split
                cp T_NM3/256
                jr nc,sfs_sp
                ld (sl_sz),bc
                call sl_wsz
                ld hl,(sl_ad)
                ld bc,(sl_n1)
                ld a,(sl_ty)
                or a
                jp z,sl_wr
                call cls_open
                call sl_wr
                jp cls_close
sfs_sp:         cp T_ROOM/256
                jr z,sfs_room
                IF DEFINED V4
                cp T_VST/256
                jp z,sfs_vst
                ENDIF
                ld hl,0                 ; nombres: una pasada para el tamano y otra para escribir
                ld (sl_sz),hl
                xor a
                call nm_pass
                call sl_wsz
                ld a,1
nm_pass:        ld (sl_wf),a            ; cada nombre: u8 longitud (con el 0 final; 0 = sin nombre) y los bytes
                ld hl,(sl_ad)
                ld a,(sl_n1)
                ld b,a
nmp_l:          push bc
                push hl
                ld a,(hl)
                or a
                ld bc,0
                jr z,nmp_z
                inc hl
                ld e,(hl)
                inc hl
                ld d,(hl)
                call map_page
                call nm_len             ; BC = longitud (0 si pasa de 255)
nmp_z:          ld a,c
                ld (sl_b),a
                ld hl,(sl_sz)
                add hl,bc
                inc hl
                ld (sl_sz),hl
                ld a,(sl_wf)
                or a
                jr z,nmp_n
                push de
                push bc
                ld hl,sl_b
                ld bc,1
                call sl_wr
                pop bc
                pop hl
                call sl_wr
nmp_n:          pop hl
                call nm_next
                pop bc
                djnz nmp_l
                ret
sfs_room:       ld a,(NBOXES)           ; la sala: u8 cajas, sus 18 bytes, u8 objetos y sus 14 bytes
                ld e,18
                call mul8
                ld (sl_n1),hl
                ld a,(NROBJ)
                ld e,OB_SZ
                call mul8
                ld (sl_n2),hl
                ld de,(sl_n1)
                add hl,de
                inc hl
                inc hl
                ld (sl_sz),hl
                call sl_wsz
                ld hl,NBOXES
                ld bc,1
                call sl_wr
                ld hl,RBLOB+1
                ld bc,(sl_n1)
                call sl_wr
                ld hl,NROBJ
                ld bc,1
                call sl_wr
                ld hl,(OBJP)
                ld bc,(sl_n2)
                jp sl_wr

                IF DEFINED V4
sfs_vst:        ld hl,OVD_VSCOUNT       ; el u16 del campo = cuantos registros guardados; los escribe el overlay D (OVD_VSFSAVE) con sf_save
                call call_ovd
                ld (sl_sz),hl
                call sl_wsz
                ld hl,OVD_VSFSAVE
                jp call_ovd
                ENDIF

sl_wsz:         ld hl,sl_sz             ; escribe u16 (sl_sz)
                ld bc,2
                jp sl_wr

; DE = direccion, BC = tamano + tipo -> sl_ad, sl_n1 (tamano), sl_ty y A = tipo (byte alto), BC = tamano
sf_split:       ld (sl_ad),de
                ld a,b
                and $0F
                ld h,a
                ld l,c
                ld (sl_n1),hl
                ld a,b
                and $F0
                ld (sl_ty),a
                ld b,h
                ret

; HL = entrada de nombre -> la siguiente (de 3 en 3 o de VSZ en VSZ segun sl_ty)
nm_next:        ld de,3
                ld a,(sl_ty)
                cp T_NMV/256
                jr nz,nmx
                ld e,VSZ
nmx:            add hl,de
                ret

; DE = cadena (en la ventana) -> BC = bytes hasta su 0 final incluido (la regla de scan_len / read_raw_string), 0 si pasa de 255
nm_len:         ld h,d
                ld l,e
                ld bc,0
nml_l:          ld a,(hl)
                inc hl
                inc bc
                or a
                jr z,nml_e
                inc a
                jr nz,nml_l
                ld a,(hl)               ; $FF + codigo; salvo 1, 2, 3 y 8, dos bytes mas
                inc hl
                inc bc
                or a
                jr z,nml_2
                cp 4
                jr c,nml_l
                cp 8
                jr z,nml_l
nml_2:          inc hl
                inc hl
                inc bc
                inc bc
                jr nml_l
nml_e:          ld a,b
                or a
                ret z
                ld bc,0
                ret

; HL = A * E
mul8:           ld hl,0
                ld d,h
                ld b,8
m8_l:           add hl,hl
                rla
                jr nc,m8_n
                add hl,de
m8_n:           djnz m8_l
                ret

; A = 0: los punteros vivos (SL_PAGE, SL_PTR, SL_BIG de cada ranura, CUTPTR, CUTPG, MSGPTR, MSGEND) a SL_BAK; A = 1: vuelven de SL_BAK
sv_cp:          ld (sl_wf),a
                ld de,SL_BAK
                ld hl,SLOTS+SL_PAGE
                ld b,NSLOT
svc_l:          push bc
                ld bc,3
                call svc_x
                ld bc,SL_BIG-SL_PAGE-3
                add hl,bc
                ld bc,1
                call svc_x
                ld bc,16-(SL_BIG+1-SL_PAGE)
                add hl,bc
                pop bc
                djnz svc_l
                ld hl,CUTPTR
                ld bc,2*MAXCUT
                call svc_x
                ld hl,CUTPG
                ld bc,MAXCUT
                call svc_x
                ld hl,MSGPTR
                ld bc,2
                call svc_x
                ld hl,MSGEND
                ld bc,2
svc_x:          ld a,(sl_wf)            ; HL = lo vivo, DE = la copia, BC bytes; los dos avanzan
                or a
                jr z,svx_0
                ex de,hl
                ldir
                ex de,hl
                ret
svx_0:          ldir
                ret

; los punteros vivos pasan a ser logicos: MSGPTR y MSGEND relativos a MSGBUF; cada beginOverride y cada ranura viva, desplazamiento desde el inicio de su script
sv_log:         ld de,MSGBUF
                ld hl,(MSGPTR)
                or a
                sbc hl,de
                ld (MSGPTR),hl
                ld hl,(MSGEND)
                or a
                sbc hl,de
                ld (MSGEND),hl
                ld c,0
svl_c:          push bc
                call cut_ent            ; HL = CUTPTR[i], DE = su direccion, IX = su ranura, A = CUTPG[i]
                jr z,svl_cn
                push de
                ex de,hl
                call p2o
                pop de
                ex de,hl
                ld (hl),e
                inc hl
                ld (hl),d
svl_cn:         pop bc
                inc c
                ld a,c
                cp MAXCUT
                jr c,svl_c
                ld ix,SLOTS
                ld b,NSLOT
svl_s:          push bc
                ld a,(ix+SL_STAT)
                or a
                jr z,svl_sn
                ld e,(ix+SL_PTR)
                ld d,(ix+SL_PTR+1)
                ld a,(ix+SL_PAGE)
                call p2o
                ld (ix+SL_PTR),l
                ld (ix+SL_PTR+1),h
                xor a
                ld (ix+SL_PAGE),a
                ld (ix+SL_BIG),a
svl_sn:         ld de,16
                add ix,de
                pop bc
                djnz svl_s
                ret

; C = i -> HL = CUTPTR[i] (Z si es 0), DE = la direccion de CUTPTR[i], IX = la ranura CUTSCR[i], A = CUTPG[i]
cut_ent:        ld b,0
                ld hl,CUTSCR
                add hl,bc
                ld a,(hl)
                call slot_addr
                push hl
                pop ix
                ld hl,CUTPTR
                add hl,bc
                add hl,bc
                ex de,hl
                ld hl,CUTPG
                add hl,bc
                ld a,(de)
                ld c,a
                inc de
                ld a,(de)
                dec de
                ld b,a
                ld a,(hl)
                ld h,b
                ld l,c
                push af
                ld a,h
                or l
                pop bc                  ; B = CUTPG[i] (el flag Z de 'or l' se queda)
                ld a,b
                ret

; sv_base: IX = ranura -> A = pagina de su inicio (0: el script no existe en este DATA.BIN), HL = direccion de su inicio; sv_big = indice + 1
; en BIGDIR (A = la primera pagina, sv_np = cuantas) o 0. Como getScriptBaseAddress: global (SCRDIR / BIGDIR), local de la sala en uso (CURRD),
; ENCD / EXCD de la sala en uso (10002 / 10001) y, si no, el OBCD del objeto (ODIR)
sv_base:        xor a
                ld (sv_big),a
                ld l,(ix+SL_NUM)
                ld h,(ix+SL_NUM+1)
                ld a,(ix+SL_WHERE)
                cp WIO_GLOBAL
                jr z,svb_g
                cp WIO_LOCAL
                jr z,svb_l
                ld de,-SCRIPT_NUM_EXCD
                add hl,de
                ld a,h
                or a
                jr nz,svb_o
                ld a,l
                ld hl,CURRD+3           ; EXCD
                or a
                jr z,svb_rd
                dec a
                ld hl,CURRD+0           ; ENCD
                jr z,svb_rd
svb_o:          ld c,(ix+SL_NUM)
                ld b,(ix+SL_NUM+1)
                jp odir
svb_g:          ld a,h
                or a
                jr nz,svb_no
                ld a,l
                cp NGLOBAL
                jr nc,svb_no
                ld e,l
                ld d,0
                add hl,hl
                add hl,de
                ld de,SCRDIR
                add hl,de
                ld a,(hl)
                inc a
                jr nz,svb_rd
svb_gb:         inc hl                  ; grande: la direccion es su indice en BIGDIR
                ld a,(hl)
                inc a
                ld (sv_big),a
                call big_entry
                inc hl
                ld a,(hl)
                ld (sv_np),a
                inc hl
                ld a,(hl)               ; primera pagina
                inc hl
                inc hl
                jr svb_ad
svb_l:          ld a,(CURRD+9)          ; locales: n x (id, pagina, direccion)
                or a
                ret z
                ld b,a
                ld a,(CURRD+18)
                call map_page
                ld hl,(CURRD+19)
                ld c,(ix+SL_NUM)
svbl_l:         ld a,(hl)
                cp c
                jr z,svb_rd1
                inc hl
                inc hl
                inc hl
                inc hl
                djnz svbl_l
svb_no:         xor a
                ret
svb_rd1:        inc hl
                IF DEFINED V4
                ld a,(hl)               ; V4: un local grande lleva pagina 255 y su indice en BIGDIR (pack_data3, ovb_rslocal)
                inc a
                jr z,svb_gb
                ENDIF
svb_rd:         ld a,(hl)               ; HL -> pagina, direccion
                inc hl
svb_ad:         ld e,(hl)
                inc hl
                ld h,(hl)
                ld l,e
                ret

; p2o: IX = ranura, A = pagina, DE = direccion en la ventana -> HL = desplazamiento desde el inicio del script (en uno grande, la pagina k
; empieza en k * 4096: es_cross)
p2o:            ld (sv_pg),a
                ld (sv_pt),de
                call sv_base
                ld c,a
                ld a,(sv_pg)
                sub c
                add a,a
                add a,a
                add a,a
                add a,a
                ex de,hl
                ld hl,(sv_pt)
                add a,h
                ld h,a
                or a
                sbc hl,de
                ret

; o2p: IX = ranura, HL = desplazamiento -> A = pagina, DE = direccion, sv_big; carry si el script no existe
o2p:            push hl
                call sv_base
                pop de
                or a
                scf
                ret z
                add hl,de
                ex de,hl
                ld c,a
                ld a,(sv_big)
                or a
                ld a,c
                ret z
                ld a,d                  ; grande: k = L >> 12, como mucho la ultima pagina
                sub WINDOW/256
                rrca
                rrca
                rrca
                rrca
                and $0F
                ld b,a
                ld a,(sv_np)
                dec a
                cp b
                jr nc,o2p_k
                ld b,a
o2p_k:          ld a,b
                add a,a
                add a,a
                add a,a
                add a,a
                neg
                add a,d
                ld d,a
                ld a,c
                add a,b
                or a
                ret

; ---------------------------------------------------------------- existe
sl_test:        call sl_name
                ld hl,SL_NAME
                call f_open
                cp $FF
                ld hl,7
                ret z
                call f_close
                ld hl,6
                ret

; ---------------------------------------------------------------- cargar
sl_load:        call sl_name
                ld hl,SL_NAME
                call f_open
                cp $FF
                ld hl,5
                ret z
                ld (sl_h),a
                ld hl,SL_TMP            ; cabecera y nombre
                ld bc,50
                call sl_rd
                ld hl,SL_TMP            ; "SCV3", version 1..SLV, este juego y este idioma (si no, no se toca nada)
                ld de,sl_magic
                ld b,4
sll_c:          ld a,(de)
                cp (hl)
                jp nz,sll_bad
                inc hl
                inc de
                djnz sll_c
                ld a,(hl)
                dec a
                cp SLV
                jp nc,sll_bad
                inc hl
                ld a,(ld_hdr+15)
                cp (hl)
                jp nz,sll_bad
                inc hl
                ld a,(ld_hdr+7)
                cp (hl)
                jp nz,sll_bad
                inc hl
                ld a,(hl)
                ld (sl_nf),a
                ld a,(WINPG)
                ld (sl_win),a
                ld a,(CUR)              ; 10a: el script que carga sigue despues por donde va AHORA (ver el final de sl_load)
                ld (sl_ccur),a
                inc a
                jr z,sll_nc
                ld ix,(CURSLOT)
                ld a,(ix+SL_PAGE)
                ld (sl_cpos),a
                ld a,(ix+SL_BIG)
                ld (sl_cpos+1),a
                ld hl,(SPTR)
                ld (sl_cpos+2),hl
sll_nc:         call sl_vfake           ; a partir de aqui el estado cambia
                ld hl,WINDOW+NM_OFF
                ld (sl_tp),hl
                xor a
                ld (sl_i),a
                ld hl,sl_desc
sll_f:          ld e,(hl)
                inc hl
                ld d,(hl)
                inc hl
                ld c,(hl)
                inc hl
                ld b,(hl)
                inc hl
                push hl
                call sf_load
                pop hl
                ld a,(sl_i)
                inc a
                ld (sl_i),a
                cp NF
                jr c,sll_f
                ld a,(sl_h)
                call f_close
                call sv_phys            ; los punteros logicos vuelven a ser direcciones
                ld a,(sl_win)
                call map_phys
                call aq_init            ; sprites: la cache de firma y los contadores de poses
                call gt_load            ; 10d: la tabla de puertas de la sala de la partida
                IF DEFINED V4
                ld a,(MATNEW)           ; V4: la matriz de cajas se rehace con las banderas guardadas (ScummVM guarda la matriz; la pagina W no se guarda)
                or a
                ld hl,OVE_CBM
                call nz,call_ove
                ENDIF
                ld a,(CURROOM)          ; la sala se vuelve a pintar (con los objetos que dice OBJST) y los actores esperan dos fotogramas
                ld (EVARGS),a
                ld a,EV_ROOM_LOAD
                call ev_handler
                ld a,EV_PALETTE
                call ev_handler
                ld hl,255               ; las filas de mensajes de arriba, borradas
                ld (EVARGS),hl
                ld a,EV_TEXT
                call ev_handler
                ld a,EV_VERB            ; verbos y objetos se vuelven a componer
                call ev_handler
                ld a,EV_OBJSTATE
                call ev_handler
                call sl_snd
                ld a,(CUR)              ; el script en marcha es el de la ranura restaurada...
                cp $FF
                jr z,sll_done
                ld a,(sl_ccur)          ; 10a: ...pero sigue justo despues del opcode de CARGAR, no del de guardar: o4_saveLoadGame de ScummVM acaba con
                inc a                   ; updateScriptPtr / getScriptBaseAddress / resetScriptPointer y loadState no toca _scriptPointer. El dialogo de Indy3
                jr z,sll_ls             ; (script 9) guarda en un opcode y carga en otro: siguiendo por el de guardar se quedaba en un bucle sin ceder el turno.
                ld a,(CUR)              ; (cargando desde el bucle principal, DBG_SAVE, la ranura sigue por donde la dejo el guardado)
                call slot_addr
                push hl
                pop ix
                ld a,(sl_cpos)
                ld (ix+SL_PAGE),a
                ld a,(sl_cpos+1)
                ld (ix+SL_BIG),a
                ld hl,(sl_cpos+2)
                ld (ix+SL_PTR),l
                ld (ix+SL_PTR+1),h
sll_ls:         ld a,(CUR)
                call load_slot
sll_done:
                IF DEFINED V4
                ld hl,1                 ; VAR_FIXEDDISK = 1 tambien al cargar (vars.cpp:801, version >= 4): las partidas guardadas con 0 (de antes de ponerlo en el arranque, o regrabadas desde ellas) saltaban en Monkey las partes de los scripts que lo comprueban (la pose de la nota en la sala 37)
                ld (VAR_FIXEDDISK),hl
                ENDIF
                ld hl,3
                ret
sll_bad:        ld a,(sl_h)
                call f_close
                ld hl,5
                ret

; un campo: DE = direccion, BC = tamano + tipo. Si el fichero lo lleva (sl_i < sl_nf), su tamano en sl_sz; si no, 0
sf_load:        call sf_split
                ld hl,0
                ld (sl_sz),hl
                ld a,(sl_i)
                ld hl,sl_nf
                cp (hl)
                jr nc,sfl_a
                ld hl,sl_sz
                ld bc,2
                call sl_rd
sfl_a:          ld a,(sl_ty)
                cp T_NM3/256
                jr nc,sfl_sp
                or a
                call nz,cls_open
                ld hl,(sl_n1)
                ld de,(sl_sz)
                or a
                sbc hl,de               ; HL = en RAM - en el fichero
                jr c,sfl_long
                push hl                 ; lo que falta, a 0
                ld b,d
                ld c,e
                ld hl,(sl_ad)
                push hl
                call sl_rd
                pop hl
                ld de,(sl_sz)
                add hl,de
                pop bc
                call sl_zero
                jr sfl_e
sfl_long:       ld hl,(sl_ad)           ; el del fichero es mas largo: lo que cabe y se salta el resto
                ld bc,(sl_n1)
                call sl_rd
                ld hl,(sl_sz)
                ld de,(sl_n1)
                or a
                sbc hl,de
                call sl_skip
sfl_e:          ld a,(sl_ty)
                or a
                ret z
                jp cls_close
sfl_sp:         cp T_ROOM/256
                IF DEFINED V4
                jp z,sfl_room
                ELSE
                jr z,sfl_room
                ENDIF
                IF DEFINED V4
                cp T_VST/256
                jr nz,sfl_nv
                                        ; V4: el almacen de verbos (sl_sz = 0 registros si la partida es anterior): lo carga el overlay D con sf_load (y alli, vs_mig, las antiguas)
                ld hl,OVD_VSFLOAD
                jp call_ovd
sfl_nv:
                ENDIF
                ld hl,(sl_ad)           ; nombres: el texto a CLS_PG desde NM_OFF y la entrada apunta alli (pagina sl_vf); sin texto o sin sitio, pagina 0
                ld a,(sl_n1)
                ld b,a
sfn_l:          push bc
                push hl
                xor a
                ld (sl_b),a
                ld hl,(sl_sz)
                ld a,h
                or l
                jr z,sfn_0
                dec hl
                ld (sl_sz),hl
                ld hl,sl_b
                ld bc,1
                call sl_rd
                ld a,(sl_b)
                or a
                jr z,sfn_0
                ld c,a
                ld b,0
                ld hl,(sl_sz)
                or a
                sbc hl,bc
                ld (sl_sz),hl
                ld hl,(sl_tp)
                add hl,bc
                ld a,h
                cp WINDOW/256+$20
                jr c,sfn_fit
                jr nz,sfn_sk
                ld a,l
                or a
                jr nz,sfn_sk            ; (hasta $4000 justo)
sfn_fit:        ld a,(sl_vf)
                or a
                jr z,sfn_sk
                ld a,CLS_PG
                call map_phys
                ld hl,(sl_tp)
                push hl
                call sl_rd
                ld hl,(rd_dst)          ; (f_read_n deja el destino siguiente en rd_dst)
                ld (sl_tp),hl
                pop de
                ld a,(sl_vf)
                jr sfn_set
sfn_sk:         ld h,b
                ld l,c
                call sl_skip
sfn_0:          xor a
sfn_set:        pop hl
                push hl
                ld (hl),a
                inc hl
                ld (hl),e
                inc hl
                ld (hl),d
                pop hl
                call nm_next
                pop bc
                djnz sfn_l
                ld hl,(sl_sz)           ; lo que sobre del campo
                jp sl_skip
sfl_room:       ld a,(ROOMRES)          ; la sala de la partida desde el DATA.BIN de ahora (CURRD, RBLOB, OBJP, NROBJ, MATP, NBOXES y las puertas)...
                ld c,a
                ld b,1
                call ovc_room
                ld hl,(sl_sz)           ; ... y encima, si el numero coincide, las cajas y los objetos guardados
                ld a,h
                or l
                ret z
                ld hl,NBOXES
                ld e,18
                call sfr_part
                ld hl,(OBJP)
                push hl
                ld hl,NROBJ
                ld e,OB_SZ
                pop bc                  ; BC = OBJP
                jr sfr_go
; HL = el contador de ahora, E = bytes de cada registro: lee el contador del fichero y sus registros (a RBLOB+1 si coincide; si no, se saltan)
sfr_part:       ld bc,RBLOB+1
sfr_go:         push bc
                push de
                push hl
                ld hl,sl_b
                ld bc,1
                call sl_rd
                pop hl
                pop de
                ld a,(sl_b)
                cp (hl)
                push af
                call mul8               ; HL = n * E
                ld b,h
                ld c,l
                pop af
                pop hl                  ; destino
                jp z,sl_rd
                ld h,b
                ld l,c
                jp sl_skip

; HL = bytes que se saltan del fichero (por GW, de 256 en 256)
sl_skip:        ld a,h
                or l
                ret z
                ld bc,256
                ld a,h
                or a
                jr nz,sk_c
                ld c,l
                ld b,0
sk_c:           push hl
                push bc
                ld hl,GW
                call sl_rd
                pop bc
                pop hl
                or a
                sbc hl,bc
                jr sl_skip

; HL = destino, BC = bytes a 0
sl_zero:        ld a,b
                or c
                ret z
                ld (hl),0
                dec bc
                ld a,b
                or c
                ret z
                ld d,h
                ld e,l
                inc de
                ldir
                ret

; sl_vf = la pagina virtual de los nombres cargados: la que sigue a la ultima de DATA.BIN, con PMAP a la pagina fisica CLS_PG (dp_n crece en
; 1 la primera vez; el reloj de la cache no la ve: no esta en PSLOT). Sin DATA.BIN, map_page es la pagina fisica tal cual: CLS_PG
sl_vfake:       ld a,(dp_n)
                or a
                ld b,CLS_PG
                jr z,svf_e
                ld hl,dp_first
                add a,(hl)
                ld b,a                  ; dp_first + dp_n
                dec a
                ld e,a
                ld d,0
                ld hl,PMAP
                add hl,de
                ld a,(hl)
                cp CLS_PG
                jr z,svf_e1             ; ya estaba
                ld a,b
                or a
                jr z,svf_e              ; (no cabe en 255: sin nombres)
                ld e,b
                ld hl,PMAP
                add hl,de
                ld (hl),CLS_PG
                ld hl,dp_n
                inc (hl)
svf_e:          ld a,b
                ld (sl_vf),a
                ret
svf_e1:         dec b
                jr svf_e

; los punteros logicos vuelven a ser direcciones (con los directorios del DATA.BIN de ahora): MSGPTR, MSGEND, las ranuras y los beginOverride.
; Una ranura cuyo script ya no existe se para; un beginOverride, se borra
sv_phys:        ld de,MSGBUF
                ld hl,(MSGPTR)
                add hl,de
                ld (MSGPTR),hl
                ld hl,(MSGEND)
                add hl,de
                ld (MSGEND),hl
                ld ix,SLOTS
                ld b,NSLOT
svp_s:          push bc
                ld a,(ix+SL_STAT)
                or a
                jr z,svp_sn
                ld l,(ix+SL_PTR)
                ld h,(ix+SL_PTR+1)
                call o2p
                jr nc,svp_ok
                ld (ix+SL_STAT),0
                jr svp_sn
svp_ok:         ld (ix+SL_PAGE),a
                ld (ix+SL_PTR),e
                ld (ix+SL_PTR+1),d
                ld a,(sv_big)
                ld (ix+SL_BIG),a
svp_sn:         ld de,16
                add ix,de
                pop bc
                djnz svp_s
                ld c,0
svp_c:          push bc
                call cut_ent            ; HL = desplazamiento, DE = su sitio en CUTPTR, IX = la ranura
                jr z,svp_cn
                push de
                call o2p
                pop hl
                jr nc,svp_c1
                ld de,0                 ; el script ya no existe: sin beginOverride
svp_c1:         ld (hl),e
                inc hl
                ld (hl),d
                pop bc
                push bc
                ld b,0
                ld hl,CUTPG
                add hl,bc
                ld (hl),a
svp_cn:         pop bc
                inc c
                ld a,c
                cp MAXCUT
                jr c,svp_c
                ret

; el sonido para y vuelve a empezar el que sonaba (el estado del reproductor viene del fichero)
sl_snd:         call sd_stopvgm
                ld a,(sd_cur)
                or a
                ret z
                ld (sd_nn),a
                ld a,(WINPG)
                push af
                ld a,(sd_nn)
                call sd_idx             ; B prioridad, C banderas; carry si no existe (cambia la ventana de datos)
                jr c,sl_s0
                ld a,c
                ld (sd_nf),a
                pop af
                call map_phys
                jp sc_nt                ; parar, bucle y PLAY_VGM
sl_s0:          pop af
                jp map_phys

; ---------------------------------------------------------------- nombres de las partidas (saveLoadVars 2 al cargar)
; OVC_NAME1: SC+9 = id de cadena que existe (call_ovc pisa A); SC+4 = el primer id del rango (a). La cadena a + k - 1 recibe el nombre de la partida k (los caracteres
; fuera de 32-122 y el 64, como "_"), o queda vacia si la partida no existe
sl_name1:       ld a,(SC+9)
                ld (slp_sid),a
                ld b,a
                ld a,(SC+4)
                ld c,a
                ld a,b
                sub c
                inc a                   ; ranura = id - a + 1
                jr z,slp_none
                cp 32
                jr nc,slp_none
                ld (sl_slot),a
                call sl_name
                ld hl,SL_NAME
                call f_open
                cp $FF
                jr z,slp_none
                ld (sl_h),a
                ld hl,SL_TMP
                ld bc,50
                call f_read_n
                ld a,(sl_h)
                call f_close
                call sl_strp            ; HL = destino, C = longitud
                ret z
                ex de,hl
                ld hl,SL_NM
                ld a,c
                sub 2
                jr nc,slp_n
                xor a
slp_n:           ld b,a                  ; hasta longitud - 2 caracteres
                or a
                jr z,slp_end
slp_l:           ld a,(hl)
                or a
                jr z,slp_end
                cp 32
                jr c,slp_sub
                cp 123
                jr nc,slp_sub
                cp 64
                jr nz,slp_ok
slp_sub:         ld a,'_'
slp_ok:          ld (de),a
                inc hl
                inc de
                djnz slp_l
slp_end:         xor a
                ld (de),a
                ret
slp_none:        call sl_strp
                ret z
                ld (hl),0
                ret

; ---------------------------------------------------------------- ficheros (de V2/ENGINE/save.asm)
; HL = nombre acabado en 0 -> A = manejador ($FF si no se puede crear): crea el fichero o lo vacia
f_create:       ld b,0
                push hl
fcr_l:          ld a,(hl)
                or a
                jr z,fcr_e
                inc hl
                inc b
                jr fcr_l
fcr_e:          pop hl
                ld a,CMD_FCREATE
                call mcu_send
                ld a,b
                call mcu_send
                inc b
                jr fcr_t
fcr_s:          ld a,(hl)
                inc hl
                call mcu_send
fcr_t:          djnz fcr_s
                jp mcu_recv

; A = manejador, HL = origen, BC = cuantos (cualquier cantidad): en trozos de CHUNK; wr_err pasa a distinto de 0 si el MCU rechaza alguno
f_write_n:      ld (wr_h),a
                ld (wr_src),hl
                ld (wr_cnt),bc
fwn_l:          ld bc,(wr_cnt)
                ld a,b
                or c
                ret z
                ld hl,CHUNK
                or a
                sbc hl,bc
                jr c,fwn_full
                ld d,b
                ld e,c
                jr fwn_go
fwn_full:       ld de,CHUNK
fwn_go:         push de
                ld a,CMD_FWRITE
                call mcu_send
                ld a,(wr_h)
                call mcu_send
                ld a,e
                call mcu_send
                ld a,d
                call mcu_send
                ld hl,(wr_src)
fwn_b:          ld a,(hl)
                inc hl
                call mcu_send
                dec de
                ld a,d
                or e
                jr nz,fwn_b
                ld (wr_src),hl
                call mcu_recv
                ld hl,wr_err
                or (hl)
                ld (hl),a
                pop de
                ld hl,(wr_cnt)
                or a
                sbc hl,de
                ld (wr_cnt),hl
                jr fwn_l

; 10g: DBG_ROOM (ir a la sala APIN). ScummDebugger::Cmd_Room de ScummVM: la sala del ego, stopAllSounds (el bucle principal) y startScene. Ademas, si los scripts
; de entrada no colocan al ego (EGOPOS), putActor(ego, ego.x, ego.y, sala), como el final de startScene con loadRoomWithEgo: adjustActorPos lo lleva a una caja
dbg_room:       ld bc,(VAR_EGO)
                call chk_actor          ; IX = ego
                ld a,(APIN)
                ld (ix+A_ROOM),a
                ld c,a
                call ovc_start
                ld a,(EGOPOS)
                or a
                ret nz
                ld bc,(VAR_EGO)
                call chk_actor
                ld l,(ix+A_X)
                ld h,(ix+A_X+1)
                ld (SC+0),hl
                ld l,(ix+A_Y)
                ld h,(ix+A_Y+1)
                ld (SC+2),hl
                ld a,(CURROOM)
                ld c,a
                ld hl,OVB_PUTACT
                jp call_ovb
