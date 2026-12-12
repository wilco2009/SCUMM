# Monkey Island (SCUMM v4): pruebas pendientes en placa / emulador

Lista viva. Cada arreglo dice QUE cambia, COMO y CUANDO se puede probar (ahora = con una partida corta; larga = hace falta avanzar en el juego), y
que se vera si va bien / mal. Cuando el usuario prueba algo, se pasa a "Probado" con la fecha. Todo lo de abajo esta commiteado en `git -C SCUMM`
y pasado por el arnes de PC (Z80 contra modelo en Python); lo que falta es SOLO verlo en el interface o en EightyOne.

Estado de "commiteado" comprobado el 2026-12-06 contra `git log`: todas las etapas de M3-1 a M3-7 estan commiteadas (el PLAN_M3 decia "sin commit"
por error en los titulos; corregido).

## M3-8 (2026-12-06)

| # | Arreglo | Cuando | Como probarlo | Bien / mal |
|---|---------|--------|---------------|------------|
| 1 | Inventario: al perder un objeto en medio, los de detras suben y no queda hueco (`clearOwnerOf`, commit 47bb597) | AHORA | Coger 3 o mas objetos (p. ej. en la cocina del Scumm Bar), abrir el inventario, usar/dar/perder el del medio | Bien: la lista queda sin hueco. Mal: un hueco vacio o un objeto repetido/perdido |
| 2 | `VAR_FIXEDDISK` = 1 al arrancar: el juego no pide "inserte el disco N" (commit a250b74) | AHORA | Arrancar Monkey, pasar la intro y moverse entre salas (Scumm Bar, calle, tienda...) | Bien: nunca sale un mensaje pidiendo un disco. Mal: aparece ese texto y espera una tecla |
| 3 | Menu de la pelea de insultos (`verbOps` subcomando 20: el verbo toma su nombre de una cadena, commit a250b74) | PARTIDA LARGA | Pelear con un pirata (calle de Melee Island) y llegar al intercambio de insultos | Bien: aparece la lista de insultos/respuestas (una linea por verbo, texto completo hasta ~49 caracteres) y se elige con el raton/teclas. Mal: la pelea se cuelga, sale un error del interprete o las lineas salen vacias |
| 4 | `VAR_SCROLL_SCRIPT` (variable 27): el script de scroll de la sala 53 se ejecuta cada vez que se mueve la camara (setCameraAt y fin normal de moveCamera) | PARTIDA LARGA (o forzar la sala 53) | Entrar en la sala 53 (640 de ancho) y mover la camara andando de un lado a otro; salir de la sala | Bien: la sala se desplaza igual que antes y no se cuelga (el script de scroll pone las capas/objetos al ritmo de la camara; no se ha identificado el efecto visual exacto). Mal: se cuelga, objetos que no siguen a la camara o error del interprete. La prueba fuerte la hizo el arnes con los scripts reales de la sala 53 (mutacion detectada) |

Forzar una sala sin jugar: ayuda de depuracion de sala (`DBG_ROOM`, POKE de la direccion que da `scumm.sym` de la compilacion actual; la nota antigua de V3 era 34756).

## Probado

(vacio por ahora; mover aqui las filas con la fecha de la prueba)

## M3-8, H4: trajes grandes escalados (2026-12-06; hay que rehacer los trajes: `compila_scumm.bat` solo los rehace si falta `V4\preview_hr4\cost4`; ya estan regenerados 83, 107, 113 y 116)

