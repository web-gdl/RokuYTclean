# YT Clean para Roku TV

**Vídeos de YouTube sin anuncios, sin cuenta y sin rastreo, en tu tele Roku.** Es la versión para Roku de la app Android [YT Clean](https://github.com/web-gdl/YTClean): busca y reproduce nada más instalarla, sin servidor, sin clave de API y sin iniciar sesión.

![YT Clean para Roku TV](docs/img/portada.png)

<p align="center">
  <a href="https://github.com/web-gdl/RokuYTclean/raw/main/dist/YTClean-Roku.zip"><b>⬇ Descargar YTClean-Roku.zip</b></a>
  &nbsp;·&nbsp; <a href="docs/instalacion.md">Cómo instalarlo</a>
  &nbsp;·&nbsp; Roku TV o reproductor Roku en modo desarrollador
</p>

**Versión 0.2.0** (29-nov-2026) · **vistos recientemente** al abrir la app, **búsqueda con sugerencias y búsquedas recientes**, y **filtros** por orden, fecha, tipo y duración. Ver [novedades](CHANGELOG.md).

> Las imágenes son ilustraciones de la interfaz con contenido de ejemplo (títulos y canales inventados), no capturas de vídeos reales.

## Qué hace

| | |
|---|---|
| 🕘 **Vistos recientemente** | Al abrir la app, debajo de la barra de búsqueda, los últimos vídeos que has visto. |
| 🔍 **Buscar** | Búsquedas recientes y sugerencias de YouTube mientras escribes (desactivables). Sin tendencias ni recomendaciones. También abre un enlace o ID de vídeo. |
| 🎛 **Filtros** | Ordenar (relevancia, más vistos, más recientes), fecha (de la última hora a este año), tipo (vídeos, directos, canales, listas) y duración. |
| ▶️ **Reproductor de la Roku** | Sin el reproductor de YouTube ni sus anuncios. Calidad máxima de 360p a 1080p, y directos. |
| ⏭ **SponsorBlock** | Salta patrocinios, autopromoción, recordatorios de suscripción y partes sin música. |
| 📺 **Suscripciones** | Sigue canales sin cuenta (solo en la tele) y consulta sus novedades por fecha. |
| 📚 **Guardados e historial** | Se quedan en la tele. El historial se puede desactivar o borrar en Ajustes. |
| 👤 **Canales** | Abre el canal de cualquier vídeo y recorre sus vídeos. |
| 🚫 **Shorts** | Ocultos por defecto; se pueden mostrar desde Ajustes. |
| 🌍 **País o región** | Elige de qué país es el contenido que muestra YouTube (automático por defecto). |
| 🔗 **Enlace directo** | Otra app de tu red puede mandar un vídeo a la tele con una petición ECP. |

<p align="center">
  <img src="docs/img/inicio.png" width="410" alt="Inicio con los vistos recientemente">
  <img src="docs/img/teclado.png" width="410" alt="Búsqueda con sugerencias y búsquedas recientes">
</p>
<p align="center">
  <img src="docs/img/buscar.png" width="410" alt="Resultados con filtros">
  <img src="docs/img/reproductor.png" width="410" alt="Reproductor con aviso de SponsorBlock">
</p>
<p align="center">
  <img src="docs/img/acciones.png" width="410" alt="Acciones de un vídeo">
  <img src="docs/img/suscripciones.png" width="410" alt="Suscripciones">
</p>

## Instalar

![Instalación en tres pasos](docs/img/instalar.png)

1. **Activa el modo desarrollador** en la Roku. Con el control, desde Inicio: `Inicio ×3, Arriba ×2, Derecha, Izquierda, Derecha, Izquierda, Derecha`. Anota la IP que muestra y elige una contraseña.
2. **Descarga** [`YTClean-Roku.zip`](https://github.com/web-gdl/RokuYTclean/raw/main/dist/YTClean-Roku.zip) en el ordenador. No lo descomprimas.
3. **Abre `http://IP-DE-LA-TELE`** en el navegador (usuario `rokudev` y tu contraseña), elige el ZIP en **Upload** y pulsa **Install with zip**.

La app se abre sola y queda en Inicio como «YT Clean». Una Roku solo admite una app de desarrollador a la vez: instalar esta sustituye a la que hubiera. Guía completa y solución de problemas en [docs/instalacion.md](docs/instalacion.md).

## Usar

| Botón | Qué hace |
|---|---|
| **OK** | Reproduce el vídeo enfocado. En la barra de búsqueda, abre la búsqueda; en un filtro, sus opciones. |
| **\*** | Acciones del vídeo: guardar, ir al canal, suscribirse. |
| **Izquierda / Atrás** | Vuelve al menú. Atrás en los resultados vuelve a los vistos recientemente; en el menú, cierra la app. |
| **Reproducir/Pausa, Avance, Retroceso** | Controles normales del reproductor de la Roku. |

Más detalle en [docs/uso.md](docs/uso.md).

## Estado

La app pasa la comprobación estática de BrightScript, la validación de los XML, 260 comprobaciones automáticas de la lógica (con respuestas reales de YouTube) y una prueba de mutaciones. Una prueba de contrato semanal comprueba contra YouTube real los filtros y las sugerencias. La interfaz y la búsqueda de la versión 0.1 funcionan en una Roku TV; **la pantalla de búsqueda y los filtros de la 0.2.0 aún no se han probado en un dispositivo**. **La reproducción depende de que YouTube acepte alguno de los clientes sin JavaScript** y todavía no está confirmada en un dispositivo real.

Si un vídeo no se reproduce, la app lo explica en pantalla en vez de volver al menú. Para informar del fallo, abre **Ajustes → Diagnóstico de la última reproducción**, haz una foto y [abre una incidencia](https://github.com/web-gdl/RokuYTclean/issues). Cómo leer ese diagnóstico: [docs/mantenimiento.md](docs/mantenimiento.md).

## Diferencias con la app Android

| | Android | Roku |
|---|---|---|
| Lenguaje | Kotlin | BrightScript + SceneGraph (una Roku no ejecuta APK, HTML ni JavaScript) |
| Extracción | NewPipeExtractor + PoToken | API InnerTube directa con clientes que no necesitan JavaScript ni PoToken |
| Reproductor | ExoPlayer | Nodo `Video` de la Roku |
| Datos locales | Sin límite práctico | 16 KB: 40 guardados, 40 canales, 15 de historial, 20 búsquedas |
| No incluido | — | Descargas, MP3, segundo plano, listas de reproducción y cola |

## Privacidad

- Sin anuncios, cuentas, analítica, telemetría ni identificadores propios. No hay ningún servidor de YT Clean.
- La tele habla directamente con YouTube: YouTube ve su IP y lo que consultas, sin cuenta ni cookies de sesión.
- Con SponsorBlock activado, `sponsor.ajay.app` recibe solo los 4 primeros caracteres del hash del ID del vídeo.
- Con las sugerencias activadas, YouTube recibe lo que escribes mientras escribes (sin cuenta ni cookies). Se desactivan en Ajustes.
- Guardados, suscripciones, historial y búsquedas recientes se quedan en la tele y se borran desde Ajustes.

Detalle en [docs/privacidad.md](docs/privacidad.md). Este acceso a YouTube no es conforme a sus condiciones de servicio. Es un proyecto personal, sin afiliación con YouTube, Google ni Roku.

## Cómo está hecho

![Arquitectura](docs/img/arquitectura.png)

| Parte | Dónde |
|---|---|
| Acceso a YouTube (búsqueda, canales, listas, sugerencias, flujos, RSS, SponsorBlock) | `app/source/Innertube.brs` |
| Filtros de búsqueda y lista de sugerencias | `app/source/Search.brs` |
| Manifiesto DASH generado en la tele | `app/source/Dash.brs` |
| Servidor local que entrega el manifiesto al reproductor | `app/components/DashServerTask` |
| Pantallas | `app/components/` (`MainScene`, `HomeView`, `SearchView`, `ChannelView`, `PlayerView`, `VideoGrid`) |
| Versiones de cliente de YouTube | `app/source/Config.brs` |

Más en [docs/arquitectura.md](docs/arquitectura.md). Si YouTube cambia y algo deja de funcionar: [docs/mantenimiento.md](docs/mantenimiento.md).

## Desarrollo

```bash
cd tools && npm ci && cd ..
tools/node_modules/.bin/bsc --project bsconfig.json   # comprobación estática
node tests/check-xml.mjs                              # nodos y campos de los XML
tests/run.sh                                          # pruebas de la lógica, sin Roku
python3 tests/mutate.py                               # prueba de mutaciones (lenta)
tests/live/run.sh                                     # contrato con YouTube real (necesita internet)
scripts/package.sh                                    # crea dist/YTClean-Roku.zip
```

Ver [docs/desarrollo.md](docs/desarrollo.md).

## Documentación

- [Instalación](docs/instalacion.md)
- [Uso](docs/uso.md)
- [Arquitectura](docs/arquitectura.md)
- [Mantenimiento](docs/mantenimiento.md)
- [Privacidad](docs/privacidad.md)
- [Desarrollo](docs/desarrollo.md)
- [Novedades](CHANGELOG.md)

## Licencia

Dominio público ([Unlicense](LICENSE)). El código es propio; no incorpora NewPipeExtractor ni código de otros proyectos.
