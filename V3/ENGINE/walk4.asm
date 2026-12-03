; =====================================================================
;  walk4.asm - caminata de v4 (Monkey Island; M3-3 de SCUMM/V4/PLAN_M3.md), en el overlay D (se incluye desde walk.asm con IF DEFINED V4).
;  Es la clase Actor base de ScummVM (actor.cpp, boxes.cpp) tal como la transcribe V3/TOOLS/vmgame3.py: calcMovementFactor con factores de 16.16,
;  actorWalkStep que multiplica el paso por la escala, walkActor, findPathTowards, setBox + setupActorScale y getScale / getScaleFromSlot.
;  Registro del actor (vm_core.asm, V4): A_DXF4 / A_DYF4 de 32 bits, A_SCX / A_SCY, y walkdata.cur en A_CURX / A_CURY.
;  Variables: GW+98 en adelante (la zona de las puertas de v3, que no existe en V4).
; =====================================================================
V4W             equ GW+98
FPA             equ V4W                 ; 16: las cuatro esquinas (x, y) de la caja 1 (ul, ur, lr, ll)
FPB             equ V4W+16              ; 16: las de la caja 2
FPP             equ V4W+32              ; 4: posicion del actor (x, y)
FPD             equ V4W+36              ; 4: destino final (x, y)   (FPA..FPD: 10 puntos contiguos, fp_tr los traspone)
FPT             equ V4W+40              ; 4: temporal de rot16
FPH             equ V4W+44              ; 1: los ejes estan traspuestos (caso horizontal)
FPFL            equ V4W+45              ; banderas de intercambio
FPEQ            equ V4W+46              ; 1: box2nr == box3nr
FPQ             equ V4W+47              ; palabra: pos
FPR             equ V4W+49              ; palabra: q
FPI             equ V4W+51
FPJ             equ V4W+52
FRES            equ V4W+53              ; 4: el punto que da findPathTowards
FOUND           equ V4W+57              ; 4: foundPath de walkActor
DFX             equ V4W+61              ; 4
DFY             equ V4W+65              ; 4
DIFX            equ V4W+69              ; palabra
DIFY            equ V4W+71              ; palabra
TMP4            equ V4W+73              ; 4
DSX             equ V4W+77              ; palabra: dist_x
DSY             equ V4W+79              ; palabra: dist_y
SLAY            equ V4W+81              ; palabra: scale_y
V4W_END         equ V4W+83

; ---------------------------------------------------------------- utilidades
; cmpw: (HL) con (DE), palabras con signo: carry si (HL) < (DE), Z si iguales. Destruye A, BC, DE, HL
cmpw:           ld c,(hl)
                inc hl
                ld b,(hl)
                ex de,hl
                ld e,(hl)
                inc hl
                ld d,(hl)
                ld h,b
                ld l,c
                jp sless16

; swapw: intercambia las palabras de (HL) y (DE)
swapw:          ld a,(de)
                ld c,(hl)
                ld (hl),a
                ld a,c
                ld (de),a
                inc hl
                inc de
                ld a,(de)
                ld c,(hl)
                ld (hl),a
                ld a,c
                ld (de),a
                ret

; cdiv2: DE:HL (32 bits con signo, TMP4 si hace falta) ... no hace falta: ver mul_div16
; mul_div16: HL = cdiv(HL * DE, BC) con las tres palabras con signo y el producto en 32 bits (el de C); BC != 0. Deja el cociente de 32 bits en NR
mul_div16:      push bc
                call sx32_n1
                ex de,hl
                call sx32_n2
                call mul32
                ld hl,(NR)
                ld (N1),hl
                ld hl,(NR+2)
                ld (N1+2),hl
                pop hl
                call sx32_n2
                call div32s
                ld hl,(NR)
                ret

; sat16: NR (32 bits con signo) -> HL = NR saturado a +-16000 (los puntos del juego caben de sobra; evita desbordar al sumar)
sat16:          ld hl,(NR+2)
                ld a,h
                or l
                jr nz,s16_1
                ld hl,(NR)
                bit 7,h
                ret z
                ld hl,16000
                ret
