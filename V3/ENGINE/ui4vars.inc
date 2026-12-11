; ui4vars.inc - variables de la interfaz de Monkey (ui4.asm, overlay E; ui4g.asm, overlay G)
UEV             equ GW+98+120           ; variables (zona de la caminata / createBoxMatrix, que no corren a la vez que la interfaz)
ue_x            equ UEV                 ; palabra: x de pantalla (con signo) de la siguiente letra
ue_y            equ UEV+2               ; linea de pantalla del verbo (144-191)
ue_att          equ UEV+3               ; atributo de la tinta
ue_sh           equ UEV+4               ; x & 7
ue_col          equ UEV+5               ; columna del byte de la izquierda (-1 si la letra empieza a la izquierda de la pantalla)
ue_rows         equ UEV+6               ; lineas del verbo que se ven (<= 8)
ue_rb           equ UEV+7               ; palabra: HR_BM + 32 * linea del verbo
ue_n            equ UEV+9               ; bytes del nombre
ue_ne           equ UEV+10              ; rectangulos borrados en esta pasada (7: la lista se ha desbordado: todo lo que tenga texto se repinta)
ue_er           equ UEV+11              ; hasta 6 x (byte izquierdo, byte derecho, linea)
ue_k            equ UEV+29              ; la ranura que se mira
ue_sg           equ UEV+30              ; palabra: la firma
ue_w            equ UEV+32              ; palabra: la anchura del nombre
ue_chg          equ UEV+34              ; 7 bytes: un bit por ranura: hay que dibujarla
ue_rd           equ UIV+40              ; COMPLETA: 1 = un mensaje borro las franjas (tx_reset): hay que volver a ponerlas (og_cpltick)
ue_cam          equ UIV+41              ; COMPLETA: hv_cam y ue_yoff con los que se dibujaron las respuestas (si cambian se dibujan de nuevo)
ue_sd           equ UIV+49              ; COMPLETA: franjas (TXL) que son de las respuestas
ue_cl           equ UEV+41              ; 1: se dibuja una respuesta de dialogo (verbos 120-128): ue_char no dibuja letras a la izquierda de la x 16 (solo dentro de un dibujo)
