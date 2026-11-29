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
app/source/Store.brs            ajustes, guardados, suscripciones e historial en el registro
app/source/Http.brs             peticiones HTTP (una, o varias en paralelo)
app/source/Search.brs           filtros de búsqueda (protobuf «params»), orden por fecha propio, lista de sugerencias
app/source/Innertube.brs        búsqueda, canal, lista, sugerencias, flujos, RSS de suscripciones, SponsorBlock
app/source/Dash.brs             manifiesto DASH a partir de los formatos de YouTube

app/components/MainScene        pila de pantallas, diálogos, avisos, enlaces directos
app/components/HomeView         menú lateral, barra de búsqueda con vistos recientemente y filtros, cuadrículas y ajustes
app/components/SearchView       teclado de la Roku, búsquedas recientes y sugerencias
app/components/ChannelView      vídeos de un canal o de una lista de reproducción
app/components/PlayerView       nodo Video, cadena de fuentes, SponsorBlock
app/components/VideoGrid        cuadrícula con paginación; VideoItem es la tarjeta
app/components/ApiTask          hilo de red: una operación por tarea
app/components/DashServerTask   servidor HTTP mínimo en 127.0.0.1
```

## Acceso a YouTube

| Operación | Petición |
|---|---|
| Buscar | `POST youtubei/v1/search` como cliente `WEB`, con los filtros en `params` (ver abajo) |
| Sugerencias | `GET suggestqueries-clients6.youtube.com/complete/search?client=youtube&ds=yt&xhr=t&ie=utf-8&oe=utf-8` |
| Vídeos de una lista | `POST youtubei/v1/browse` con `browseId` = `VL` + ID de la lista |
| Vídeos de un canal | `POST youtubei/v1/browse` con la pestaña «Vídeos» |
| Flujos de un vídeo | `POST youtubei/v1/player` como `VISIONOS` y, si falla, `IOS`, `ANDROID_VR` y `ANDROID` |
| Suscripciones | RSS público `feeds/videos.xml`, hasta 6 canales en paralelo |
| SponsorBlock | `sponsor.ajay.app/api/skipSegments/<4 caracteres del SHA-256>` |

**Lectura de respuestas.** En vez de seguir rutas fijas del JSON, `YtCollect` recorre toda la respuesta y recoge cualquier `videoRenderer`, `lockupViewModel` o equivalente y el testigo de continuación, estén donde estén. Un cambio de maquetación de YouTube no rompe la búsqueda mientras conserve esos bloques.

**Por qué esos clientes.** Los clientes web de YouTube exigen ejecutar el JavaScript del reproductor (firma y parámetro `n`) y un PoToken generado en un navegador. Una Roku no puede hacer ninguna de las dos cosas. Los clientes de aplicación (`VISIONOS`, `IOS`, `ANDROID_VR`, `ANDROID`) entregan direcciones directas sin JavaScript; `VISIONOS` es el que yt-dlp usa cuando no dispone de él. Contrapartida: YouTube exige PoToken a algunos según la temporada, y entonces rechaza la descarga con un 403. Por eso la app los prueba en cadena y comprueba cada dirección antes de usarla.

**Suscripciones por RSS.** La pestaña «Vídeos» de un canal pesa cientos de KB; el RSS, unos pocos y trae la fecha exacta. Con Shorts ocultos se pide la lista `UULF…` del canal, que solo contiene vídeos normales.

## Filtros de búsqueda

YouTube recibe los filtros en el campo `params` de la búsqueda: un mensaje protobuf pequeño en Base64. Lo genera `SearchParams` en `Search.brs`, sin bibliotecas: Base64 y UTF-8 son propios, para poder probarlos fuera de la Roku.

| Campo | Valores |
|---|---|
| 1 orden | 0 relevancia · 3 número de vistas |
| 2.1 fecha | 1 última hora · 2 hoy · 3 semana · 4 mes · 5 año |
| 2.2 tipo | 1 vídeo · 2 canal · 3 lista |
| 2.3 duración | 1 menos de 4 min · 3 de 4 a 20 min · 2 más de 20 min |
| 2.8 en directo | 1 |

La prueba de contrato (`tests/live/contrato.mjs`) comprobó el 29-nov-2026 que todos funcionan.

**Ordenar por fecha (campo 1 = 2):** YouTube ya no lo aplica (lo quitó en 2025) y devuelve resultados de varios años mezclados. Por eso «Más recientes» es propio de la app: `YtSearch` pide 3 páginas por relevancia, aplica los filtros y las ordena por fecha en la tele con `SearchSortByAge`, que lee el texto «hace 3 horas» / «3 hours ago».

Además, `YtFilterResults` descarta lo que no es del tipo pedido y lo que cae fuera del rango de fecha, porque YouTube cuela algún resultado (sobre todo con «Última hora»). Si una página queda casi vacía, `VideoGrid` pide la siguiente sola, como mucho 4 veces seguidas.

## Reproducción

`YtPlayer` devuelve una lista ordenada de fuentes ya comprobadas (una petición `HEAD` a cada dirección; las que YouTube rechaza se descartan) y `PlayerView` las prueba una a una. Si el nodo `Video` da error, «termina» sin haber mostrado nada o no arranca en 30 s, pasa a la siguiente y, agotadas, al siguiente cliente. Si ninguna funciona, muestra qué se intentó.

1. **DASH**: vídeo H.264 y audio AAC por separado, hasta la calidad elegida. Con dos opciones de la misma altura se prefiere la de 30 fps; del audio, la pista original (no doblada).
2. **HLS**: la lista adaptativa de YouTube. Es la única fuente en los directos.
3. **MP4**: archivo único de 360p.

Solo H.264 + AAC porque es lo que decodifica cualquier Roku; VP9 y AV1 dependen del modelo.

**El servidor local.** La Roku reproduce HLS desde un archivo, pero DASH no: el manifiesto tiene que llegar por HTTP. `DashServerTask` escucha en `127.0.0.1` (puertos 8087–8096) y responde a cualquier GET con el último manifiesto generado. No es accesible desde fuera de la tele.

## Estado local

Todo va al registro de la app (`roRegistrySection "ytclean"`), que admite 16 KB en total. Por eso cada vídeo se guarda reducido (ID, título recortado, canal, duración; la miniatura se deduce del ID) y hay topes: 40 guardados, 40 canales, 15 de historial y 20 búsquedas.

`StoreWrite` suma lo que ocupan todas las claves en bytes UTF-8 (`roByteArray` en la Roku) y no deja pasar de 15 500. El historial y las búsquedas se recortan por lo más antiguo; guardados, canales y ajustes hacen sitio quitando primero búsquedas y después historial antiguos. Si aun así no cabe, la escritura no se hace y la app lo avisa. En el peor caso con textos ASCII y todo lleno se ocupan 15 346 bytes (lo mide una prueba).

Las claves de los objetos propios van en minúsculas a propósito: BrightScript trata distinto las mayúsculas según cómo se cree el objeto, y así el código se comporta igual antes y después de pasar por JSON.

## Interfaz

- Resolución de diseño HD (1280×720); la Roku escala a 1080p.
- `MainScene` mantiene una pila de pantallas. Cada pantalla tiene un campo `active` (recibe el foco) y otro `action` (pide algo a la escena: reproducir, abrir canal, mostrar acciones…).
- Los diálogos son los del sistema (`StandardKeyboardDialog`, `StandardMessageDialog`). La acción elegida se ejecuta cuando el diálogo ya se cerró, para no pelear por el foco.
- Toda la red corre en nodos `Task`; cada respuesta lleva el número de su petición y las que llegan tarde se descartan.

## Qué queda fuera a propósito

- Descargas, MP3 y reproducción en segundo plano: no tienen equivalente en una Roku.
- Cola de reproducción y reproducción continua de una lista: pendientes (las listas se abren y se ven vídeo a vídeo).
- Comentarios, recomendaciones, tendencias e inicio de sesión: fuera por diseño, como en la app Android.
