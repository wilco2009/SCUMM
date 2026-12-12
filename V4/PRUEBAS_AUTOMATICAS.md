# Pruebas de Monkey en EightyOne

Todo se lanza desde `SCUMM/V4`, despues de compilar (`compila_scumm.bat monkey`). Cada orden arranca (y cierra) su propio EightyOne; no toca el del usuario.

| Orden | Que hace |
|---|---|
| `python -I TOOLS/regresion.py` | Antes de una release: carga las partidas fijas, hace los gestos (raton abajo y arriba, menu) y las escenas de la boda y el vuelo, y compara con la referencia (~15 min) |
| `python -I TOOLS/regresion.py boda` | Un solo caso (`p1`-`p8`, `boda`, `vuelo`) |
| `python -I TOOLS/regresion.py --aceptar [caso]` | La salida de ahora pasa a ser la referencia (tras un cambio que se ha revisado) |
| `python -I TOOLS/regresion.py --partidas` | Renueva las partidas fijas con las ranuras 1-8 del emulador (despues hay que `--aceptar`) |
| `python -I TOOLS/estado.py --ranura 6` | Sala, camara, actores, verbos (con su nombre) y sprites de una partida |
| `python -I TOOLS/emu.py arrancar` / `orden "..."` / `salir` | Un emulador propio para probar a mano (`GCLICK x y`, `GMOVE x y`, `PEEK`, `SHOT`, `BREAK WR dir`, `SYMBOLS`...) |

Los fallos `TEXTO` y `ESTADO` son casi siempre un error; los `IMAGEN` hay que mirarlos en `emutest/regresion/informe.png` (referencia, ahora, diferencias).

La pagina principal del menu muestra la fecha, la hora y el commit de la compilacion (`V3/TOOLS/gen_build.py`): sirve para saber si un emulador o una tarjeta SD llevan la version vieja.

Los simbolos de la compilacion de produccion estan en `V3/ENGINE/test/prog_monkey/*.sym`.