s16_1:          ld a,h
                and l
                inc a
                jr nz,s16_2
                ld hl,(NR)
                bit 7,h
                ret nz
s16_2:          ld a,(NR+3)
                rla
                ld hl,16000
                ret nc
                ld hl,-16000
                ret

; box_k: BC = caja -> A = indice de la caja (la n se lee como la n-1), carry si no hay cajas o la caja es $FF; fuera de rango: E_RANGE
box_k:          ld a,(NBOXES)
                or a
                jr z,bk_none
                ld a,b
                or a
                jp nz,err_range
                ld a,c
                cp $FF
                jr z,bk_none
                ld hl,NBOXES
                cp (hl)
                jr c,bk_ok
                jp nz,err_range
                dec a
bk_ok:          or a
                ret
bk_none:        scf
                ret

; set_box4: A = caja -> walkbox = caja (Actor::setBox) y setupActorScale: sin ignoreBoxes, escala = getScale(caja, x, y) en _scalex y _scaley
set_box4:       ld (ix+A_WBOX),a
                ld a,(ix+A_IGNB)
                or a
                ret nz
                ld c,(ix+A_WBOX)
                ld b,0
                call box_k
                ld hl,255               ; (sin caja: 255)
                jr c,sb_set
                ld e,a
                ld d,0
                ld hl,BXSC
                add hl,de
                add hl,de
                ld a,(hl)
                inc hl
                ld h,(hl)
                ld l,a
                bit 7,h                 ; bit 15: la escala sale de la ranura (resto + 1)
                jr z,sb_set
                res 7,h
                ld a,h
                or a
                jp nz,err_range
                ld a,l
                inc a
                ld c,a                  ; getScaleFromSlot (overlay E): C = ranura -> HL = escala
                ld hl,OVE_SLOTSC
                call call_ove
sb_set:         ld (ix+A_SCX),l
                ld (ix+A_SCY),l
                ret

; ---------------------------------------------------------------- Actor::actorWalkStep (version 4-6)
; walk_step: -> A = 1 si el actor sigue en el tramo, 0 si ha llegado
walk_step:      set 0,(ix+A_FLAGS)
                ld a,1
                call upd_dir
                ld (WSNF),hl
                ld e,(ix+A_FACING)
                ld d,(ix+A_FACING+1)
                or a
                sbc hl,de
                jr nz,ws_anim           ; _facing != nextFacing
                bit MF_IN_LEG,(ix+A_MOVING)
                jr nz,ws_noan
                ld a,(ix+A_WALK)
                cp (ix+A_FRAME)
                jr z,ws_noan
ws_anim:        ld hl,(WSNF)            ; startWalkAnim(1, nextFacing)
                call w_set_dir
                ld b,0
                ld c,(ix+A_WALK)
                call w_start_anim
ws_noan:        set MF_IN_LEG,(ix+A_MOVING)
                ld a,(ix+A_CBOX)        ; al entrar en la caja siguiente, el actor pasa a ella
                cp (ix+A_WBOX)
                jr z,ws_nb
                ld l,(ix+A_X)
                ld h,(ix+A_X+1)
                ld (BP),hl
                ld l,(ix+A_Y)
                ld h,(ix+A_Y+1)
                ld (BP+2),hl
                ld a,(ix+A_CBOX)
                call cxb_num
                or a
                jr z,ws_nb
                ld a,(ix+A_CBOX)
                call set_box4
