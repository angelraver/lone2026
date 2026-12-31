# lone

Shooter 2D en Godot 4.7.1. Este README documenta los enemy paths (rutas de movimiento) definidos en `scripts/paths.gd` y cómo usarlos desde `data/levels/*.json`.

## Cómo se usan

El registro de paths está en `scripts/paths.gd` (`path_registry()` / `P.build_path(name, ctx)`). Cada enemigo define su path por defecto en `data/enemies.json` (campo `path`). Las waves se escriben en `data/levels/nivelX.json` y los niveles se registran manualmente en `data/levels.json`.

El origen del spawn se toma de `origin_x` y `origin_y` de la wave; si la wave no los define, se usan los de la definición del enemigo. Estas propiedades aceptan números, `null`, `rand`, `max`, `rand_half`, `mid` o un par `[base, offset]` (por ejemplo `["max", -140]`). El destino se puede definir con `target_x` y `target_y` (o con `target: [x, y]`) y acepta los mismos valores especiales. El campo `path` en la wave reemplaza el path por defecto de la definición. El campo `loops` indica cuántas pasadas completas hace un path antes de liberar al enemigo (default 1). La propiedad `scale` escala el tamaño del objeto de forma proporcional.

Para colocar varios enemigos fijos en formación se usan `targets` o `lines` junto con `path: "quiet"`. `lines` genera `count` posiciones interpoladas de `from` a `to` (inclusive), y `targets` acepta una lista de puntos `[[x, y], ...]`. Con `path: "quiet"` cada enemigo aparece en su target y permanece en su sitio. El campo `gap` escalona el momento de aparición de cada punto. Ejemplo (5/8/10 enemigos fijos en filas, tomado de `data/levels/nivel22.json`):

```json
{
  "at": 3,
  "type": "yellowDown4",
  "path": "quiet",
  "lines": [
    { "from": [225, 150], "to": [680, 150], "count": 8 },
    { "from": [150, 200], "to": [680, 200], "count": 10 }
  ]
}
```

## Paths

**quiet**. Path estático: el enemigo queda fijo en el punto de spawn/target. Se usa para formaciones con `targets` o `lines`, para cuerpos de serpiente (`snake_body`) y como rutina idle de bosses. Si hay `target` y el path es `quiet` (o no hay path), el spawn se coloca directamente en el target.

**top_down**. Baja en línea recta desde el origen hasta salir por abajo de la pantalla. Sirve para caídas verticales simples.

**top_down_random**. Baja en línea recta hasta el fondo, pero elige un `x` aleatorio. Se usa para lluvia vertical impredecible (por ejemplo `yellowDown`).

**vertical_point**. Baja desde el origen hasta `y = PLAY_H / 5` y se detiene ahí. Útil como entrada o posicionamiento superior, por ejemplo el entry de `boss1`.

**vertical_to_target**. Se mueve verticalmente manteniendo `x` hasta el `y` del target. Sirve para llegar a una altura objetivo sin desplazamiento horizontal.

**origin_to_target**. Se mueve en línea recta desde el origen hasta el target. Se usa para movimiento dirigido a un punto, también en objetos ambient que cruzan hacia un destino.

**z_path**. Traza una "Z" desde `origin` hasta `target` (esquinas opuestas): primero una línea horizontal de longitud `(|dx| + |dy|) / 2`, luego una diagonal a 45° que baja/sube `|dy|` y retrocede horizontalmente `|dy|`, y finalmente otra línea horizontal de la misma longitud hasta el target. Se usa en objetos ambient de fondo.

**right_curve_down_left**. Avanza a la derecha, hace una curva en U hacia abajo y vuelve a la izquierda (hairpin). Representa un tren que entra por la izquierda, gira y regresa (`trenDer`).

**left_curve_up_right**. Avanza a la izquierda, hace una curva en U hacia arriba y vuelve a la derecha; es el espejo del anterior (`enemy1izq`).

**angular_left**. Desciende en diagonal a 45° y rebota en el borde izquierdo con ángulo opuesto hasta salir por abajo. Se usa para entradas desde la derecha que rebotan en la pared izquierda (`trenDiagonalIzq`).

**angular_right**. Desciende en diagonal a 45° y rebota en el borde derecho con ángulo opuesto; espejo de `angular_left` (`trenDiagonalDer`).

**zigzag_down_right**. Desciende en zigzag oscilando horizontalmente dentro de una banda. Usado por `zigZagDown1`.

**zigzag_down_left**. Desciende en zigzag con la fase/espejo opuesto. Usado por `zigZagDown2`.

**up_down_right**. Oscila horizontalmente con arcos parabólicos suaves (sube y baja) avanzando hacia la derecha. Produce un patrón ondulante amplio (`enemy3`).

**up_down_left**. Oscila horizontalmente con arcos parabólicos suaves hacia la izquierda; espejo de `up_down_right`.

**up_down_right_short**. Oscila hacia la derecha con amplitud reducida (aproximadamente 1/4 de la pantalla). Usado por `enemy23izq`.

**up_down_left_short**. Oscila hacia la izquierda con amplitud reducida. Usado por `enemy23der`.

**left_to_right**. Cruza en diagonal de izquierda a derecha hacia un `y` objetivo aleatorio. Se usa para cruces laterales con altura aleatoria (`randomLeftToRight`).

**right_to_left**. Cruza en diagonal de derecha a izquierda hacia un `y` objetivo aleatorio; espejo (`randomRightToLeft`).

**left_to_right_perpen**. Cruza de izquierda a derecha manteniendo el `y` de origen (trayecto recto/perpendicular al borde). Usado por `enemy27izq`.

