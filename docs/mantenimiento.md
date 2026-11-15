# Mantenimiento: qué hacer si deja de funcionar

YouTube cambia a menudo y no ofrece una vía oficial para esto. Lo habitual es que un día fallen la búsqueda o, más a menudo, la reproducción de todos los vídeos.

## 1. Ver el error

Con la app abierta en la tele:

```bash
telnet IP-DE-LA-TELE 8085
```

Ahí salen los fallos de BrightScript. Los errores de YouTube («Sign in to confirm…», «This video is unavailable»…) se muestran en pantalla al intentar reproducir.

## 2. Actualizar las versiones de cliente

Es el arreglo más frecuente. Todo está en [`app/source/Config.brs`](../app/source/Config.brs):

- `CfgWebClient()`: cliente para buscar y listar canales.
- `CfgPlayerClients()`: clientes para pedir los flujos, por orden de preferencia.

La referencia es la tabla `INNERTUBE_CLIENTS` de yt-dlp, en [`yt_dlp/extractor/youtube/_base.py`](https://github.com/yt-dlp/yt-dlp/blob/master/yt_dlp/extractor/youtube/_base.py). Copia de ahí `clientVersion`, `userAgent` y los campos de dispositivo del cliente correspondiente. Los valores actuales se tomaron de yt-dlp el 14-nov-2026.

Para saber qué clientes funcionan sin JavaScript, mira `_DEFAULT_JSLESS_CLIENTS` en `yt_dlp/extractor/youtube/_video.py`. Solo sirven clientes con `REQUIRE_JS_PLAYER: False` y sin PoToken obligatorio: una Roku no puede generar ninguno de los dos.

## 3. Volver a empaquetar e instalar

```bash
tools/node_modules/.bin/bsc --project bsconfig.json
tests/run.sh
scripts/package.sh
```

Sube `dist/YTClean-Roku.zip` con **Replace with zip**.

## Otros fallos

| Síntoma | Causa probable | Dónde mirar |
|---|---|---|
| La búsqueda no devuelve nada | YouTube cambió el nombre de los bloques de resultados | `YtCollect` en `Innertube.brs`; añadir el bloque nuevo |
| Solo se ve a 360p | Los formatos separados llegan sin dirección directa o falla el servidor local | Respuesta de `player`; `DashServerTask` |
| Se oye pero no se ve | El manifiesto incluye un códec que el modelo no decodifica | Filtros de `DashBuild` en `Dash.brs` |
| Las suscripciones salen vacías | Cambió el RSS o la lista `UULF` | `YtSubscriptions` y `YtParseFeed` |
| SponsorBlock no salta nada | El vídeo no tiene tramos, o el servicio no responde | `YtSponsorSegments` |
| Error 403 al reproducir | YouTube exige PoToken a ese cliente | Cambiar el orden o el cliente en `CfgPlayerClients()` |

## Límite conocido

Si YouTube llegara a exigir PoToken o JavaScript a todos los clientes, la app no podría reproducir por sí sola: haría falta un servicio auxiliar en la red local (por ejemplo, el [modo local](https://github.com/web-gdl/YTClean/blob/main/docs/modo-local.md) de YT Clean con yt-dlp) que entregue las direcciones a la tele.
