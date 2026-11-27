# Estudio G1: salas de más de 128 líneas y pantalla completa (fila 10k-2, 2026-11-26)

Solo estudio: **no se ha cambiado nada del Z80 para esto**. Referencia: ScummVM (`gfx.cpp initScreens`, `script_v5.cpp o5_roomOps` caso 3).
Cifras de las salas sacadas de los `.LFL` ingleses con `scumm3res.py` (alto de la sala, `initScreens` de los scripts y filas vacías).

## 1. Qué pide ScummVM

`roomOps 3` = `initScreens(b, h)`:

- pantalla principal (la sala) desde la línea `b` con `h - b` líneas;
- zona de texto (mensajes): líneas `0` a `b`;
- zona de verbos: de `h` a 200. **Con `h = 200` no hay verbos ni inventario.**

Indy3 usa `initScreens(16, 144)` en el juego normal (es lo único que hacemos hoy) y, en las salas de abajo, otras disposiciones
que pone el script de entrada y quita el de salida (todas vuelven a `16, 144`).

## 2. Qué salas lo necesitan

| Disposición | Salas (alto) | Qué son |
|---|---|---|
| `0, 200`: sala a pantalla completa, sin mensajes aparte ni verbos | 64, 74, 69, 75, 90, 67, 68, 8, 45, 94 (todas de 200 líneas y 320 de ancho) | **64** = BOOK OF MAPS (el mapa de las catacumbas; script 126, "Open" en el libro de las estanterías de la biblioteca); **74** = el manual del avión (script 90: "1. Turn on APU (switch L)..."); **69, 75, 90** = páginas del **diario del Grial** ("Look" en el diario; la página depende de la variable 22): "If ye would enter, follow the second...", "From a manuscript of Abbess Hildegard...", "This configuration is labelled correct..."; **67, 68** = mapas de los viajes; **8** = fin de partida; **45** = escena del diario en Berlín (9 objetos); **94** = escena final |
| `8, 200`: sala de 192 líneas desde la 8 | 12, 78, 80, 84, 85, 92 (192 líneas) | primeros planos y escenas (78 = el cofre, 84/85 = sala 83, 92 = el despacho de la prueba de protección) |
| `16, 200`: mensajes arriba y 184 de sala, sin verbos | 41, 43, 44, 47, 60, 66 (960 x 184), 70 (320 x 184), 20, 28, 32 (184; las pone el script 25) | persecuciones y escenas de acción con actores y scroll |
| `16, 192` | 37 (176) | la cabina del avión (botones y palancas: se juega) |
| `32, 168` | 79 (1280 x 136) | la introducción (tren) |

Filas vacías (un solo color) arriba / abajo en las de 200 líneas: diario 69/75/90: 12 / 10; mapa 64: 2 / 5; manual 74: 2 / 1;
fin 8: 97 / 11; 94: 0 / 30; 45, 67, 68: 0 / 0. **En las páginas del diario se podrían quitar 8 líneas sin perder nada; en el
mapa y el manual se pierde el marco (3-6 líneas); en 45, 67 y 68, dibujo.**

Además todas tienen **320 de ancho**: en el ZX81 se ven 256 y el resto con la ventana móvil (el cursor en el borde). Eso es el
G13 (320 píxeles) y no se arregla con el G1; ver la opción C.

## 3. Qué hace hoy el Z80

- `roomOps 3` (`ovc1.asm ro_3`) solo guarda `MAINTOP` / `MAINH`, que usa `vm_input.asm` para la y del ratón. **La pantalla no cambia.**
- Disposición fija D3 (`hr.asm`): 16 líneas de mensajes (filas 0-1), 128 de sala (`HR_TOP` = 16, constante) y 48 de interfaz.
- Sala de más de 128 líneas: se ven las líneas `[hv_ytop, hv_ytop + 128)` con `hv_ytop = 16` si tiene 144 o más
  (`hpa_y`). **En las de 200 se pierden 72 líneas (36 %): las 16 de arriba y las 56 de abajo**; en las de 184, 56.
- Los textos y cajas (`txtlayer.asm`) se recortan a las líneas 16-143 de la pantalla; lo que va en `y >= 144` se manda a la
  zona de los verbos (lo del marcador del boxeo, 10g-3), que en estas salas **no existe** en ScummVM: un texto del diario por
  debajo de la línea 144 acabaría entre los verbos.
