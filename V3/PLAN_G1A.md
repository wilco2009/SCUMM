# Plan de la 10k-2: G1 opción A (decidido por el usuario el 2026-11-26)

Decisión: **opción A de `ESTUDIO_G1.md`, sacando el sitio del residente al overlay C.** Este plan la concreta (Opus) para que la
implemente una sesión Sonnet. Reglas de siempre: ScummVM es la referencia; sin código Z80 por encima de `$8000`; sin commit; sin
worktrees; sin regresiones (consultar antes de aceptar una); pruebas solo del cambio y de menos de 30 min cada una (nunca la batería,
ni mutaciones, ni `pruebas_noche.sh`); no cambiar la página de un overlay mientras se ejecuta; no tocar los cambios de V2.

## 0. Simplificación respecto al estudio

Se mantienen **siempre las 16 líneas de mensajes arriba** (filas 0-1, como hoy): así no hay que pintar mensajes encima de la sala.
Quedan dos disposiciones:

| Disposición | Cuándo (`initScreens(b, h)` = `MAINTOP`, `MAINH`) | Pantalla del ZX81 |
|---|---|---|
| CLÁSICA | `MAINH <= 144` (el juego normal, `16, 144`) | 16 de mensajes + ventana de `W = min(alto, 128)` líneas de sala + 48 de interfaz. **Igual que hoy, byte a byte** (`hv_ytop` = 16 si la sala tiene 144 o más, si no 0) |
| COMPLETA | `MAINH > 144` (`0,200`, `8,200`, `16,200`, `16,192`, `32,168`) | 16 de mensajes + ventana de `W = min(alto, 176)` líneas de sala (filas 2-23) y **sin interfaz** (ScummVM no tiene zona de verbos con `h = 200`) |

En la COMPLETA, `hv_ytop` inicial = `(alto - W) / 2` (200 -> 12, que en el diario son justo los márgenes vacíos; 192 -> 8; 184 -> 4,
que en 41-66 deja fuera las 4 de abajo, vacías; 176 o menos -> 0).

**Ventana vertical** (solo COMPLETA y `alto > W`; es nuestra, ScummVM no la tiene, como la ventana móvil horizontal): cursor en
`cur_y < 20` -> `hv_ytop = 0`; `cur_y >= 188` -> `hv_ytop = alto - W`. Al cambiar, redibujo entero de la ventana. Una regla de estado,
como `pan_on` en x, para que el modelo la copie sin ambigüedad (decidir en qué punto del fotograma se evalúa y escribirlo).

## 1. Coordenadas (Z80 y modelo igual)

- Clic / cursor en la sala: `y_SCUMM = cur_y - 16 + hv_ytop + MAINTOP` (hoy `y_SCUMM = cur_y`, que en las salas altas ya estaba
  mal en 16 líneas). `vm_input.asm` y `vmgame3` siguen restando `MAINTOP`. La zona de la interfaz (`cur_y >= 144`) solo en la CLÁSICA.
- Texto y cajas (`txtlayer.asm`): línea de pantalla = `y - MAINTOP + 16 - hv_ytop`, recortada a `[16, 16 + W)`. La regla de la 10g-3
  ("`y >= 144` va a la zona de los verbos") solo en la CLÁSICA.
- Sprites (`ovd_act.asm`): ya usan `HR_TOP - ytop`; recorte a `[16, 16 + W)` en vez de `[16, 144)`; la rejilla de máscaras con `W`.

## 2. Z80

1. **`hr.asm`**: variable nueva `hv_wh` (= `W`: 128 o hasta 176) que sustituye a los `128` de la ventana (`hr_makecol`, `hr_put`,
   `hr_orect`, `hv_y1` = "128 - ...", `gf_draw_window`, scroll). `HR_TOP` sigue siendo 16.
   - `HR_COLBUF` pasa de 128 + 128 a **176 + 176**: el bitmap en una página de 256 y los atributos en otra con el mismo byte bajo
     (p. ej. bitmap `$BD00` y atributos `$BF00`, atributos = bitmap + `$200`: `inc h : inc h` donde hoy hay `set 7,l` / `or $80` /
     `add a,128`). **Comprobar antes que `$BD00-$BDAF` está libre** (según `scumm.sym`, `HR_LBM` usa `$BC00-$BCBF` y nada más tiene
     nombre en `$BCC0-$BDFF`; grep de usos implícitos como `HR_LBM+...`). También lo usan `txtlayer.asm` (11 sitios) y `dark.asm` (5).
   - Máscara de filas del scroll horizontal: CLÁSICA `2091-2093 = $FC,$FF,$03` (hoy, `scumm.asm`); COMPLETA `$FC,$FF,$FF`.
   - Búferes de entrada del scroll (`HR_RBM`/`HR_LBM`/`HR_RATT`/`HR_LATT`): ya son de una entrada por línea de pantalla; rellenar `W` líneas.
   - Cambio de disposición: `ro_3` (overlay C) guarda `MAINTOP`/`MAINH` (ya lo hace) y además pide el cambio (bandera que mira
     `hr_frame`, o la vía de `EV_PALETTE`): recalcular `W` / `hv_ytop`, máscara de filas, redibujo entero; al volver a la CLÁSICA,
     redibujar la interfaz entera. Ojo: el ENCD (que hace `initScreens`) corre **después** de cargar la sala; el EXCD lo deshace.