| # | Traje | Escala | Cuando | Como probarlo | Bien / mal |
|---|-------|--------|--------|---------------|------------|
| 5 | 83: primer plano de Guybrush (cara y brazos) | 5/8 (110 -> 50 celdas) | PARTIDA LARGA | Llegar a la escena de `script-104` (Guybrush en primer plano arrastrandose) | Bien: se ve la cara y los brazos, mas pequenos. Mal: no sale nada, o sale desplazado/cortado |
| 6 | 107: catapulta con piratas | 3/4 (72 -> 44) | PARTIDA LARGA | Escena con actor 3 (`script-57`, `script-110`) | Bien: se ve la maquina entera; mal: invisible o sprites sueltos |
| 7 | 113: fuegos artificiales del final | 3/4 (70 -> 42) | PARTIDA LARGA (final del juego) | Ver los fuegos | Bien: se ve la explosion; mal: invisible |
| 8 | 116: calavera grande (KABOOM) | 1/2 (173 -> 51) | PARTIDA LARGA (o forzar la sala) | Ver la calavera con sombrero pirata | Bien: sale a mitad de tamano en su sitio. Mal: no sale, o descentrada |

Si alguno sale mal de posicion o tamano, se cambia la escala en `SCALE_COST` de `V4/TOOLS/costume4b.py` y se borran los `COSTnnn.*` de ese traje en `preview_hr4\cost4`.

## M3-8, H4: trajes 86 y 16 con parche de fondo (2026-12-06; `compila_scumm.bat monkey` rehace los parches de ROOM28/37/53 siempre; el traje 86 hay que regenerarlo: `costume4b.py --walk 2 --sin-resto --salida ..\preview_hr4\cost4 86`, ya hecho)

| # | Traje | Cuando | Como probarlo | Bien / mal |
|---|-------|--------|---------------|------------|
| 9 | 86: cuadro, agujero con Guybrush tumbado y Guybrush de pie (sala 53, `room-53-local-203`), repartidos por igual en el tiempo de la animacion | PARTIDA LARGA (o forzar la sala 53: `DBG_ROOM` = 53, luego `DBG_START` = 203, y llevar la camara a x ~ 280) | Ver la escena del retrato / agujero | Bien: primero el cuadro, luego el agujero con Guybrush tumbado y al final Guybrush de pie junto al marco, cada uno un tercio del tiempo. Mal: nada, recuadro en otro sitio o parpadeo; al salir y volver a entrar la sala sale limpia |
| 10 | 16: verja de la sala 37 | PENDIENTE (decision del usuario al llegar a ese punto) | - | Sin parche por ahora |
| 11 | 24 (piratas, sala 28) tras generalizar el parche | AHORA (si se llega a la sala 28) | Entrar en la sala 28 con los piratas | Igual que antes: cuerpos en el fondo, cabezas con sprites; el parche (716 B) sale igual |
| 12 | Restos de texto al hacer scroll con el raton (ui4m.asm: texto fijo en la sala, mm_ol; se borran sus columnas de la sala sin recortar, mm_rx0/mm_rx1, que incluyen la columna que el motor guarda en el bufer) | AHORA | Intro (creditos largos que se salen de la pantalla): mover el raton de lado a lado mientras cambian las frases | El texto se desplaza con el fondo y al volver la camara no entra ninguna letra de la frase anterior por el borde |

Si el parche del 86 o del 16 no aparece: comprobar que `ROOM53.GFX` de la SD pesa 32.285 B (llevan la tabla) y que `COST086.*` es el nuevo (sin sprites en la animacion 26).


## Inventario en filas de 7 lineas y flechas (2026-12-07; flechas probadas en placa, frase larga pendiente)

| # | Arreglo | Cuando | Como probarlo | Bien / mal |
|---|---------|--------|---------------|------------|
| 1 | El inventario (verbos 101-106, que el script pone en 152, 160 ... 192) se dibuja y se pulsa en 149, 156 ... 184: la sexta casilla (192) no cabia en las 192 lineas y, con 6 objetos, el script no saca las flechas (`vtop` en ui4g.asm, overlay G, OVG_VTOP) | Cuando salga una frase larga | Con 6 objetos (partida 1, sala 32) mirar la 6.a casilla; formar una frase larga ("Use ... with ...") que llegue a x=176 | Bien: se leen las 6 y la frase no estorba. Mal (el usuario cree que puede quedar feo): colas de g/j/p/q/y pisando la casilla siguiente o la frase pegada a la 1.a casilla. Alternativa del usuario si no vale: filas de 8 (5 visibles) y forzar las flechas para desplazar el inventario |
| 2 | Flechas del inventario (verbos 107/108, 3 filas con FE 01): FE como escape (cm_run), salto de linea al dibujar, la de abajo en 168-191, se pulsan 24 lineas; FAKESL movida a $9A70 (su SL_PAGE pisaba ui_dlg y los clics de la interfaz sumaban pan_px) | PROBADO en placa 2026-12-07 | Partida 2 (7 objetos) | Funcionan con el clic nada mas cargar |