- La interfaz (verbos e inventario) se sigue dibujando aunque ScummVM la quite.
- Sprites (`ovd_act.asm`): se recortan a `[16, 144)`.

Lo que no limita: el `.GFX` (`lfl3hr.py`, versión 2) ya trae el alto entero; el bitmap y los atributos de la pantalla (`HR_BM`,
`HR_ATT`) ya tienen 192 líneas; el búfer de entrada del scroll (`HR_RBM` / `HR_LBM`) es de un byte por línea de pantalla (192).

## 4. Opciones

Las cifras de bytes son **estimaciones** (contando los sitios que hay que tocar), no ensamblados.

### A. Disposición por sala en las 192 líneas (recomendada)

Al ejecutar `initScreens(b, h)` el Z80 elige una de estas disposiciones:

| ScummVM | En el ZX81 (192 líneas) | Lo que se pierde |
|---|---|---|
| `16, 144` | como hoy: 16 + 128 + 48 de interfaz | nada |
| `16, 192` (176) | 16 de mensajes + 176 de sala | nada |
| `8, 200` (192) | 192 de sala; los mensajes, encima de la sala (capa de texto) | nada |
| `0, 200` (200) | 192 de sala; mensajes encima; **ventana de 192 de las 200** | 8 líneas a la vez: se ven con el cursor en el borde de arriba o de abajo (la ventana baja o sube 8 líneas y se redibuja: son salas casi quietas) |
| `16, 200` (184) | 16 de mensajes + 176 de sala, ventana de 176 de las 184 | 8 líneas, que se ven igual que arriba (o se aceptan perdidas: en 41-66 las 4 de abajo son vacías) |
| `32, 168` (136) | 16 de mensajes + 136 de sala + 40 de interfaz | nada (la introducción no tiene verbos) |

Qué hay que tocar:

- `hr.asm`: `HR_TOP` y el alto visible pasan de constantes a variables (`hv_top`, `hv_hh` ya existe); `hv_ytop` sale de la
  disposición y no de "144 o más"; `HR_COLBUF` pasa de 128 + 128 a 192 + 192 bytes (hay que moverlo: no cabe en `$BF00`); la
  máscara de filas del scroll horizontal (POKE 2091-2093) según la disposición; mover la ventana 8 líneas (redibujo entero).
- `ui3.asm`: no dibujar la interfaz cuando `h = 200`; el clic y el cursor (`in_conv`, `y >= 144`) con el alto de la disposición.
- `txtlayer.asm`: recorte de textos y cajas con las variables; la regla "y >= 144 va a los verbos" solo si hay verbos; mensajes encima de la sala cuando `b < 16`.
- `ovd_act.asm` (overlay D): recorte de los sprites y la rejilla de máscaras con el alto de la ventana.
- `ovc1.asm ro_3` (overlay C): elegir la disposición y redibujar.
- Modelo y arnés: `check_hr` / `check_spr` / `render_screen` con la disposición; `screen_to_scumm` del modelo.

Coste estimado:

| | Bytes |
|---|---|
| Residente (`hr`, `ui3`, `txtlayer`) | **+300 a +400** (hoy quedan 188: hay que sacar sitio, ver 5) |
| Overlay C (`ro_3`, disposición, redibujo) | +100 a +150 (quedan ~2.560) |
| Overlay D (sprites) | +40 a +60 (quedan ~250) |
| SD | 0 (el `.GFX` no cambia) |
| Rendimiento | componer una columna con 192 líneas cuesta un 50 % más que con 128: en las persecuciones de 960 de ancho (41-66) el relleno del búfer del scroll y la recomposición de objetos tardan 1,5 veces; en las salas normales, igual que hoy |
| FPGA | nada |

Riesgo: toca casi todo lo gráfico del residente. Pide repasar `check_hr`, `check_spr` y los escenarios de 20, 28, 41-47.

### B. Como A, pero las 200 líneas enteras con el scroll vertical por hardware

En vez de redibujar la ventana, el fino vertical de la FPGA (`$3FEF` registro 8, región de filas 10/11, órdenes 3/4; fases 1b y 3 de
`claude/planning/scroll_hardware.md`, probadas en la placa) mueve la pantalla hasta 8 líneas y la fila 25 trae las de abajo.