**right_to_left_perpen**. Cruza de derecha a izquierda manteniendo el `y` de origen. Usado por `enemy27der`.

**left_to_right_loop**. Avanza a la derecha hasta la mitad de la pantalla, hace un loop circular completo hacia arriba y continúa saliendo. Cruce con rizo (`enemy26izq`).

**right_to_left_loop**. Igual que el anterior pero entrando por la derecha y saliendo por la izquierda (`enemy26der`).

**lawnmower_sweep_down**. Barre horizontalmente hasta un borde, baja un paso (`spacing`/`step_down`), invierte el sentido y repite el patrón tipo corta-césped hasta salir por abajo. Se usa en jefes y en la serpiente (`snake_head`, `medusa`).

**small_circle**. Parte de `origin_x`/`origin_y`, viaja en línea recta hasta `target_x`/`target_y` y allí traza una circunferencia pequeña de diámetro `2 * tamaño del cuerpo` (radio = `w`/`h`), en sentido antihorario, iniciando hacia arriba-a-la-derecha y volviendo al `target` original sin rotar el cuerpo (`r = NAN`). El circuito circular se repite respetando `loops` (0 = indefinido, por defecto; N = N vueltas y luego permanece quieto en el `target`), sin regresar al origen ni desaparecer.

**small_circle_counter** (alias `path_small_circle_counter`; `small_circle` también acepta `path_small_circle`). Espejo horizontal de `small_circle`: misma llegada al `target`, circunferencia en sentido horario iniciando hacia arriba-a-la-izquierda, mismo respeto de `loops` y permanencia en el `target`.

**larger_circle** (alias `path_larger_circle`). Como `small_circle`, pero de radio grande: `distance(centro de pantalla, esquina)` (en playfield 720x720 ≈ 509 px), para que al iniciarse en el centro de pantalla el circuito circunde los bordes. La circunferencia nace en el punto más inferior, sube por la derecha, alcanza el punto más alto con el mismo `x` que el inicio, baja por la izquierda y cierra donde empezó. Mismo comportamiento de `loops` y permanencia en `target`.

**larger_circle_counter** (alias `path_larger_circle_counter`). Espejo horizontal de `larger_circle`.

**big_circle** (alias `path_big_circle`). Misma geometría que `larger_circle` pero con radio reducido a una tercera parte (`distance(centro, esquina) / 3` ≈ 169.7 px en 720x720).

**big_circle_counter** (alias `path_big_circle_counter`). Espejo horizontal de `big_circle`.

**go_back_mid**. Toma el `x` del spawn como centro y barre derecha, centro, izquierda, centro. Es una rutina de boss (`boss1`).

**border_clock**. Recorre el borde rectangular del playfield en sentido horario. Rutina de boss por el perímetro (`boss1`).

**border_counter_clock**. Recorre el borde rectangular del playfield en sentido antihorario. Rutina de boss por el perímetro.

**border_diamond**. Recorre el borde en forma de diamante (a 45°) en sentido horario, cerrando el lazo. Rutina de boss (`boss1`).

**border_counter_diamond**. Recorre el diamante en sentido antihorario. Rutina de boss.

## Cómo hacer un map continuo (scroll vertical infinito)

Objetivo: una sola imagen (mapa) que baje de forma continua y se repita sin saltos, dando sensación de avance vertical sin fin (un “tubo”/ambiente cerrado). Se logra con las herramientas existentes (`direction:"move"` + reset por `loops`), sin código nuevo.

**Cálculo (playfield 720x720, tile 40px):**
- 1 pantalla = `720 / 40 = 18` filas (y 18 columnas = 720px de ancho).
- Para que nunca haya hueco y el reset sea invisible: imagen de **2 pantallas = 36 filas** (`36 * 40 = 1440px`).
- Las 36 filas = **el mismo bloque de 18 filas repetido 2 veces** (filas 1–18 idénticas a 19–36). El periodo (distancia de repetición) es 720px. El arte debe “tilear” verticalmente: la fila 18 conecta con la fila 1.

**Wave (ej. `data/levels/nivelX.json`)**:
```json
{
  "at": 0,
  "kind": "map",
  "map": "map2",
  "direction": "move",
  "speed": 50,
  "loops": 0,
  "origin_x": 0,
  "origin_y": -720,
  "target_x": 0,
  "target_y": 0,
  "z": 0
}
```

**Por qué calza:** arranca en `origin_y = -720` con `h = 1440`, cubriendo `-720..720` (pantalla 0..720 llena). Baja hasta `target_y = 0` (recorrido = 720px = 1 periodo) siempre cubriendo pantalla; al llegar resetea a `origin_y = -720` y, como el bloque visible es idéntico, el salto es invisible. `loops: 0` repite infinito. `target_x == origin_x` (solo vertical). Regla: `target_y - origin_y` = 1 periodo (720px).

Nota: un mapa de 1 sola pantalla (18 filas) con una sola wave deja hueco al bajar; la variante limpia es 36 filas (arriba). Los `top/right/bottom/left` legacy ya no aplican: solo `static|move`.

## Notas

Los paths estacionarios como `quiet` permanecen en lugar en vez de expirar al completar el recorrido; `small_circle` fija `loops: 0` (loop indefinido) salvo que la wave especifique `loops` positivo. Los bosses usan `routine`/`routines` para encadenar paths en lugar de depender de `loops` de salida. La propiedad `rotation_mode: "movement"` en la definición del enemigo rota el sprite según la dirección del movimiento (`P.apply_movement_rotations`); actualmente solo la usa `snake_head`. Para disparos de enemigos existen paths separados (`shot_path_to_hero`, `shot_path_double_down`) definidos en `scripts/paths.gd`.