## Mascaras de objetos movidos por drawObject (2026-12-08; probado en el arnes, falta placa/emulador)

| # | Arreglo | Cuando | Como probarlo | Bien / mal |
|---|---------|--------|---------------|------------|
| 1 | La mascara de un objeto se aplica en su posicion de ahora (OB_X, OB_Y del registro, como la imagen con hr_osync) y no en la del fichero (mk_objs, ovd_act.asm; solo V4). El bosque (sala 58, pseudosalas 204/211/212) esta hecho con trozos de 104x88 guardados todos en 0,0 que el script coloca con drawObject x,y: la mascara del trozo 27 caia sobre x 0-103 y tapaba la cabeza del ego si se dibujaba despues del 23 (al volver de otra pantalla del bosque) | AHORA | Partida 1 (sala 204): salir a la pantalla de la izquierda, volver y ponerse sobre el tocon | Bien: la cabeza del ego se ve. Mal: un cuadrado de plantas del fondo encima de la cabeza |
| 2 | OV_ZL (los objetos de drawObject, encima de todo) lleno: guardaba el objeto 0 en vez del nuevo (ldir dejaba C a 0; ov_zpush, txtlayer.asm) | AHORA | Lo mismo: el bosque llena la lista (24) | Bien: nada raro en el bosque. Mal: objetos que se pintan en mal orden |

## Sin arreglo todavia (para que se sepa que se vera mal)
- Traje 59 (nubes de tormenta, sala 10): se deja sin dibujar (decision 2026-12-06). Traje 86: las posturas 2, 3 y 4 no se dibujan (decision 2026-12-06).
- Textos con otra fuente (`InitCharset`: titulos, creditos, "Meanwhile..."): salen siempre con la fuente de 6 px. Decision pendiente.

## Textos de la capa al quitarse un objeto (2026-12-09; probado en el arnes, falta placa/emulador)

| # | Cambio | Estado | Partida | Que mirar |
|---|---|---|---|---|
| 1 | Sala 36 (cartel "IMPORTANT NOTICE"): el fondo blanco es un objeto y las letras, textos de la capa; al quitarse el objeto (EV_OBJSTATE, og_objst en el overlay G) se borran los textos que empiezan dentro de su rectangulo. evh_verb (lista UIEV) pasa al overlay G para dejar sitio en el residente | Sin probar en placa | Partida 1 con la carne condimentada, clic en los perros | Tras el cartel no queda ninguna letra sobre la casa. Los verbos del inventario y el resto de la interfaz siguen respondiendo |

## Ego invisible al andar en la sala 36 (2026-12-09; probado en el arnes, falta placa/emulador)

| # | Cambio | Estado | Partida | Que mirar |
|---|---|---|---|---|
| 1 | p1_out (ovd_act.asm, overlay F) recarga IX = el actor: tras aq_sel / aq_patch apuntaba a un registro de script y el ego andando se tomaba por fuera de la ventana de 256 px (no gastaba sprites ni se dibujaba) | Sin probar en placa | Partida 1 (carne condimentada), sala 36 | Andar hacia la puerta de la mansion: el ego se ve en todo el recorrido. Mirar tambien las salas 28, 35 y 29 (actores repartidos o fuera de la ventana) |