- Ventaja: el cambio de ventana es suave y sin redibujo; en las persecuciones (`16, 200`) se podría seguir al actor en vertical.
- Pegas: el "búfer de abajo del scroll vertical" lo usa hoy `hr.asm` para `HR_DIRTY` y `HR_RECTS` (160 B): hay que moverlos;
  el atributo sigue a su fila de origen (bien en HiRes modo 0, según la fase 1b), pero falta comprobarlo en la placa con los sprites.
- Coste: lo de A **+80 a +120 B** de residente (fino, región, rellenar la fila 25) y mover 160 B de búferes. SD 0. FPGA 0 (ya está).

### C. Un modo aparte para los primeros planos

Para las salas `0, 200` sin actores (64, 74, 67, 68, 8, 94 y las páginas 69/75/90, que tienen objetos pero no actores): el
conversor prepara una imagen de pantalla completa **escalada a 256 x 192** (320 -> 256 en x, 200 -> 192 en y) y el Z80 la vuelca
entera; los `print` de la sala se dibujan encima con la x por 4/5.

- Ventaja: se ve **todo el libro a la vez** (también lo que hoy queda fuera por la derecha), que es lo que pide el usuario.
- Pegas: escalar texto de 8 píxeles a 6,4 lo emborrona (la letra del diario se puede leer peor que con la ventana móvil); los
  objetos (45, 69, 75, 90) habría que escalarlos también; clics y cajas con la x por 5/4; no vale para las salas con actores.
- Coste: Z80 +150 a +250 B (en el overlay C: volcar la imagen, escala de coordenadas) + ~60 B de residente (clic); SD: 12 KB por
  sala (6 KB de bitmap + 6 KB de atributos) x 10 salas = **~120 KB**; rendimiento: un volcado de 12 KB al entrar (~3 fotogramas).

Se puede combinar: A para todas y C solo para el mapa y el manual (64, 74), si en la placa la ventana móvil resulta incómoda.

## 5. De dónde sacar el sitio en el residente

Hoy el residente acaba en `$7F44` (188 B libres). Los bloques 4 y 7 están llenos (bloque 7 hasta `$F4FA`; el hueco que quedaba
de `$F086` lo ocupan ya `GW`, la entrada y los actores).

1. **Pasar al overlay C lo que solo corre al cambiar de sala** (C tiene ~2.560 B libres): la preparación de la sala en `hr.asm`
   (`gf_load_room`, `hpa_*`, `glr_*`, la paleta), que son unos 400-600 B, y el `ro_3` nuevo. Hay que comprobar desde dónde se
   llama cada trozo (`gf_load_room` entra por `ev_handler` y desde `save.asm`): por la regla de no cambiar la página de un
   overlay mientras se ejecuta, lo que se mueva a C no puede llamarse desde C con `call_ovc` ni llamar a B o D sin el trampolín.
2. **Datos en el residente**: `MSGBUF` (320 B, `vm_core.asm`) y `dp_clr` (256 B, `dp_cache.inc`) son búferes, no código; si se
   encuentra sitio en otra página (la de `CLS_PG` tiene hueco tras `SM_COSTDIR2`), liberan 576 B. Pide comprobar quién los lee
   con la ventana de datos puesta.
3. **Abrir un overlay E** (otra página de 8 KB con su trampolín, ~30 B de residente): el sitio más grande, pero otro cambio de
   página por llamada.

Con (1) solo debería bastar para A; para A + B, (1) y (2).

## 6. Recomendación

**A, sacando el sitio con (1).** Arregla los libros y el diario (lo que pide el usuario: que se vean enteros salvo 8 líneas que se
ven moviendo el cursor, y en el diario esas 8 son márgenes vacíos), no necesita SD ni FPGA, y deja las persecuciones con 176 de
184 líneas en vez de 128. B y C quedan como mejoras sobre A si en la placa hace falta.

Decisiones para el usuario:

1. ¿A, A + B o A + C?
2. En las de 200 líneas: ¿ventana móvil vertical con el cursor (8 líneas) o recortar 4 arriba y 4 abajo en la conversión
   (sin código de ventana, pero se pierde el marco del mapa y del manual)?
3. ¿Sacar el sitio pasando código al overlay C, moviendo `MSGBUF` / `dp_clr`, o con un overlay E?
4. ¿Se mira también ahora el ancho (320 -> 256) de los libros (opción C), o se deja para el G13?
