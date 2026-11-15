# Desarrollo

## Requisitos

- Node.js 22 (para las herramientas de comprobación; la app no usa Node).
- `zip` y Python 3 (las pruebas parchean un archivo; las imágenes usan Pillow).
- Una Roku en modo desarrollador para probar de verdad.

```bash
cd tools && npm ci && cd ..
```

## Comprobar

```bash
tools/node_modules/.bin/bsc --project bsconfig.json   # sintaxis y funciones inexistentes
tests/run.sh                                          # pruebas de la lógica
```

`tests/run.sh` ejecuta `tests/test.brs` con el intérprete [`brs`](https://github.com/rokucommunity/brs), sin Roku. Cubre el análisis de enlaces, la lectura de resultados (`tests/search.json`), el RSS (`tests/feed.txt`), el manifiesto DASH (`tests/player.json`), el contexto de cliente y el almacén. El registro de la Roku no existe en el intérprete, así que el script lo sustituye por uno en memoria.

Lo que estas pruebas **no** cubren: la interfaz SceneGraph, el nodo `Video`, el servidor local y las respuestas reales de YouTube. Eso solo se comprueba en la tele.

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
python3 scripts/imagenes.py   # regenera docs/img
```

Son maquetas dibujadas con Pillow, con títulos y canales inventados; no son capturas. Si cambias la interfaz, actualiza el script para que sigan pareciéndose.

## Convenciones

- Claves de objetos propios en minúsculas (ver [arquitectura](arquitectura.md)).
- JSON de YouTube siempre con `UDig` / corchetes, nunca con punto: las claves distinguen mayúsculas.
- Nada de red en el hilo de la interfaz: todo pasa por `ApiTask`.
- Textos de la interfaz en español, sin símbolos que la fuente de la Roku pueda no tener.