ws_nb:          ld l,(ix+A_NEXTX)       ; dist_x = |next.x - cur.x|, dist_y
                ld h,(ix+A_NEXTX+1)
                ld e,(ix+A_CURX)
                ld d,(ix+A_CURX+1)
                call sdiff
                ld (DSX),hl
                ld l,(ix+A_NEXTY)
                ld h,(ix+A_NEXTY+1)
                ld e,(ix+A_CURY)
                ld d,(ix+A_CURY+1)
                call sdiff
                ld (DSY),hl
                ld l,(ix+A_X)           ; |x - cur.x| >= dist_x y |y - cur.y| >= dist_y: ha llegado
                ld h,(ix+A_X+1)
                ld e,(ix+A_CURX)
                ld d,(ix+A_CURX+1)
                call sdiff
                ld de,(DSX)
                or a
                sbc hl,de
                jr c,ws_mv
                ld l,(ix+A_Y)
                ld h,(ix+A_Y+1)
                ld e,(ix+A_CURY)
                ld d,(ix+A_CURY+1)
                call sdiff
                ld de,(DSY)
                or a
                sbc hl,de
                jr c,ws_mv
                res MF_IN_LEG,(ix+A_MOVING)
                xor a
                ret
ws_mv:          push ix                 ; x += (xDelta >> 8) * scalex, con la fraccion en xfrac; luego y
                pop iy
                ld a,(ix+A_SCX)
                ld c,A_DXF4
                call ws_axis
                inc iy
                inc iy
                ld a,(ix+A_SCY)
                ld c,A_DYF4
                call ws_axis
                ld l,(ix+A_X)           ; si se ha pasado del punto (mas de dist de cur), se queda en el punto siguiente
                ld h,(ix+A_X+1)
                ld e,(ix+A_CURX)
                ld d,(ix+A_CURX+1)
                call sdiff
                ld de,(DSX)
                or a
                sbc hl,de
                jr z,ws_cy
                jr c,ws_cy
                ld a,(ix+A_NEXTX)
                ld (ix+A_X),a
                ld a,(ix+A_NEXTX+1)
                ld (ix+A_X+1),a
ws_cy:          ld l,(ix+A_Y)
                ld h,(ix+A_Y+1)
                ld e,(ix+A_CURY)
                ld d,(ix+A_CURY+1)
                call sdiff
                ld de,(DSY)
                or a
                sbc hl,de
                jr z,ws_eq
                jr c,ws_eq
                ld a,(ix+A_NEXTY)
                ld (ix+A_Y),a
                ld a,(ix+A_NEXTY+1)
                ld (ix+A_Y+1),a
ws_eq:          ld l,(ix+A_X)
                ld h,(ix+A_X+1)
                ld e,(ix+A_NEXTX)
                ld d,(ix+A_NEXTX+1)
                or a
                sbc hl,de
                jr nz,ws_go
                ld l,(ix+A_Y)
                ld h,(ix+A_Y+1)
                ld e,(ix+A_NEXTY)
                ld d,(ix+A_NEXTY+1)
                or a
                sbc hl,de
                jr nz,ws_go
                res MF_IN_LEG,(ix+A_MOVING)
                xor a
                ret
ws_go:          ld a,1
                ret

; ws_axis: IY = IX (eje x) o IX + 2 (eje y), C = desplazamiento del delta de 32 bits en el registro, A = escala:
; tmp = pos * 65536 + frac + (delta >> 8) * escala (32 bits, como el int de C); pos = tmp >> 16 y frac = tmp & 0xFFFF
; (la fraccion esta en A_XFRAC / A_YFRAC = IY + A_XFRAC)
ws_axis:        push af
                push ix
                pop hl
                ld b,0
                add hl,bc               ; HL = delta de 32 bits
                inc hl                  ; (delta >> 8): los bytes 1-3 y la extension de signo
                ld a,(hl)
                ld (N1),a
                inc hl
                ld a,(hl)
                ld (N1+1),a
                inc hl
                ld a,(hl)
                ld (N1+2),a
                rla
                sbc a,a
                ld (N1+3),a
                pop af
                ld l,a
                ld h,0
                call sx32_n2            ; N2 = escala (sin signo)
                call mul32
                ld l,(iy+A_XFRAC)
                ld h,(iy+A_XFRAC+1)
                ld de,(NR)
                add hl,de
                ld (iy+A_XFRAC),l
                ld (iy+A_XFRAC+1),h
                ld de,(NR+2)
                ld l,(iy+A_X)
                ld h,(iy+A_X+1)
                adc hl,de               ; (el acarreo de la fraccion)
                ld (iy+A_X),l
                ld (iy+A_X+1),h
                ret

