; aq_vars.inc - variables de los actores (fase 8; las usa ovd_act.asm, que las lee de scumm.sym). ACV (vm_input.asm) = bloque 7, detras de IN_END
; ---- memoria (bloque 7, tras IN_END; las pone a 0 scumm.asm: aq_init)
AL              equ ACV                 ; 13 x 2: (y, actor) ordenado por y
ACSIG           equ ACV+26              ; 13 x 6: firma (2), primer sprite, cuantos, marca (2)
ACCNT           equ ACV+104             ; 13 x 2: ultimo fotograma pedido, contador de poses
ACVV            equ ACV+130
aq_cam          equ ACVV+0              ; palabra: camara del hardware en pixeles (la de los sprites)
aq_n            equ ACVV+2              ; sprites usados hasta ahora
aq_cnt          equ ACVV+3
aq_id           equ ACVV+4
aq_stamp        equ ACVV+5              ; palabra
aq_ent          equ ACVV+7              ; palabra
aq_sg           equ ACVV+9              ; palabra
aq_n0           equ ACVV+11
aq_used         equ ACVV+12             ; sprites usados el fotograma anterior
aq_hold         equ ACVV+13             ; fotogramas que los actores siguen ocultos tras cambiar de sala
aq_cost         equ ACVV+14
aq_dir          equ ACVV+15
aq_anim         equ ACVV+16             ; palabra
aq_cpage        equ ACVV+18
aq_blob         equ ACVV+19             ; palabra
aq_x            equ ACVV+21             ; palabra: x de pantalla del origen del fotograma
aq_ry           equ ACVV+23             ; palabra: fila de la SALA de su primera linea
aq_cx           equ ACVV+25             ; palabra
aq_cy           equ ACVV+27
aq_nx           equ ACVV+28             ; palabra
aq_cp           equ ACVV+30             ; palabra
aq_fl           equ ACVV+62
aq_pos          equ ACVV+32
aq_fr           equ ACVV+33             ; palabra: el fotograma (direccion en la ventana)
aq_mk           equ ACVV+35             ; 1: se aplica la mascara de la sala
aq_mpg          equ ACVV+36
aq_mbl          equ ACVV+37             ; palabra
aq_s0           equ ACVV+39             ; primera tira de la sala (8 pixeles) de la ventana
aq_rh           equ ACVV+40             ; filas de la ventana (alto en celdas * 8)
aq_ns           equ ACVV+41             ; tiras decodificadas (ancho en celdas + 2)
aq_sh           equ ACVV+42             ; pixeles de desplazamiento (x & 7)
aq_ce           equ ACVV+43             ; 3 bytes: entrada de COSTDIR
aq_dp           equ ACVV+46             ; palabra: puntero de los tramos
aq_dd           equ ACVV+48             ; palabra: destino (tira k de MKBUF)
aq_dr           equ ACVV+50             ; palabra: fila (con signo) de la ventana por la que va el decodificador
aq_dv           equ ACVV+52             ; valor del tramo
aq_mt           equ ACVV+53             ; 8 bytes: la mascara de la celda
aq_k            equ ACVV+61             ; tira que se decodifica
aq_small        equ ACVV+63             ; 1: la sala usa los trajes a 3/4 (ROOMDIR +27)
MKBUF           equ ACVV+64             ; 8 tiras de 64 filas
AC_ACTOR_END    equ MKBUF+512
AC_MAXSPR       equ 63                  ; el sprite 63 es el cursor
AC_YMIN         equ HR_TOP              ; lineas de pantalla en las que se ve la sala: [16, 144)
AC_YMAX         equ HR_TOP+128          ; (10k-2: ya no se usa; el borde de abajo es hv_ymax, hr.asm)
; fase 8 (sprites extra): detras de MKBUF. ASEL: por actor de la lista (indice 0 = el de mas atras) lo que eligio aq_sel: fotograma (2), pagina del traje, sprites, modo (0 normales,
; 1 extra, 2 no se dibuja); las variables (AC2V, 16 B) las pone a 0 aq_init
AC2             equ MKBUF+512
ASEL            equ AC2                 ; 13 x 8: fotograma (2), blob (2), pagina, sprites, modo (+6), 1 libre
AC2V            equ AC2+104
aq_xn           equ AC2V+0              ; sprites extra usados este fotograma (= POKE 2131)
aq_xm           equ AC2V+1              ; 1: lo que se dibuja ahora va a los extra
aq_sp           equ AC2V+2              ; palabra: donde van la forma, la mascara y los colores del sprite que se escribe (los registros 2113, 2121 y 2105, o su entrada extra)
aq_sm           equ AC2V+4
aq_sc           equ AC2V+6
aq_tot          equ AC2V+8              ; sprites normales y extra repartidos en la pasada 1
aq_tx           equ AC2V+9
aq_li           equ AC2V+10             ; indice en la lista
aq_ovf          equ AC2V+11             ; 1: ya hubo un actor que no cabio en los normales: los que van mas atras van a los extra
aq_x32          equ AC2V+12             ; palabra (10d): aq_x + 32, una vez por actor (aq_draw)
aq_y32          equ AC2V+14             ; palabra (10d): aq_ry + HR_TOP + 32 - hv_ytop
AC2_END         equ AC2V+16
aq_ctab         equ AC2_END             ; palabra (10d): la tabla de celdas del traje del actor que se dibuja
aq_drc          equ AC2_END+2           ; (10d) 1: la celda va directa a los registros del sprite (sin mascara de la sala ni recorte)
aq_osx          equ AC2_END+3           ; (2026-12-08) mk_objs: la tira y la fila de AHORA del objeto cuya mascara se aplica (drawObject x,y lo mueve; la tabla del .GFX
aq_osy          equ AC2_END+4           ; tiene las del fichero: el bosque de la sala 58 coloca asi sus trozos, que estan todos en 0,0)
aq_al           equ AC2_END+5           ; V4: 2 B: el ultimo fotograma de guardia (12, 13, 17) que se vio del ego (traje 44) y del pirata (traje 87): 0, 1 (13) o 2 (17) (ovd_act.asm aq_alias)
AC3_END         equ AC2_END+7
                IF DEFINED V4
