# Arquitectura y decisiones

## Qué es

Una app Roku nativa (BrightScript + SceneGraph) que habla directamente con YouTube. No hay backend: toda la lógica corre en la tele.

![Arquitectura](img/arquitectura.png)

## Por qué no es un port

Una Roku no ejecuta APK, HTML, CSS ni JavaScript, y no tiene WebView. Ni la app Android (Kotlin + NewPipeExtractor) ni la web (React) de [YT Clean](https://github.com/web-gdl/YTClean) se pueden reutilizar: se reescribió todo conservando el diseño y los principios (buscar solo al enviar, sin recomendaciones, sin cuenta, datos solo en el dispositivo).

## Módulos

```
app/manifest                    nombre, versión, iconos, resolución (HD 1280×720)
app/source/main.brs             arranque y enlaces directos (roInput)
app/source/Config.brs           versiones de cliente de YouTube, categorías de SponsorBlock, límites
app/source/Util.brs             lectura tolerante de JSON, textos, fechas, análisis de enlaces
app/source/Store.brs            ajustes, guardados, suscripciones, historial (con progreso),
                                búsquedas recientes e identidad para el envío, en el registro
app/source/Http.brs             peticiones HTTP (una, o varias en paralelo)
app/source/Innertube.brs        búsqueda, sugerencias, canal, listas, flujos, RSS, SponsorBlock
app/source/Search.brs           filtros de búsqueda: opciones, `params` de YouTube, fechas, orden propio
app/source/Dash.brs             manifiesto DASH a partir de los formatos de YouTube
app/source/Cast.brs             envío desde el celular: SSDP, DIAL, HTTP mínimo y Lounge
                                (funciones puras, probadas sin red)

app/components/MainScene        pila de pantallas, diálogos, avisos, enlaces directos y la
                                cola de vídeos enviada desde el celular
app/components/HomeView         menú lateral, cuadrículas (Inicio, Buscar, Suscripciones,
                                Guardados) y panel de ajustes
app/components/SearchView       teclado, búsquedas recientes y sugerencias
app/components/ChannelView      vídeos de un canal
app/components/PlayerView       nodo Video, cadena de fuentes, SponsorBlock
app/components/VideoGrid        cuadrícula con paginación; VideoItem es la tarjeta
app/components/ApiTask          hilo de red: una operación por tarea
app/components/DashServerTask   servidor HTTP mínimo en 127.0.0.1
app/components/DialTask         servidor DIAL en la red local (SSDP 1900 + HTTP 9087)
app/components/LoungeTask       sesión con YouTube Lounge (órdenes del celular y estado)
```

## Acceso a YouTube

| Operación | Petición |
|---|---|
| Buscar | `POST youtubei/v1/search` como cliente `WEB`, con el filtro «solo vídeos» |
| Vídeos de un canal | `POST youtubei/v1/browse` con la pestaña «Vídeos» |
| Flujos de un vídeo | `POST youtubei/v1/player` como `VISIONOS` y, si falla, `IOS`, `ANDROID_VR` y `ANDROID` |
| Suscripciones | RSS público `feeds/videos.xml`, hasta 6 canales en paralelo |
| SponsorBlock | `sponsor.ajay.app/api/skipSegments/<4 caracteres del SHA-256>` |

**Lectura de respuestas.** En vez de seguir rutas fijas del JSON, `YtCollect` recorre toda la respuesta y recoge cualquier `videoRenderer`, `lockupViewModel` o equivalente y el testigo de continuación, estén donde estén. Un cambio de maquetación de YouTube no rompe la búsqueda mientras conserve esos bloques.

**Por qué esos clientes.** Los clientes web de YouTube exigen ejecutar el JavaScript del reproductor (firma y parámetro `n`) y un PoToken generado en un navegador. Una Roku no puede hacer ninguna de las dos cosas. Los clientes de aplicación (`VISIONOS`, `IOS`, `ANDROID_VR`, `ANDROID`) entregan direcciones directas sin JavaScript; `VISIONOS` es el que yt-dlp usa cuando no dispone de él. Contrapartida: YouTube exige PoToken a algunos según la temporada, y entonces rechaza la descarga con un 403. Por eso la app los prueba en cadena y comprueba cada dirección antes de usarla.

**Suscripciones por RSS.** La pestaña «Vídeos» de un canal pesa cientos de KB; el RSS, unos pocos y trae la fecha exacta. Con Shorts ocultos se pide la lista `UULF…` del canal, que solo contiene vídeos normales.

## Envío desde el celular

Tres piezas, como en una tele con la app oficial:

1. **SSDP** (`DialTask`, UDP 1900). La app de YouTube del celular envía `M-SEARCH` buscando `urn:dial-multiscreen-org:service:dial:1`; la tele responde con `LOCATION: http://IP:9087/dd.xml`. La Roku ya está unida al grupo multicast por su propio servicio, así que basta con escuchar en el puerto (con `SetReuseAddr`). Solo se responde a IP privadas, como mucho 3 veces cada 5 s por equipo.
2. **DIAL** (`DialTask`, HTTP). `GET /dd.xml` devuelve la descripción y la cabecera `Application-URL: http://IP:9087/apps`. `GET /apps/YouTube` devuelve el estado `running` y, si ya hay sesión, `screenId` y `loungeToken` en `additionalData`. `POST /apps/YouTube` trae `pairingCode`: la tele lo registra en YouTube (`pairing/register_pairing_code`) de forma asíncrona y responde `201 Created`. `DELETE /apps/YouTube/run` cierra el vídeo. Se rechazan peticiones con `Origin` de páginas web (salvo youtube.com) o con un `Host` que no sea la IP de la tele.
3. **Lounge** (`LoungeTask`, HTTPS con YouTube; protocolo BrowserChannel):
   - `pairing/generate_screen_id` (una vez; se guarda) y `pairing/get_lounge_token_batch`.
   - `POST bc/bind` con `count=0` abre la sesión; las órdenes `c` y `S` traen `SID` y `gsessionid`.
   - `GET bc/bind?RID=rpc&CI=1&TYPE=xmlhttp&AID=…` espera hasta ~30 s y devuelve bloques `<longitud>\n<json>` con órdenes (`setPlaylist`, `updatePlaylist`, `play`, `pause`, `seekTo`, `next`, `previous`, `stopVideo`, `getNowPlaying`, `remoteConnected`…).
   - La tele informa con `POST bc/bind` (`req0__sc=nowPlaying`, `onStateChange`, `onHasPreviousNextChanged`), **de uno en uno**; los que se acumulan mientras tanto se juntan y solo cuenta el último de cada tipo.
   - Errores: 401 → token nuevo; 400/404/410 («Unknown SID») → sesión nueva; tres esperas seguidas sin órdenes nuevas → sesión nueva. Entre intentos, esperas de 1 s a 30 s con algo de azar. Mientras se quiera la sesión, no se rinde.
   - La longitud de los bloques se lee en bytes y, si así no da JSON válido, en caracteres.

`MainScene` convierte las órdenes en acciones: abre el vídeo (con su segundo inicial), mantiene la cola (`ids`, posición, `listId`), pasa pausa/avance al reproductor y, al terminar un vídeo de la cola, sigue el siguiente. `PlayerView` emite su estado (`caststate`) y la escena lo reenvía a la sesión con los datos de la cola.

La sesión solo se abre cuando un celular busca la tele, al pedir un código o si hay celulares vinculados; sin ellos, se cierra tras 15 min sin actividad (nunca con un vídeo en curso o un celular conectado). Un celular queda «vinculado» solo si se conecta en la hora siguiente a generar un código.

**Por qué el celular solo ve la app abierta.** Una app instalada en modo desarrollador no puede registrar un nombre DIAL en el servidor de la propia Roku (puerto 8060), que es el que permite al celular abrir una app cerrada. Por eso YT Clean lleva su propio servidor, que solo existe mientras la app está abierta. La app YT Clean de Android (0.11.0+) primero busca ese servidor (`GET /ytclean`) y, si la app está abierta, le manda el vídeo con `POST /ytclean/play` (`v=ID&t=SEGUNDOS`), sin pasar por el puerto 8060; si está cerrada, usa ECP (`/launch/dev?contentId=…`), que sí la abre pero depende del ajuste «Control por aplicaciones móviles» de la Roku.

**Límite conocido.** El `ctt` que algunos celulares envían con `setPlaylist` (credencial de su cuenta para vídeos con restricción de edad o privados) se ignora: YT Clean no usa cuentas.

## Reproducción

`YtPlayer` devuelve una lista ordenada de fuentes ya comprobadas (una petición `HEAD` a cada dirección; las que YouTube rechaza se descartan) y `PlayerView` las prueba una a una. Si el nodo `Video` da error, «termina» sin haber mostrado nada o no arranca en 30 s, pasa a la siguiente y, agotadas, al siguiente cliente. Si ninguna funciona, muestra qué se intentó.

1. **DASH**: vídeo H.264 y audio AAC por separado, hasta la calidad elegida. Con dos opciones de la misma altura se prefiere la de 30 fps; del audio, la pista original (no doblada).
2. **HLS**: la lista adaptativa de YouTube. Es la única fuente en los directos.
3. **MP4**: archivo único de 360p.

Solo H.264 + AAC porque es lo que decodifica cualquier Roku; VP9 y AV1 dependen del modelo.

**El servidor local.** La Roku reproduce HLS desde un archivo, pero DASH no: el manifiesto tiene que llegar por HTTP. `DashServerTask` escucha en `127.0.0.1` (puertos 8087–8096) y responde a cualquier GET con el último manifiesto generado. No es accesible desde fuera de la tele.

## Estado local

Todo va al registro de la app (`roRegistrySection "ytclean"`), que admite 16 KB en total. Por eso cada vídeo se guarda reducido (ID, título recortado a 60 caracteres, canal, duración, y en el historial el segundo visto y la duración; la miniatura se deduce del ID) y hay topes: 30 guardados, 40 canales, 15 de historial, 12 búsquedas. Si una escritura no cabe, se recorta el historial a 5 vídeos y se reintenta. El progreso se guarda al pausar, al cerrar, al terminar y cada 2 minutos.

Los ajustes llevan versión (`v`). La 0.2 abre en «Vistos recientemente» con el historial activado; a quien actualiza desde 0.1.x (historial desactivado por defecto) se le pregunta una vez en vez de cambiarlo sin avisar.

Las claves de los objetos propios van en minúsculas a propósito: BrightScript trata distinto las mayúsculas según cómo se cree el objeto, y así el código se comporta igual antes y después de pasar por JSON.

## Interfaz

- Resolución de diseño HD (1280×720); la Roku escala a 1080p.
- `MainScene` mantiene una pila de pantallas. Cada pantalla tiene un campo `active` (recibe el foco) y otro `action` (pide algo a la escena: reproducir, abrir canal, mostrar acciones…).
- Los diálogos son los del sistema (`StandardKeyboardDialog`, `StandardMessageDialog`). La acción elegida se ejecuta cuando el diálogo ya se cerró, para no pelear por el foco.
- Toda la red corre en nodos `Task`; cada respuesta lleva el número de su petición y las que llegan tarde se descartan.

## Qué queda fuera a propósito

- Descargas, MP3 y reproducción en segundo plano: no tienen equivalente en una Roku.
- Abrir YT Clean cerrada desde la app de YouTube del celular: requiere registro en la tienda de Roku.
- Listas de reproducción de YouTube y cola: pendientes.
- Comentarios, recomendaciones, tendencias e inicio de sesión: fuera por diseño, como en la app Android.

## Filtros de búsqueda (0.3)

`SearchParams` codifica los filtros en el campo `params` de `/youtubei/v1/search`: un protobuf en Base64 (campo 1, orden: 3 = vistas; campo 2, filtros: 1 fecha 1-5, 2 tipo 1 vídeo / 2 canal / 3 lista, 3 duración 1 corta / 3 media / 2 larga, 8 directo). YouTube retiró el orden por fecha (2) en 2025: «Más recientes» se pide como relevancia, se leen 3 páginas y se ordena en la tele por la fecha del resultado (`SearchSortByAge`). Como «Última hora» y «Hoy» dejan pasar resultados antiguos, `YtFilterResults` los vuelve a filtrar (`SearchKeepByDate`) y quita lo que no es del tipo pedido. Los resultados llevan `kind` (`video`, `channel`, `playlist`): los canales abren `ChannelView` con `channel` y las listas con `playlist` (browse `VL` + id). Las mezclas (`RD…`) se descartan.