; ---------------------------------------------------------------- Actor::calcMovementFactor (version 4-6)
; cmf: el punto siguiente en (CMX, CMY) -> A = resultado de actorWalkStep (0 si ya esta alli)
cmf:            ld l,(ix+A_X)
                ld h,(ix+A_X+1)
                ld de,(CMX)
                or a
                sbc hl,de
                jr nz,cm_1
                ld l,(ix+A_Y)
                ld h,(ix+A_Y+1)
                ld de,(CMY)
                or a
                sbc hl,de
                jr nz,cm_1
                xor a
                ret
cm_1:           ld hl,(CMX)             ; diffX, diffY
                ld e,(ix+A_X)
                ld d,(ix+A_X+1)
                or a
                sbc hl,de
                ld (DIFX),hl
                ld hl,(CMY)
                ld e,(ix+A_Y)
                ld d,(ix+A_Y+1)
                or a
                sbc hl,de
                ld (DIFY),hl
                ld a,(ix+A_SPEEDY)      ; deltaYFactor = speedy << 16 (negativo si diffY < 0)
                ld l,a
                ld h,0
                ld (DFY+2),hl
                ld hl,0
                ld (DFY),hl
                ld hl,(DIFY)
                bit 7,h
                jr z,cm_2
                ld hl,DFY
                call neg32
cm_2:           ld hl,(DFY)             ; deltaXFactor = wrap32(deltaYFactor * diffX)
                ld (N1),hl
                ld hl,(DFY+2)
                ld (N1+2),hl
                ld hl,(DIFX)
                call sx32_n2
                call mul32
                ld hl,(NR)
                ld (DFX),hl
                ld hl,(NR+2)
                ld (DFX+2),hl
                ld hl,(DIFY)
                ld a,h
                or l
                jr z,cm_y0
                ld hl,(DFX)             ; si diffY != 0: deltaXFactor /= diffY
                ld (N1),hl
                ld hl,(DFX+2)
                ld (N1+2),hl
                ld hl,(DIFY)
                call sx32_n2
                call div32s
                ld hl,(NR)
                ld (DFX),hl
                ld hl,(NR+2)
                ld (DFX+2),hl
                jr cm_3
cm_y0:          ld hl,0                 ; si no, deltaYFactor = 0
                ld (DFY),hl
                ld (DFY+2),hl
cm_3:           ld hl,(DFX)             ; |deltaXFactor / 65536| > speedx ?
                ld (TMP4),hl
                ld hl,(DFX+2)
                ld (TMP4+2),hl
                bit 7,h
                jr z,cm_4
                ld hl,TMP4
                call neg32
cm_4:           ld hl,(TMP4+2)
                ld e,(ix+A_SPEEDX)
                ld d,0
                or a
                sbc hl,de
                jr c,cm_5
                jr z,cm_5
                ld a,(ix+A_SPEEDX)      ; deltaXFactor = speedx << 16 (con el signo de diffX); deltaYFactor = wrap32(dxf * diffY) / diffX
                ld l,a
                ld h,0
                ld (DFX+2),hl
                ld hl,0
                ld (DFX),hl
                ld hl,(DIFX)
                bit 7,h
                jr z,cm_6
                ld hl,DFX
                call neg32
cm_6:           ld hl,(DFX)
                ld (N1),hl
                ld hl,(DFX+2)
                ld (N1+2),hl
                ld hl,(DIFY)
                call sx32_n2
                call mul32
                ld hl,(NR)
                ld (DFY),hl
                ld hl,(NR+2)
                ld (DFY+2),hl
                ld hl,(DIFX)
                ld a,h
                or l
                jr z,cm_x0
                ld hl,(DFY)
                ld (N1),hl
                ld hl,(DFY+2)
                ld (N1+2),hl
                ld hl,(DIFX)
                call sx32_n2
                call div32s
                ld hl,(NR)
                ld (DFY),hl
                ld hl,(NR+2)
                ld (DFY+2),hl
                jr cm_5