## Sala 53: vuelo del ego por el agujero (2026-12-09)
- Traje 86, fotograma 7 (actor 8, room-53-local-213): la animacion tiene 13 pasos y el conversor solo guardaba 2 (brazos abiertos y el vacio final). Ahora `ANIM_PICK` (costume3.py) conserva el paso 0 (brazos abiertos) y el 6 (subiendo hacia el agujero, 11 sprites), elegido por el usuario. COST086 regenerado con `costume4b.py ... 86`.
- Probar en la partida 8: tras los brazos abiertos debe verse la pose subiendo hacia el agujero hasta que el actor 8 se quita.
- Sin diagnosticar: el resto del ego de pie que queda sin borrar (el arnes no lo reproduce).

## Pelea de espadas, sala 49 ($31): cabeza del pirata (2026-12-09)
- Traje 87: la cabeza (fotogramas 22-29) persiste en los golpes (HEAD_ALIAS en costume3.py, aq_alias en ovd_act.asm); FORCE_FRAMES empaqueta los golpes de los trajes 44 y 87.
- Probado en emulador: la cabeza sale bien. Siguen perdiéndose algunos sprites por exceso en línea (se deja así). Pose fija/espada clavada: aparcado (copia en V4/backup-pelea-estatica/).

## Pelea de insultos: la réplica del pirata no salía (2026-12-09)
- Causa: en v4 el código de mensaje `FF 07 nn` lleva el número de cadena literal (ScummVM convertStringMessage solo hace readVar en v3 y v6+); el Z80 lo leía como variable y la réplica salía vacía. Corregido en ovb4c.asm (solo compilación V4).
- Probar en placa/emulador: partida 3 (justo antes de insultar al pirata): elige un insulto y debe salir el texto del pirata contestando.

## Dialogo de la pelea: flechas de las respuestas (2026-12-09)
- Las flechas 109/110 (mas de 6 respuestas) se pulsan ahora en todo su alto (24 lineas; antes solo las 8 de arriba).
- El texto de las respuestas ya no pasa de la x 16 al moverlo con el raton a la derecha: no pisa las flechas.
- Prueba: partida 3, mover el raton a la derecha sobre la lista (el texto no debe tocar las flechas) y pulsar las flechas por cualquier parte de ellas.
- Con 6 respuestas o menos (sin flechas, partida 9) el texto se desplaza entero por la izquierda, sin recorte (el recorte solo actua si hay flecha puesta).

## Pelea de espadas: cuatro brazos (2026-12-09)
- Los golpes 14, 15 y 16 solo definen los brazos; el tronco y las piernas se quedan como los dejo el ultimo 12 (guardia) o 17. Se empaquetaban solo sobre el reposo y salian mezclados. Ahora tambien tras el 17 (ego: ids 30-32; pirata: con cada cabeza, tabla aal_x de ovd_act.asm). El 13 no se mira (la pelea no lo usa).
- Prueba: partida 5, elegir la respuesta y mirar el cruce de espadas (ego 17 -> 15, pirata 17 -> 14): un solo cuerpo y dos brazos por personaje.
- Ojo: ovlf.asm (overlay F) queda justo en $1900 (limite del codigo antes de las tablas del escalado).


## Muelle (sala $53): el barco fantasma de LeChuck no se veia (2026-12-09)
- El script 202 lo encoge 1 por fotograma al alejarse (actorOps 17) y su fotograma (8 x 10 celdas) no cabe en el escalador (8 x 8 de origen, 30 de salida): el actor se quedaba sin dibujar. Decision del usuario: sin escalado. `ove_setsc` (ovle.asm) fuerza la escala 255 en el traje 97.
- Prueba: partida 6 (en el muelle) o ganar a la Maestra de la Espada y volver desde el mapa: el barco cruza el mar hacia la izquierda, a tamano fijo. Ojo: con el ego y el pirata la hoja pasa a 63 sprites y el barco va a los extra; si le faltan trozos, avisar.

## Jarra de grog: +25 % de tiempo antes de fundirse (2026-12-10)

El script 65 (la jarra llena de grog) empieza con `var232 = 500` y le resta 1/2/3/5 por vuelta segun la sala hasta fundirla; con la velocidad de la placa no daba tiempo a ir del tonel a la celda. `scumm4v3.py` (V3View.resource) cambia el 500 por 3000 al empaquetar. Prueba: partida 3, llenar la jarra en el tonel y llegar a la celda a fundir la cerradura; si aun falta tiempo, subir el 3000.

