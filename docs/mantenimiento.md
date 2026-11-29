# Mantenimiento: qué hacer si deja de funcionar

YouTube cambia a menudo y no ofrece una vía oficial para esto. Lo habitual es que un día fallen la búsqueda o, más a menudo, la reproducción de todos los vídeos.

## 0. Prueba de contrato con YouTube

El flujo **Contrato con YouTube** (`.github/workflows/contrato-youtube.yml`) se ejecuta cada lunes y a mano desde **Actions**. Hace búsquedas reales y comprueba:

- que cada filtro hace lo que dice (fechas, duraciones, tipos, orden por vistas);
- que las sugerencias responden en el formato esperado, también con acentos;
- que siguen existiendo los bloques que lee la app.

Si falla, el resumen del job dice qué cambió. Usa los mismos parámetros que genera la app (`app/source/Search.brs`).

Las muestras de respuestas reales (`tests/live-samples/`) se pueden renovar desde las anotaciones «TROZO i/n» de ese job.

## 1. Ver el error

### En la propia tele

Tras un fallo, abre **Ajustes → Diagnóstico de la última reproducción**. Hay una línea por cada cliente de YouTube probado:

```
VISIONOS: formatos 14/14 con URL · dash 403/403 · hls no · mp4 no
IOS: formatos 0/12 con URL · dash no · hls 403 · mp4 no
ANDROID_VR: LOGIN_REQUIRED - Sign in to confirm you're not a bot
ANDROID: formatos 9/9 con URL · dash 200/200 · hls no · mp4 no · servidor local OK
ANDROID dash: error -3 ...
```

| Texto | Significado |
|---|---|
| `formatos 14/14 con URL` | YouTube devolvió 14 formatos separados y los 14 traen dirección directa. `0/12` significa que exige descifrar con JavaScript o usa solo SABR: ese cliente no sirve. |
| `dash 200/200` | Comprobación del audio y del vídeo elegidos. `403` = YouTube rechaza la descarga (normalmente, exige PoToken a ese cliente). `0` = sin respuesta. |
| `hls 200` / `hls 403` / `hls no` | La lista HLS responde, se rechaza o no existe. `variante 403` = la lista principal responde pero sus pistas no. |
| `mp4 200` / `mp4 no` | El MP4 único de 360p responde o no existe. |
| `servidor local OK` | El servidor interno entrega bien el manifiesto DASH. Si falla, el problema está en `DashServerTask`, no en YouTube. |
| `LOGIN_REQUIRED`, `UNPLAYABLE`… | YouTube no deja ver el vídeo a ese cliente, con su motivo. |
| `CLIENTE dash: error …` | La fuente pasó la comprobación pero el reproductor de la Roku falló: suele ser el códec o el manifiesto. |
| `terminó sin reproducir nada` | El reproductor no recibió ningún fragmento válido. |
| `no empezó en 30 s` | Se agotó el tiempo de espera de esa fuente. |
| `Reproduciendo con …` | La fuente que finalmente funcionó. |

### Por consola

Con la app abierta en la tele:

```bash
telnet IP-DE-LA-TELE 8085
```

Ahí salen los fallos de BrightScript.

## 2. Actualizar las versiones de cliente

Es el arreglo más frecuente. Todo está en [`app/source/Config.brs`](../app/source/Config.brs):

- `CfgWebClient()`: cliente para buscar y listar canales.
- `CfgPlayerClients()`: clientes para pedir los flujos, por orden de preferencia. Si el diagnóstico muestra que solo funciona uno, ponlo el primero para ahorrar esperas.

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