cm_x0:          ld hl,0
                ld (DFX),hl
                ld (DFX+2),hl
cm_5:           xor a                   ; xfrac = yfrac = 0; cur = (x, y); next = (CMX, CMY); deltas
                ld (ix+A_XFRAC),a
                ld (ix+A_XFRAC+1),a
                ld (ix+A_YFRAC),a
                ld (ix+A_YFRAC+1),a
                ld l,(ix+A_X)
                ld h,(ix+A_X+1)
                ld (ix+A_CURX),l
                ld (ix+A_CURX+1),h
                ld l,(ix+A_Y)
                ld h,(ix+A_Y+1)
                ld (ix+A_CURY),l
                ld (ix+A_CURY+1),h
                ld hl,(CMX)
                ld (ix+A_NEXTX),l
                ld (ix+A_NEXTX+1),h
                ld hl,(CMY)
                ld (ix+A_NEXTY),l
                ld (ix+A_NEXTY+1),h
                ld hl,(DFX)
                ld (ix+A_DXF4),l
                ld (ix+A_DXF4+1),h
                ld hl,(DFX+2)
                ld (ix+A_DXF4+2),l
                ld (ix+A_DXF4+3),h
                ld hl,(DFY)
                ld (ix+A_DYF4),l
                ld (ix+A_DYF4+1),h
                ld hl,(DFY+2)
                ld (ix+A_DYF4+2),l
                ld (ix+A_DYF4+3),h
                ld hl,(DIFY)            ; targetFacing: |diffY| * 3 > |diffX| ? (deltaYFactor > 0 ? 180 : 0) : (deltaXFactor > 0 ? 90 : 270)
                call abs16
                ld d,h
                ld e,l
                add hl,hl
                add hl,de
                ex de,hl                ; DE = 3 * |diffY|
                ld hl,(DIFX)
                call abs16
                or a
                sbc hl,de               ; |diffX| - 3|diffY|
                jr nc,cm_h              ; |diffX| >= 3|diffY|: horizontal
                ld hl,DFY+3
                ld de,DFY
                call pos32              ; A = 1 si deltaYFactor > 0
                or a
                ld hl,180
                jr nz,cm_t
                ld hl,0
                jr cm_t
cm_h:           ld hl,DFX+3
                ld de,DFX
                call pos32
                or a
                ld hl,90
                jr nz,cm_t
                ld hl,270
cm_t:           ld (ix+A_TFACE),l
                ld (ix+A_TFACE+1),h
                jp walk_step

; ud_p4: A = desplazamiento de un valor de 32 bits en el registro del actor IX -> A = 1 si es > 0 con signo
ud_p4:          push ix
                pop hl
                ld c,a
                ld b,0
                add hl,bc
                ld d,h
                ld e,l
                inc hl
                inc hl
                inc hl
                jp pos32

; pos32: DE = valor de 32 bits, HL = DE + 3 -> A = 1 si es > 0 con signo
pos32:          ld a,(hl)
                rla
                jr c,p32_0
                ld a,(hl)
                dec hl
                or (hl)
                dec hl
                or (hl)
                ld l,a
                ld a,(de)
                or l
                ret z
                ld a,1
                ret
p32_0:          xor a
                ret

; ---------------------------------------------------------------- Actor::walkActor (version 4-6)
walk_actor:     ld a,(ix+A_MOVING)
                or a
                ret z
                bit MF_NEW_LEG,a
                jp nz,wa_new
                bit MF_IN_LEG,a
                jr z,wa_1
                call walk_step
                or a
                ret nz
