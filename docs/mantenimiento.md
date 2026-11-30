# Mantenimiento: qué hacer si deja de funcionar

YouTube cambia a menudo y no ofrece una vía oficial para esto. Lo habitual es que un día fallen la búsqueda o, más a menudo, la reproducción de todos los vídeos.

## 1. Ver el error

### En la propia tele

Tras un fallo, abre **Ajustes → Diagnóstico de reproducción y envío**. La primera línea resume el envío desde el celular (ver más abajo); después, una línea por cada cliente de YouTube probado en la última reproducción: ```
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

## Filtros de búsqueda

Si un filtro deja de funcionar (por ejemplo, «Más vistos» devuelve lo mismo que «Relevancia»), mira el último **Contrato con YouTube** en Actions: cada comprobación dice qué filtro falló. Los valores están en `SearchParamBytes` (`app/source/Search.brs`); compáralos con el `params` que genera youtube.com al elegir ese filtro (pestaña Red del navegador, petición `search`). Después de cambiarlos, actualiza las pruebas `p …` de `tests/test.brs`.

## Envío desde el celular

La primera línea del diagnóstico dice, por ejemplo: «Recibir del celular: sesión conectada; DIAL escuchando en 192.168.1.50:9087».

| Texto | Significado | Qué hacer |
|---|---|---|
| sesión en espera | Normal: se abre cuando un celular busca la tele o pides un código | — |
| sesión conectando con YouTube / sin conexión con YouTube | La Roku no llega a `www.youtube.com/api/lounge` o YouTube rechaza la sesión | Revisar la red; si dura, ver «Cambios de YouTube» abajo |
| DIAL escuchando, pero sin búsqueda SSDP | La app no pudo usar el puerto UDP 1900 en este modelo | El celular no la encontrará solo: usar el **código de TV** |
| DIAL sin puerto libre | Los puertos 9087–9092 están ocupados | Reiniciar la Roku |

Para ver lo que ve el celular, desde un ordenador de la misma red: `python3 scripts/probar-dial.py` (o con la IP de la tele).

**Cambios de YouTube en el envío.** Si el celular ve la tele pero no conecta, o la sesión no pasa de «conectando», lo más probable es que YouTube haya cambiado algún parámetro del canal Lounge. Están en `CastBindPairs` (`app/source/Cast.brs`: `device`, `theme`, `app`, `mdxVersion`, `VER`…) y en `LoungeTask.brs`. La referencia más fiable es una implementación en uso, como el `LoungeService` de [Playlet](https://github.com/iBicha/playlet) (otro cliente de YouTube para Roku; licencia AGPL, solo para consultar el protocolo). Tras cambiarlo, `tests/e2e_cast.sh robustez` comprueba que la tele sigue hablando el protocolo correctamente.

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