## Sala 37 ($25): la pose de Guybrush ensenando la nota no salia (2026-12-10)

Los scripts 60 y 61 (dialogos con el pirata) solo ponen el traje 68 (la nota) y su animacion si VAR_FIXEDDISK (variable 51) es distinto de 0. El arranque la pone a 1, pero las partidas guardadas con 0 (de antes de ponerla, o regrabadas desde ellas, como la 4) la traian a 0 y se saltaban la pose y el giro hacia el pirata. `ovc9.asm` (sll_done) la vuelve a poner a 1 al cargar (ScummVM la deja siempre a 1 en v4). Prueba: cargar la partida 4, primera opcion del dialogo ("The Governor's been KIDNAPPED!") y comprobar la pose de la nota tras "Take a look at this note they left." Ojo: puede cambiar otras partes de Monkey que comprobaban esa variable con una partida vieja.

## Sala 37 ($25): las puertas del loro (2026-12-10)
- Las puertas que se deslizan en el script 201 son actores del traje 16: verja (fotogramas 6 y 7), puerta blindada (8) y hojas de sierra (9 y 10), de 45-90 celdas cada una: no caben en los sprites (63 + 15), y se llevaban por delante a la puertecita del loro. **Decision del usuario**: pintadas en el fondo (`V4/TOOLS/gfx_patch.py`, 5 casos, `ROOM37.GFX` 28 -> 46 KB), sin deslizamiento: la puerta cerrada la primera mitad del tiempo del script y despues el fondo limpio de golpe (contadores 0-13 verja, 0-9 blindada, 0-7 sierra).
- La puertecita del loro (fotograma 11, actor 5, 16 celdas) sigue con sprites (`FORCE_FRAMES` en `costume3.py`): la abre el script 205 moviendola.
- Probar: partidas 10-14 y la secuencia del pirata (partida 2): la puertecita cerrada tapa al loro (partida 13) y se abre (14); las puertas aparecen y desaparecen de golpe. Si el tiempo de "cerrada" se queda corto o largo: umbrales en `CASES` de `gfx_patch.py`.

## Muelle (sala 83): el barco de Stan no salia (2026-12-10)
- El barco (traje 49, actor 9, fijo en (155, 63), fotogramas 6, 7 y 8) pide 54 celdas y, con Guybrush y Stan, el reparto de sprites lo dejaba fuera (es el actor de mas atras). Ahora va pintado en el fondo (`gfx_patch.py`, caso de la sala 83, paso 0 de cada fotograma, `ROOM83.GFX` 12 -> 15 KB): no se balancea.
- Probar: partida 1 (mapa, pinchar "village"): al llegar con Stan debe verse el barco en el mar; los fotogramas 7 y 8 salen mas adelante en la conversacion.