wa_1:           bit MF_LAST_LEG,(ix+A_MOVING)
                jr z,wa_2
                ld (ix+A_MOVING),0      ; ha llegado
                ld a,(ix+A_DBOX)
                call set_box4
                ld b,0
                ld c,(ix+A_STAND)
                call w_start_anim
                ld l,(ix+A_DESTDIR)
                ld h,(ix+A_DESTDIR+1)
                ld a,(ix+A_TFACE)
                cp l
                jp nz,w_turn_to
                ld a,(ix+A_TFACE+1)
                cp h
                jp nz,w_turn_to
                ret
wa_2:           bit MF_TURN,(ix+A_MOVING)
                jr z,wa_4
                xor a
                call upd_dir
                ld a,(ix+A_FACING)
                cp l
                jp nz,w_set_dir
                ld a,(ix+A_FACING+1)
                cp h
                jp nz,w_set_dir
                ld (ix+A_MOVING),0
                ret
wa_4:           ld a,(ix+A_CBOX)
                call set_box4
                ld a,(ix+A_MOVING)
                and 2                   ; MF_IN_LEG
                ld (ix+A_MOVING),a
wa_new:         res MF_NEW_LEG,(ix+A_MOVING)
                ld hl,0                 ; foundPath = (0, 0)
                ld (FOUND),hl
                ld (FOUND+2),hl
wa_l:           ld a,(ix+A_WBOX)
                cp $FF
                jr nz,wa_5
                ld a,(ix+A_DBOX)
                call set_box4
                ld a,(ix+A_DBOX)
                ld (ix+A_CBOX),a
                jr wa_last
wa_5:           cp (ix+A_DBOX)
                jr z,wa_last
                ld b,a
                ld c,(ix+A_DBOX)
                call gnb
                jr nc,wa_6
                ld a,(ix+A_WBOX)        ; no hay camino: el destino es la caja en que esta
                ld (ix+A_DBOX),a
                set MF_LAST_LEG,(ix+A_MOVING)
                ret
wa_6:           ld (ix+A_CBOX),a
                call fpt                ; A = 0 (nada), 1 (punto en FRES), 2 (puede ir recto)
                cp 2
                jr z,wa_last
                cp 1
                jr nz,wa_c
                ld hl,(FRES)
                ld (FOUND),hl
                ld hl,(FRES+2)
                ld (FOUND+2),hl
wa_c:           ld hl,(FOUND)
                ld (CMX),hl
                ld hl,(FOUND+2)
                ld (CMY),hl
                call cmf
                or a
                ret nz
                ld a,(ix+A_CBOX)
                call set_box4
                jr wa_l
wa_last:        set MF_LAST_LEG,(ix+A_MOVING)
                ld l,(ix+A_DESTX)
                ld h,(ix+A_DESTX+1)
                ld (CMX),hl
                ld l,(ix+A_DESTY)
                ld h,(ix+A_DESTY+1)
                ld (CMY),hl
                jp cmf

; ---------------------------------------------------------------- Actor::findPathTowards (boxes.cpp)
; fpt: caja 1 = walkbox, caja 2 = curbox (siguiente), caja 3 = destbox del actor IX -> A = 0 (foundPath sigue igual), 1 (FRES = punto hacia el que andar),
; 2 (el actor puede ir recto al destino)
fpt:            ld c,(ix+A_WBOX)
                ld b,0
                call box_addr
                jp c,err_range
                ld de,FPA
                ld bc,16
                ldir
                ld c,(ix+A_CBOX)
                ld b,0
                call box_addr
                jp c,err_range
                ld de,FPB
                ld bc,16
                ldir
                ld l,(ix+A_X)
                ld h,(ix+A_X+1)
                ld (FPP),hl
                ld l,(ix+A_Y)
                ld h,(ix+A_Y+1)
                ld (FPP+2),hl
                ld l,(ix+A_DESTX)
                ld h,(ix+A_DESTX+1)
                ld (FPD),hl
                ld l,(ix+A_DESTY)
                ld h,(ix+A_DESTY+1)
                ld (FPD+2),hl
                ld a,(ix+A_CBOX)
                sub (ix+A_DBOX)
                ld a,1
                jr z,fp_e
                xor a