2. **`ui3.asm`**: en la COMPLETA no pintar la interfaz (`hr_ui`, `ui_redraw`, `ui_clear_from`) ni tratar `cur_y >= 144` como
   interfaz (`in_conv`); `UIVB` se sigue actualizando. Ventana vertical en `in_poll`/`in_conv` (ver 0).
3. **`txtlayer.asm`**, **`dark.asm`**, **`ovd_act.asm`** (overlay D): lo de 1 y el `HR_COLBUF` nuevo.
4. **Sitio**: mover al overlay C el código que solo corre al cargar la sala: `gf_read`, `hr_parse` (`hpa_*`), `gf_load_room` y
   `gf_make_name` (`$6069-$6204` en el último `scumm.sym`: **~410 B**) a un fichero nuevo incluido en `ovlc.asm`. Hoy
   `gf_load_room` solo se llama desde `ev_handler` (`evh_room`, `scumm.asm`) con `EV_ROOM_LOAD`, que lanzan `ovc5.asm` y `ovc9.asm`
   (overlay C mapeado). **Comprobar todas las llamadas** (también el arranque y `DBG_ROOM`) y que lo que esas rutinas llaman fuera
   de C (`call_ovb`/`call_ovd`, `mcu_recv`, ventana de datos) vuelve con C mapeado, como ya hace C con `call_ovb`. Si alguna llamada
   llega sin C mapeado, un trampolín en el residente. Medir el residente antes y después (hoy `$7F44`).

## 3. Modelo y arnés (Python)

- `vmmodel3.py`: `screen_to_scumm` con la disposición (`main_top`, `main_h`, alto de la sala, `W`, `ytop`) y la ventana vertical
  (estado como `pan_on` / `pan_px`, reseteado en `ov_clear` / cambio de sala como hace el Z80).
- `check_hr.py`, `check_spr.py`, `render_screen.py`: leer `hv_wh`, `hv_ytop` y la disposición de `scumm.sym` + volcado en vez de
  `ytop = 16 if lines >= 144` y `128` fijos; en la COMPLETA comparar las filas 2-23 como sala y no como interfaz.
- Las trazas D del núcleo no deberían cambiar salvo por la `y` de los clics en salas COMPLETAS.

## 4. Pruebas (cada una < 30 min; `build_boot.sh` tarda ~5 min)

| Prueba | Qué mira |
|---|---|
| `ev_mapas171.txt` (`build_boot.sh 1700`) + `check_hr` | sala 64 COMPLETA, 176 líneas desde la 12, 0 distintos |
| nueva `ev_diario.txt`: `room 75` (o el camino de la 10k: "Look" en el diario) + mover el cursor abajo del todo | diario a pantalla completa; `hv_ytop` 12 -> 24; `check_hr` 0 distintos en los dos |
| `ev_mapa68.txt` | la línea del viaje (drawBox) con la nueva `y` |
| una sala de persecución con actores y scroll (41 o 43, `room n` + un par de clics) + `check_spr` | sprites recortados a 176 líneas, scroll horizontal |
| regresión CLÁSICA: `ev_correo.txt`, `ev_boxeo.txt`, `ev_f5.txt`, `ev_whatis.txt` | iguales que antes (cifras de `FASE3.md`) y `check_hr`/`check_spr` 0 distintos |
| salas 20 y 28 (`initScreens(16, 200)` por el script 25): `actscen.sh 1 20 ...` / `objanim.sh` **solo si caben en 30 min** | sus pruebas de antes; si cambian, que sea solo por la disposición |

Si algo de la CLÁSICA sale distinto, es una regresión: parar y consultar.

## 5. Al terminar

- Apuntar en `FASE3.md` (sección "Fase 10k", apartado nuevo "(2) G1 opción A"), fila 10k de `PLAN.md` y la lista del manual si toca.
- Dar al usuario la prueba en placa: el mapa (fila 10k), el diario y una persecución; y decir que hay que volver a montar con `compila_scumm.bat`.
- Memoria final: residente, B, C, D.