AC_XMAX         equ 15                  ; V4 (formato B): los extra j = 0-14 tienen su entrada en las paginas 0-14 de la hoja del bloque 0 (las celdas empiezan en la 16); con 63 normales son 78 ranuras
                ELSE
AC_XMAX         equ 32                  ; sprites extra como mucho: con 64 normales, 32 extra y 12 sprites de formato A cargados por linea, los pasos de la FPGA (2 + 64 + 32 + 6 * 12 = 170) caben en el limite de 174
                ENDIF
AQ_PT           equ $F500               ; 10n: 16 B (alineada a 256): el codigo de Chroma de cada codigo del blob con la paleta del actor que se dibuja (aq_ptab)
aq_pal          equ AQ_PT+16            ; 10n: 0 si la paleta del actor que se dibuja es la identidad (los colores van tal cual)
aq_ptr          equ aq_pal+1            ; V4 (formato B): el color transparente con paleta propia (aq_ptr4)
aq_xh           equ aq_pal+2            ; V4: palabra: la direccion del byte alto de x del sprite que se escribe (su nibble alto es el transparente)
aq_pat          equ aq_pal+6            ; V4: parches de fondo de la sala (ovd_patch.asm): 0 = sin leer, 1 = la sala no lleva, 2 = lleva (se borra al entrar en una sala)
aq_pk           equ aq_pal+7            ; V4: 3 B: la clave del actor que se mira (traje, fotograma, contador de la animacion; ovd_act.asm -> ovd_patch)
aq_pg           equ aq_pal+10           ; V4: 4 B: por grupo de parches, el ultimo aplicado + 1 (0 = ninguno)
aq_scl          equ aq_pal+4            ; V4: 2 B: escala (x, y) con la que se dibuja el actor (prepareDrawActorCostume: la de la ranura con la posicion actual)
aq_lim          equ aq_pal+14           ; V4: sprites normales que puede usar el actor repartido (aq_spl); los demas, 63
aq_spl          equ aq_pal+15           ; V4: 1: el primer actor de la pasada 2 se reparte entre normales (hasta aq_lim) y extra (sala 35: el trio de piratas, 47 sprites)
AC4_END         equ aq_pal+16
                IF AC3_END > AQ_PT
                defb LAS_VARIABLES_DE_LOS_ACTORES_PISAN_AQ_PT
                ENDIF
                IF AC4_END > ROOMPAL
                defb LAS_VARIABLES_DE_LOS_ACTORES_PISAN_LA_PALETA
                ENDIF