fp_e:           ld (FPEQ),a
                ld a,4
                ld (FPI),a
fp_i:           ld a,4
                ld (FPJ),a
fp_j:           xor a
                ld (FPH),a
                call fp_v
                or a
                ret nz
                call fp_tr              ; caso horizontal: ejes traspuestos
                ld a,1
                ld (FPH),a
                call fp_v
                push af
                call fp_tr
                pop af
                cp 1
                jr nz,fp_nr
                ld hl,(FRES)            ; el punto vuelve a (x, y)
                ld de,(FRES+2)
                ld (FRES),de
                ld (FRES+2),hl
fp_nr:          or a
                ret nz
                ld hl,FPA
                call rot16
                ld hl,FPJ
                dec (hl)
                jr nz,fp_j
                ld hl,FPB
                call rot16
                ld hl,FPI
                dec (hl)
                jr nz,fp_i
                xor a
                ret

; rot16: las cuatro esquinas de (HL) giran una: [c0, c1, c2, c3] -> [c1, c2, c3, c0]
rot16:          push hl
                ld de,FPT
                ld bc,4
                ldir
                pop de
                ld bc,12
                ldir
                ld hl,FPT
                ld bc,4
                ldir
                ret

; fp_tr: intercambia x e y de los diez puntos (FPA, FPB, FPP, FPD)
fp_tr:          ld hl,FPA
                ld b,10
ft_l:           ld e,(hl)
                inc hl
                ld d,(hl)
                inc hl
                ld c,(hl)
                inc hl
                ld a,(hl)
                dec hl
                dec hl
                dec hl
                ld (hl),c
                inc hl
                ld (hl),a
                inc hl
                ld (hl),e
                inc hl
                ld (hl),d
                inc hl
                djnz ft_l
                ret

; fp_v: el caso del borde vertical (las cuatro x iguales; los intervalos se comparan en y) -> A = 0 (no aplica o no se solapan), 1 (FRES), 2 (recto)
fp_v:           ld hl,FPA
                ld de,FPA+4
                call cmpw
                jp nz,fv_no
                ld hl,FPA
                ld de,FPB
                call cmpw
                jp nz,fv_no
                ld hl,FPA
                ld de,FPB+4
                call cmpw
                jp nz,fv_no
                xor a
                ld (FPFL),a
                ld hl,FPA+6             ; box1[0].y > box1[1].y: se intercambian
                ld de,FPA+2
                call cmpw
                jr nc,fv_1
                ld hl,FPA+2
                ld de,FPA+6
                call swapw
                ld hl,FPFL
                set 0,(hl)
fv_1:           ld hl,FPB+6
                ld de,FPB+2
                call cmpw
                jr nc,fv_2
                ld hl,FPB+2
                ld de,FPB+6
                call swapw
                ld hl,FPFL
                set 1,(hl)
fv_2:           ld hl,FPB+6             ; box1[0].y > box2[1].y
                ld de,FPA+2
                call cmpw
                jr c,fv_sep
                ld hl,FPA+6             ; box2[0].y > box1[1].y
                ld de,FPB+2
                call cmpw
                jr c,fv_sep
                ld hl,FPA+2             ; (box1[1].y == box2[0].y o box2[1].y == box1[0].y) y box1[0].y != box1[1].y y box2[0].y != box2[1].y
                ld de,FPB+2
                ld hl,FPA+6
                call cmpw
                jr z,fv_3
                ld hl,FPB+6
                ld de,FPA+2
                call cmpw
                jr nz,fv_ov
fv_3:           ld hl,FPA+2
                ld de,FPA+6
                call cmpw
                jr z,fv_ov
                ld hl,FPB+2
                ld de,FPB+6
                call cmpw
                jr z,fv_ov
