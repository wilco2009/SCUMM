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


## M3-8: `InitCharset` de las fuentes 3 y 4 (2026-12-06; hay que copiar `DATA/FONT3.BIN` y `FONT4.BIN` a la SD: lo hace `compila_scumm.bat`; y volver a empaquetar `DATA.BIN` para el interruptor)

| # | Arreglo | Cuando | Como probarlo | Bien / mal |
|---|---------|--------|---------------|------------|
| 12 | Rotulos con la fuente original (904.LFL, serif de 15 px): "Meanwhile...", "Days pass...", "Hours later...", creditos | AHORA (la proteccion y los creditos salen al arrancar) / PARTIDA LARGA (cortinillas) | Arrancar Monkey: el texto de la pantalla de la proteccion y los creditos del titulo; mas adelante las cortinillas | Bien: letra serif grande sobre franja negra de 15 lineas. Mal: la fuente de 6 px de siempre (comprobar que `DATA/FONT4.BIN` esta en la SD y `charsets = 1`) o letras rotas |
| 13 | **Latencia**: la lectura de `FONT4.BIN` (4.368 B) y `FONT3.BIN` (2.019 B) y el dibujo pixel a pixel | AHORA | Cronometrar desde que sale el primer rotulo con la fuente nueva; repetir con `charsets = 0` (volver a empaquetar `DATA.BIN`) y comparar. La primera vez de cada fuente lee de la SD; pedir la misma otra vez no lee | Bien: el rotulo aparece en menos de ~0,5 s sin parar el sonido ni la animacion. Mal: pausa larga -> `charsets = 0` en `V4/games/monkey.cfg` y volver a empaquetar (sin tocar el programa) |
| 14 | Interruptor `charsets = 0` | AHORA | `V4/games/monkey.cfg` -> `[juego] charsets = 0`, `compila_scumm.bat monkey`, arrancar | Bien: todo el texto con la fuente de 6 px y no se lee ningun `FONT*.BIN`; igual que antes de esta mejora |
| 15 | Fuente 3 (boca abajo: sala 51, script local 207) | PARTIDA LARGA | Llegar a la sala 51 | Bien: el texto sale con la fuente de 8 px boca abajo (como el original). Mal: sale con la normal |
| 16 | El rotulo ancho se sale por la derecha (la fuente original mide mas de 256 px) | AHORA | Mirar "...let's have a quick history quiz." en la proteccion | Conocido: pierde la ultima palabra a la derecha con `charsets = 1`. Si molesta, `charsets = 0` |
| 17 | La cache pierde una pagina (la 41 es de la fuente): de 37 a 36 paginas de 6 KB | AHORA | Jugar un rato fijandose en tirones nuevos al cambiar de sala (mas lecturas de SD) | Bien: sin cambio apreciable |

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
| 12 | Rotulos de la intro con el scroll de la camara (el texto se movia/duplicaba) | AHORA, en la intro (sala 53 en adelante) | Jugar la intro hasta un rotulo con la camara en movimiento (con `charsets = 1` y con `0`) | El rotulo viaja con la imagen sin duplicarse ni borrarse; con el scroll solo se pinta la franja que entra (el scroll ya no va a tirones); al desaparecer el rotulo la sala queda limpia. Si queda un resto del texto: mirar el rectangulo `mm_x0..y1`. Si sale cortado por un lado: el margen de `mt_out` (4 bytes) |

Si el parche del 86 o del 16 no aparece: comprobar que `ROOM53.GFX` de la SD pesa 32.285 B (llevan la tabla) y que `COST086.*` es el nuevo (sin sprites en la animacion 26).


## Sin arreglo todavia (para que se sepa que se vera mal)
- Traje 59 (nubes de tormenta, sala 10): se deja sin dibujar (decision 2026-12-06). Traje 86: las posturas 2, 3 y 4 no se dibujan (decision 2026-12-06).
- `InitCharset` de la fuente 2 (dialogos, `902.LFL`): sigue con la fuente de 6 px (decision 2026-12-06). La 1 ya es la de la interfaz.
