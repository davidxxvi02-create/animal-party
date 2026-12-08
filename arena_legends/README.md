# Arena Legends — juego de peleas 2D de plataformas (Godot 4)

Proyecto **nativo de Godot 4** (GDScript, escenas `.tscn`, recursos `.tres`), pensado para
Android en horizontal. Personajes originales del proyecto: **Kael** (caballero), **Rayo**
(ninja), **Drake** (pistolero) y **Lyra** (hechicera), con el arte sacado directamente de las
hojas de referencia oficiales (`reference/`).

## Abrir y jugar

1. Instala Godot 4.3 o superior (versión estándar, no .NET).
2. *Importar* → selecciona `arena_legends/project.godot`.
3. F5 para jugar. `scenes/match/match.tscn` también se puede lanzar sola (F6) con los
   personajes y el escenario de prueba que tiene en el inspector.

## Controles

| Acción | Táctil | Teclado J1 | Teclado J2 | Mando |
|---|---|---|---|---|
| Moverse | joystick izquierdo | A / D | ← / → | stick / cruceta |
| Bajar de plataforma / caída rápida | joystick abajo | S | ↓ | abajo |
| Saltar / doble salto | botón flecha | W / Espacio | ↑ | A |
| Ataque básico | botón espada | J | Num1 / , | X |
| Ataque fuerte | botón estrella | K | Num2 / . | Y / B |
| Dodge (esquiva) | botón correr | L / Shift | Num3 / - | LB / RB |
| Pausa | botón pausa | Esc / P | | Start |

F3 en partida muestra las hitboxes (rojo) y hurtboxes (verde).
Para ver los controles táctiles en PC: `godot --path arena_legends -- --touch`.

## Reglas de combate

- Cada golpe suma **daño en %**. Knockback = `(base + daño × crecimiento) / peso`.
- Ataques con **startup / active / recovery** en fotogramas a 60 FPS (como en la ficha
  "Estructura de un ataque"); la hitbox solo existe durante *active*.
- **Hitlag** (congelación breve de ambos), destello blanco, chispas y temblor de cámara.
- **Salto + doble salto**, salto corto si sueltas el botón, caída rápida.
- **Dodge** en suelo y en el aire (uno por salto), con invulnerabilidad y estela.
- Plataformas atravesables (bajar con abajo). Salir de la zona del escenario = **KO**;
  3 vidas por defecto (configurable 1-5), reaparición con invulnerabilidad.
- CPU con 3 niveles (se acerca, ataca, dispara a distancia, esquiva y vuelve al escenario).

| Personaje | Básico | Fuerte | Estilo |
|---|---|---|---|
| Kael | tajo de espada (6/4/12) | gran tajo azul con embestida (14/5/20) | pesado, mucho alcance |
| Rayo | golpe rápido (4/3/9) | tajo giratorio rojo (10/6/17) | el más rápido y ligero |
| Drake | disparo (proyectil) | escopetazo a quemarropa con retroceso | zona y castigo |
| Lyra | orbe mágico (proyectil) | anillo de energía alrededor | control a media distancia |

## Estructura

```
project.godot            ajustes (1280x720, horizontal, GL Compatibility, autoloads)
export_presets.cfg       preset Android (APK)
data/characters/*.tres   CharacterData (+ MoveData) y SpriteFrames por personaje
data/stages/*.tres       StageData: fondo + plataformas en coordenadas normalizadas
scenes/fighter/          luchador (CharacterBody2D + hurtbox/hitbox Area2D) y proyectil
scenes/match/            partida (escenario, cámara, HUD, táctil, pausa, cuenta atrás)
scenes/ui/               menú, selección de personaje/escenario, HUD, táctil, victoria
scripts/                 GDScript (autoload, data, fighter, match, ui, fx)
assets/characters/       fotogramas recortados de las hojas oficiales (+ retratos)
assets/stages|fx|ui      fondos, efectos, iconos y botones sacados de las referencias
assets/sfx, assets/music sonido original sintetizado (sin licencias de terceros)
assets/fonts             Bangers y Lilita One (SIL OFL)
reference/               imágenes de referencia originales (Godot las ignora)
tools/                   scripts Python que regeneran todos los assets
```

## Regenerar assets

```
python3 tools/extract_sprites.py reference assets/characters   # fotogramas de personajes
python3 tools/extract_ui.py reference assets                   # retratos, efectos, UI, fondos
python3 tools/gen_audio.py assets                              # efectos y música
python3 tools/gen_resources.py .                               # .tres (frames, personajes, escenarios)
```

Después, el workflow *Arena Legends - Mejorar assets con IA* (Real-ESRGAN anime x4, en GitHub
Actions) escala fotogramas y fondos y los publica en la rama `ci-mejora`; se copian a `assets/`
y se vuelve a ejecutar `gen_resources.py` (ejecutarlo solo sobre assets recién extraídos).

Requiere `pip install pillow numpy scipy` y `ffmpeg`. Toda la geometría de los escenarios está
en coordenadas normalizadas, así que se puede sustituir un fondo por una versión en alta
resolución (mismo encuadre) sin tocar código.

## Compilar el APK

### Automático (GitHub Actions)

El workflow `.github/workflows/arena-legends-apk.yml` descarga Godot 4.4.1 y sus plantillas,
importa el proyecto y exporta `ArenaLegends.apk` (firmado con una keystore de depuración, se
instala en cualquier Android con "orígenes desconocidos"). Se ejecuta al hacer push de cambios
en `arena_legends/` o a mano desde *Actions → Arena Legends - APK Android → Run workflow*.
El APK queda como artefacto descargable de la ejecución.

### Manual

Necesitas las plantillas de exportación de tu versión de Godot y el Android SDK
(build-tools con `apksigner`). En el editor: *Proyecto → Exportar → Android → Exportar
proyecto*. Desde la línea de comandos:

```
godot --headless --path arena_legends --export-release "Android" ../builds/ArenaLegends.apk
```

Firma: define `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `..._USER` y `..._PASSWORD`
(o configúralo en el preset). Para publicar en Play Store usa tu propia keystore.

## Estado de verificación

- Verificado: todos los scripts GDScript pasan el parser de `gdtoolkit` (sintaxis Godot 4);
  los fotogramas, retratos, efectos y fondos se revisaron visualmente tras la extracción.
- **Pendiente de verificar en Godot** (no se pudo ejecutar el motor en el entorno de
  desarrollo): primera importación sin errores, jugabilidad y ajuste fino (frame data,
  knockback, altura de saltos, posición exacta de colisiones sobre las plataformas pintadas),
  controles táctiles en un móvil real y la exportación del APK.