## Sala 19 ($13): tripulantes y respuesta de dos lineas (2026-12-10)
- Solo el hombre de la hamaca (actor 5, traje 70, fijo) va pintado en el fondo (`gfx_patch.py`, 9 parches, `ROOM19.GFX` 19 -> 22 KB): con los otros dos y Guybrush no cabia en los sprites y no salia. Los otros dos tripulantes (trajes 69 y 71) siguen con sprites: pintados en el fondo (2 colores por franja de 8 pixeles) salian mutilados en la prueba del usuario. Paso 0 de cada fotograma. Probar la partida 2 y las conversaciones.
- Respuestas de dialogo de dos lineas (`FE 08`, "verbo en la linea siguiente"): ui4.asm (overlay E) lo trata como el salto de linea y, sobre todo, el nombre del verbo se cortaba a 48 caracteres: ahora `UIBUF` esta en $97B0 con 96 bytes (antes $9A40 con 48; el hueco $97A0-$98EF estaba libre) y `VNSZ` = 100 (pozo de nombres, 8 x 100 B al final del hueco del blob). Probar la partida 3 y las peleas de insultos. No se ha probado con Indy3 / Loom (comparten vm_core.asm).
- Hombre de la hamaca: los pixeles del actor pesan x6 al elegir los 2 colores de cada franja de 8 pixeles (`wactor` en `gfx_patch.py`, `row_spec_w`): conserva mejor la cara y la ropa. Los brazos y el zapato son marrones como la cubierta y siguen sin distinguirse del fondo.
- Hombre de la hamaca, 2da vuelta (el peso x6 no cambiaba nada visible: con 3 colores en una franja el fondo solo admite 2): la cabeza y el pecho (6-7 celdas sobre CUT_Y = -26, `costume4b.py`) vuelven a ser sprites a 16 colores, el resto va al fondo (el caso ya no es `hide`). Traje 70 regenerado. Probar la partida 2: pelo negro y contorno de la cabeza completos.
- Papel del mapa (sala 84, partida 1): faltaban 5 lineas arriba ("Pre-heat pot...", "Add the following...", "Cinnamon", "Mint", "Skull"): la capa de texto tiene 23 ranuras de 16 caracteres y el papel necesita ~40; las que sobraban se pisaban. Ahora (`ovd_tmake` en ovld.asm, OVD_TMAKE) si un print no cabe se pintan en el .GFX de la sala las lineas de arriba (como ya se hacia con las cajas) y se liberan sus ranuras. Probar: el papel completo; los parentesis de "(pressed)" no salen (la fuente de 6 px no los tiene). Vigilar: menus/listas con la capa llena (partidas guardadas, dialogos), por si algun texto que antes desaparecia se queda pintado en la sala hasta recargarla.
- Paginas de mensaje largas: PGBUF pasa de 96 a 160 caracteres (V4: $982C, PG_MAX en vm_core.asm; ui4m, ovb4c). Antes se cortaban 36 paginas (V4/AUDITORIA_TEXTOS.md). Probado en el arnes con la de 100 (diario del capitan, script 145: acaba en "success."). Sin probar: las de 4-5 lineas (hasta 148: diario del 3 de abril, carteles, LeChuck/Stan) por si bajan del borde de la pantalla, y la respuesta de dialogo de 110 bytes de la sala 35 (sigue cortada a 96: el pool de nombres de verbo no admite mas).

## Cañon de la sala 19 (2026-12-10)
- Partida 1, usar el pot con el cañon: el ego (traje 83) ahora se dibuja volando sobre el mar (sala 87; escala forzada a 255 como el 97, ya reducido 5/8 al compilar) y tras la tarjeta "Part Three" aparece en la isla (sala 20) con la cabeza clavada (traje 72, fotograma 6: faltaba en el empaquetado, ahora en FORCE_FRAMES). Probado solo en el arnes; falta placa/emulador. Si se regeneran los trajes: borrar V4/preview_hr4/cost4 o COST072.* .
- (2026-12-10) Canon probado en el emulador (EightyOne2, modo interactivo del driver, clics reales): el ego se ve volando sobre el mar y despues con la cabeza clavada en la isla. Secuencia: partida 1 (canon) -> Use cuerda gigante con el canon (una vez) -> Use polvora con "cannon nozzle" (la boca) -> Use pot. Pendiente solo la placa.