fv_sep:         ld a,(FPFL)             ; sin solape: se deshacen los intercambios
                bit 0,a
                jr z,fv_4
                ld hl,FPA+2
                ld de,FPA+6
                call swapw
fv_4:           ld a,(FPFL)
                bit 1,a
                jr z,fv_no
                ld hl,FPB+2
                ld de,FPB+6
                call swapw
fv_no:          xor a
                ret
; hay solape: pos = y del actor; si caja 2 = caja 3, pos = y + t con t = cdiv((dest.y - y) * (box1[0].x - x), dest.x - x)
fv_ov:          ld hl,(FPP+2)
                ld (FPQ),hl
                ld a,(FPEQ)
                or a
                jr z,fv_q
                ld hl,(FPD)             ; diff_x
                ld de,(FPP)
                or a
                sbc hl,de
                ld (DIFX),hl
                ld a,h
                or l
                jr z,fv_q
                ld hl,(FPD+2)           ; diff_y
                ld de,(FPP+2)
                or a
                sbc hl,de
                ld (DIFY),hl
                ld hl,(FPA)             ; box_diff_x
                ld de,(FPP)
                or a
                sbc hl,de
                ex de,hl
                ld hl,(DIFY)
                ld bc,(DIFX)
                call mul_div16          ; NR = cdiv(diff_y * box_diff_x, diff_x)
                ld a,(FPH)              ; (la regla de t == 0 solo vale en el caso vertical)
                or a
                jr nz,fv_t
                ld hl,(NR)              ; t == 0 ?
                ld a,h
                or l
                ld hl,(NR+2)
                or h
                or l
                jr nz,fv_t
                ld hl,(FPA)             ; el signo del producto diff_y * box_diff_x frente al de diff_x
                ld de,(FPP)
                or a
                sbc hl,de
                ex de,hl                ; DE = box_diff_x
                ld hl,(DIFY)
                call prod_sign          ; A = 1 positivo, 2 negativo, 0 cero
                ld c,a
                ld hl,(DIFX)            ; (distinto de 0 aqui)
                ld a,2
                bit 7,h
                jr nz,fv_5
                ld a,1
fv_5:           cp c                    ; ambos positivos o ambos negativos: no se toca; si no t = -1
                jr z,fv_t
                ld hl,$FFFF
                ld (NR),hl
                ld (NR+2),hl
fv_t:           call sat16
                ld de,(FPP+2)
                add hl,de
                ld (FPQ),hl
fv_q:           ld hl,(FPQ)
                ld (FPR),hl
                ld hl,FPB+2             ; q = max(q, box2[0].y), min(q, box2[1].y), max(q, box1[0].y), min(q, box1[1].y)
                call clp_lo
                ld hl,FPB+6
                call clp_hi
                ld hl,FPA+2
                call clp_lo
                ld hl,FPA+6
                call clp_hi
                ld a,(FPEQ)
                or a
                jr z,fv_pt
                ld hl,FPQ
                ld de,FPR
                call cmpw
                jr nz,fv_pt
                ld a,2                  ; q == pos con caja 2 = caja 3: recto
                ret
fv_pt:          ld hl,(FPA)             ; punto (box1[0].x, q)
                ld (FRES),hl
                ld hl,(FPR)
                ld (FRES+2),hl
                ld a,1
                ret

clp_lo:         ld d,h
                ld e,l
                ld hl,FPR
                push de
                call cmpw               ; q < v ?
                pop hl
                ret nc
                ld de,FPR
                ld bc,2
                ldir
                ret
clp_hi:         push hl
                ld de,FPR
                call cmpw               ; v < q ?
                pop hl
                ret nc
                ld de,FPR
                ld bc,2
                ldir
                ret

; prod_sign: HL, DE (palabras con signo) -> A = signo de HL * DE: 0 si alguno es 0, 1 positivo, 2 negativo
prod_sign:      ld a,h
                or l
                ret z
                ld a,d
                or e
                ret z
                ld a,h
                xor d
                rla
                ld a,1
                ret nc
                inc a
                ret
