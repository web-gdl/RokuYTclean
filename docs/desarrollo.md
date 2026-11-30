# Desarrollo

## Requisitos

- Node.js 22 (para las herramientas de comprobación; la app no usa Node).
- `zip` y Python 3 (pruebas de punta a punta y simulador; las imágenes usan Pillow).
- Una Roku en modo desarrollador para probar de verdad.

```bash
cd tools && npm ci && cd ..
```

## Comprobar

```bash
tools/node_modules/.bin/bsc --project bsconfig.json   # sintaxis y funciones inexistentes
node tests/check-xml.mjs                              # nodos y campos de los XML (bsc no los mira)
tests/run.sh                                          # pruebas de la lógica (~310 comprobaciones)
python3 tests/mutate.py                               # cada fallo introducido debe hacer fallar las pruebas
tests/live/run.sh                                     # contrato con YouTube real (necesita internet)
tests/e2e_cast.sh prueba                              # envío desde el celular, de punta a punta
tests/e2e_cast.sh robustez                            # lo mismo con cola, «siguiente» y errores de red
```

**Pruebas de la lógica.** `tests/run.sh` ejecuta `tests/test.brs` con el intérprete [brs-engine](https://github.com/lvcabral/brs-engine) (`brs-cli`), que incluye el registro, `roByteArray` y la codificación de URL de una Roku. Cubre: análisis de enlaces, lectura de resultados (`tests/search.json`), RSS (`tests/feed.txt`), manifiesto DASH (`tests/player.json`), almacén (historial con progreso, búsquedas, migración de ajustes, espacio), sugerencias, filtros de búsqueda (valores exactos de `params`, fechas, orden propio), respuestas reales capturadas en `tests/live-samples/` (canal, lista, «show», directo) y todo el protocolo de envío (SSDP, DIAL, HTTP, bloques y órdenes de Lounge, mensajes de estado).

**XML.** `tests/check-xml.mjs` comprueba cada nodo y atributo de `app/components/*.xml` contra los datos de nodos de BrighterScript (`roku-types`): un campo mal escrito en SceneGraph no da error, simplemente no hace nada.

**Mutaciones.** `tests/mutate.py` introduce, de uno en uno, fallos realistas (un filtro ignorado, el orden por fecha invertido, una insignia perdida…) y exige que `tests/run.sh` falle con cada uno. Si alguno sobrevive, falta una prueba.

**Contrato con YouTube.** `tests/live/run.sh` (y el flujo `contrato-youtube.yml`, cada lunes) busca en YouTube real con cada filtro que genera `SearchParams` y comprueba que el resultado cambia como debe; también guarda muestras de cada tipo de bloque para las pruebas del analizador.

**Punta a punta.** `tests/e2e_cast.sh` compila la app con `bs_const=DEBUG_LOUNGE=true`, la arranca en el simulador, la maneja con el control remoto simulado (ECP) y la conecta a `tests/fake_lounge.py`, un servidor que imita a YouTube Lounge (sesión, código de TV y órdenes como las de un celular). Después `tests/e2e_check.py` comprueba lo que la tele envió: sesión, código, `nowPlaying` con la posición en la cola, que los envíos van de uno en uno, renovación del token, reconexión tras «Unknown SID» o respuestas vacías y ausencia de tormentas de peticiones.

`DEBUG_LOUNGE` solo existe en las compilaciones de prueba: en la app publicada (`bs_const=DEBUG_LOUNGE=false` en `app/manifest`) el código que permite redirigir Lounge a `127.0.0.1` no se compila.

Lo que estas pruebas **no** cubren: la reproducción real (el nodo `Video`), los sockets de red local del servidor DIAL (el simulador no los emula; para eso, `scripts/probar-dial.py` contra la tele) y las respuestas reales de YouTube.

## Simulador

`scripts/simulador.py ZIP CARPETA GUION` arranca un ZIP en `brs-cli` dentro de una pseudoterminal, envía teclas por ECP y guarda capturas (`key Down`, `text guitarra`, `wait 2`, `shot nombre`, `sh orden`). Lo usan las pruebas de punta a punta y las capturas.

## Empaquetar e instalar

```bash
scripts/package.sh        # crea dist/YTClean-Roku.zip
```

Instalar desde la línea de órdenes:

```bash
curl --user rokudev:CONTRASEÑA --digest \
  -F "mysubmit=Install" -F "archive=@dist/YTClean-Roku.zip" \
  http://IP-DE-LA-TELE/plugin_install
```

## Depurar en la tele

```bash
telnet IP-DE-LA-TELE 8085     # consola de BrightScript: errores y print
```

Probar un enlace directo:

```bash
curl -d '' "http://IP-DE-LA-TELE:8060/launch/dev?contentId=ID_DEL_VIDEO"
```

## Publicar una versión

1. Sube la versión en `app/manifest` y en `CfgVersion()` (`app/source/Config.brs`).
2. Anota los cambios en `CHANGELOG.md`.
3. Ejecuta las comprobaciones y `scripts/package.sh`.
4. Haz commit, incluido `dist/YTClean-Roku.zip`: el enlace de descarga del README apunta a ese archivo en `main`.

## Imágenes de la documentación

```bash
scripts/capturas.sh     # capturas reales en el simulador + diagramas -> docs/img
```

Usa una variante «demo» de la app (`scripts/demo.py`, nunca se publica) con miniaturas dibujadas y resultados, sugerencias y suscripciones de ejemplo, porque el simulador no llega a YouTube. `scripts/imagenes.py` compone la portada con la captura de Inicio y dibuja los diagramas (instalación, envío desde el celular, arquitectura) y la ilustración del reproductor.

## Convenciones

- Claves de objetos propios en minúsculas (ver [arquitectura](arquitectura.md)).
- JSON de YouTube siempre con `UDig` / corchetes, nunca con punto: las claves distinguen mayúsculas.
- Nada de red en el hilo de la interfaz: todo pasa por `ApiTask`, `LoungeTask` o `DialTask`.
- Los hilos de red no se bloquean esperando: `DialTask` registra códigos de forma asíncrona; `LoungeTask` envía de uno en uno y nunca deja una petición sin límite de tiempo.
- Textos de la interfaz en español, sin símbolos que la fuente de la Roku pueda no tener.