## Hover del inventario y agua de la sala 15 (2026-12-11; compilado, sin probar)
- Hover = clic en el inventario: `og_mousey` (ui4g.asm, overlay G, OVG_MOUSEY) pone VAR_MOUSE_Y en la fila de 8 lineas del script 23 que corresponde a la fila de 7 lineas dibujada. Prueba: "Use", pasar el raton por las 6 filas y hacer clic; el nombre del hover tiene que ser el seleccionado.
- Sala 15 (presa, partida 3 "rio"): el script local 202 dibujaba sin parar los fotogramas del agua (objetos 204-231) y ralentizaba el juego; `og_skipdraw` (OVG_SKIPDRAW, llamado desde `b_drawObject`) hace que no se dibujen: imagen fija. Prueba: cargar la partida 3 y comprobar velocidad y que el agua no se mueve.
- Depuracion por PEEK (2026-12-11, probado en el emulador): `DBG_VERB` / `DBG_VLEN` (scumm.asm, `og_dbgv` en ui4g.asm) dejan el nombre convertido de un verbo en UIBUF (100 = la frase, 101-106 = el inventario); los mensajes estan en MSGBUF hasta MSGEND. Ayudante: `emutest/gtext.py` (sent / verb / inv / msg); las direcciones salen de scumm.sym.
- Prismaticos (partida 4, sala 11; 2026-12-11, probado en el emulador): el ego usa el traje 100 con las poses 4 y 6 pedidas por variable y no estaban empaquetadas; `costume3.FORCE_FRAMES[100]` (hay que regenerar COST100: borrar `preview_hr4/cost4/COST100.*` y `costume4b.py --walk 2 --sin-resto --salida ..\preview_hr4\cost4 100`, ya hecho). El ego se ve durante toda la secuencia.
- Mapa (sala 6, partida 3; 2026-12-11, probado en el emulador): la x del clic con el cursor en y >= 144 no sumaba la ventana movil (ui3.asm in_conv, V4) aunque la disposicion COMPLETA no tiene interfaz abajo: la salida de la derecha (x >= 280) era inalcanzable. Ahora suma si hv_lay != 0. Para hacer sitio (el residente acaba justo en $8000) se quitaron 4 bytes de `ld de,-HR_TOP / add hl,de` cuando HR_TOP = 0.
- Bastoncillo en la oreja del mono (sala 69, script 91; 2026-12-11, probado en el emulador forzando DBG_ROOM = 69 y DBG_START = 91): el script pone el traje 78 al ego con el actor en variable y `scan_frames` (costume3.py) no asocia ese traje al ego, asi que sus poses 6-11 no se empaquetaban; `FORCE_FRAMES[78]`. Mismo origen que los prismaticos (traje 100): puede haber mas trajes del ego con poses sin empaquetar (el analisis solo sigue actorOps con actor literal). COST078 pasa de 880 B a 7401 B (fondos 6579 B).
- Trajes del ego (2026-12-11): `scan_frames` (costume3.py) ahora SUMA el traje que un script pone al ego con el actor en variable (`actorOps` con `('v', EGO_VAR)`) a los traje+fotogramas de sus `animateActor` siguientes en ese mismo script (aditivo: no quita nada de lo anterior). Trajes con fotogramas nuevos: 35, 40, 43, 46, 47, 60, 67, 72, 78, 92, 99, 100, 101, 102, 103 (+25 KB en total en la SD). Hay que rehacer `V4\preview_hr4\cost4` (se regenera solo si falta la carpeta) y recompilar. Probado: escena del bastoncillo (sala 69) y carga de la partida 4; falta jugar las demas escenas de esos trajes.
- Cabeza del navegante (partida 2, laberinto sala 39; 2026-12-11, probado en el emulador): el ego (traje 92) mira hacia el camino con el fotograma 13 + direccion (variable 273, valores 0-4; script 109), por variable, asi que no se empaquetaba; `FORCE_FRAMES[92] = (13..17)`. Con la partida 2 y "Use head of the navigator" el ego saca la cabeza (poses 15 y 10) y vuelve al traje 1. Falta ver los 5 sentidos del laberinto (solo salio uno; las poses 13-17 estan todas en COST092).
- Conversacion con los piratas del barco de LeChuck (partida 3, sala 77; 2026-12-11, probado en el emulador): la pantalla se iba a blanco porque verbOps "new" del dialogo (verbos 120-128) no encontraba ranura libre (NVERB = 52: los ~51 verbos de la interfaz guardados con saveRestoreVerbs + los 9 nuevos; ScummVM tiene 100) -> E_RANGE -> el juego caia a la ROM. Ahora los verbos con saveid <> 0 viven en un almacen aparte, la pagina fisica OVV_PAGE = 52 (NVS = 60 registros; `ovd_verbs.asm`, overlay D, entradas OVD_VSFIND..OVD_VSFLOAD); VERBS solo lleva los activos. saveRestoreVerbs (ovb4b.asm, V4) guardar = pasa el registro al almacen y libera la ranura; restaurar = el activo con ese id se borra y el guardado vuelve a SU ranura (o a la primera libre); borrar = libera el registro. Partidas: campo nuevo T_VST (SLV 3; el u16 = cuantos registros, cada uno son dos campos, el registro y su nombre, por `OVC_SFSAVE/OVC_SFLOAD`); las anteriores (SLV 1-2) llevan los guardados dentro de VERBS y `vs_mig` los pasa al almacen al cargar. El almacen se vacia la primera vez que se usa tras arrancar o reiniciar (`VSOK` = VMV+47, lo pone a 0 vm_init). La cache de datos pierde una pagina (DP_NSKIP 11, DP_NIDX 36). Prueba hecha: cargar la partida 3 (formato antiguo), pincho el barco, aparece el dialogo, guardar en la ranura 31 y volver a cargarla, elegir "I think I'll be running along" y vuelve la interfaz. Pendiente: los dialogos de otras salas (73 vestuario, laberinto...) y la bateria completa; el montaje de Indy3 ya no ensamblaba antes de este cambio (txtlayer.asm:328 usa OVD_TMAKE) y las ramas V3 de ovb4b/ovc9 no se han probado.

## Respuestas de dialogo en salas de 200 lineas (2026-12-11)
- Sala 86 (cabeza del navegante, "Talk to head of navigator" de la partida 1): ahora se ven las 4 respuestas (antes la COMPLETA no dibujaba verbos). Probado en el emulador: se ven, el clic elige la fila que se ve, al acabar la sala queda limpia y la 70 recupera sus verbos; el dialogo de la sala 77 (CLASICA) sigue igual. Falta probarlo en la placa. No se conoce ningun otro dialogo en salas de 200 lineas (la 73 y el laberinto se citaron sin comprobarlo; el laberinto es de 144 lineas); solo habria que probar uno si aparece.
- Implementacion: ui4g.asm (OVG_VLINE, UEWANT, UEERASE, UESTRIP, UEALL, CPLTICK). En la COMPLETA las respuestas van ancladas abajo (ue_yoff = 8 - MAINTOP, que in_conv suma a la y del cursor en lugar de hv_ytop) y llevan franjas TXL (16 como mucho).


## Rata de la bodega (sala 74), menu de cargar (2026-12-12)
- Partida 4 ("rata"): usar el jug o'grog en el plato: la rata debe acabar tumbada del todo. En el emulador solo se ha forzado la pose (no se llego a lanzar la accion).
- Menu de cargar: debe salir el nombre de la partida (antes "*", solo en EightyOne: trampa de cinta; lo vigila V3/TOOLS/chk_traps.py).
- Abrir el menu a mitad de un scroll: el recuadro debe salir entero (probado en el emulador forzando el scroll fino).

## Boda de la sala 45, los monos (2026-12-12)
- [ ] Partida 5, "partida3": al caer el vestido se ven los dos monos (fijos en el fondo, justo detras del vestido) mientras hablan y desaparecen cuando se marchan.

## El vuelo sobre la isla tras el golpe de LeChuck (2026-12-12)
- [ ] Partida 6, "Take THIS, you vaporous voodoo vermin!": en la vista de la isla vuelan Guybrush y el frasco, y despues LeChuck.

## Frases como "A" tras cargar (2026-12-12)
- [ ] Cargar la partida 6 y la 5: las respuestas del dialogo salen enteras. Pelea de insultos (nombres en el pozo): las frases se ven bien.

## Frases sobre la imagen en salas de 200 lineas (2026-12-12)
- [ ] Partida 7, "final" (creditos, sala 89): las respuestas salen sobre recuadro negro y siguen enteras al pasar el raton por encima.
- [ ] Partida 2 (cabeza del navegante, sala 86): las respuestas, igual.
