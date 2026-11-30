# YT Clean para Roku TV

**Vídeos de YouTube sin anuncios y sin cuenta, en tu tele Roku.** Es la versión para Roku de la app Android [YT Clean](https://github.com/web-gdl/YTClean): busca y reproduce nada más instalarla, sin servidor propio, sin clave de API y sin iniciar sesión. Y ahora también **recibe vídeos desde el celular**, como la app oficial.

![YT Clean para Roku TV](docs/img/portada.png)

<p align="center">
  <a href="https://github.com/web-gdl/RokuYTclean/raw/main/dist/YTClean-Roku.zip"><b>⬇ Descargar YTClean-Roku.zip</b></a>
  &nbsp;·&nbsp; <a href="docs/instalacion.md">Cómo instalarlo</a>
  &nbsp;·&nbsp; <a href="docs/enviar-desde-el-celular.md">Enviar desde el celular</a>
  &nbsp;·&nbsp; Roku TV o reproductor Roku en modo desarrollador
</p>

**Versión 0.3.0** (30-nov-2026) · filtros de búsqueda (orden, fecha, tipo, duración), canales y listas en los resultados, además de «Vistos recientemente» al abrir, sugerencias, historial de búsquedas envío desde el celular y, desde 0.2.1, «Enviar a Roku» de YT Clean para Android directo a la app abierta. Ver [novedades](CHANGELOG.md).

> Las capturas son de la app real ejecutada en el simulador [brs-engine](https://github.com/lvcabral/brs-engine), con títulos, canales y miniaturas de ejemplo (inventados). La del reproductor y los diagramas son ilustraciones.

## Qué hace

| | |
|---|---|
| 🕘 **Vistos recientemente** | La app abre en los últimos vídeos que viste, con barra de progreso. OK sigue donde lo dejaste. |
| 🔍 **Buscar** | Teclado con **sugerencias** mientras escribes y tus **búsquedas recientes**. Sin tendencias ni recomendaciones. |
| 📱 **Enviar desde el celular** | Con YT Clean abierta, la app de YouTube del celular la ve en **Transmitir**; el celular controla pausa, avance y la cola. También con **código de TV**. |
| ▶️ **Reproductor de la Roku** | Sin el reproductor de YouTube ni sus anuncios. Calidad máxima de 360p a 1080p, y directos. |
| ⏭ **SponsorBlock** | Salta patrocinios, autopromoción, recordatorios de suscripción y partes sin música. |
| 📺 **Suscripciones** | Sigue canales sin cuenta (solo en la tele) y consulta sus novedades por fecha. |
| 📚 **Guardados** | Hasta 30 vídeos, en la tele. |
| 🚫 **Shorts** | Ocultos por defecto; se pueden mostrar desde Ajustes. |
| 🌍 **País o región** | Elige de qué país es el contenido que muestra YouTube (automático por defecto). |

<p align="center">
  <img src="docs/img/inicio.png" width="410" alt="Vistos recientemente al abrir la app">
  <img src="docs/img/buscar.png" width="410" alt="Búsqueda con sugerencias y búsquedas recientes">
</p>
<p align="center">
  <img src="docs/img/acciones.png" width="410" alt="Seguir viendo o ver desde el principio">
  <img src="docs/img/codigo-tv.png" width="410" alt="Código de TV para vincular un celular">
</p>

## Instalar

![Instalación en tres pasos](docs/img/instalar.png)

1. **Activa el modo desarrollador** en la Roku. Con el control, desde Inicio: `Inicio ×3, Arriba ×2, Derecha, Izquierda, Derecha, Izquierda, Derecha`. Anota la IP que muestra y elige una contraseña.
2. **Descarga** [`YTClean-Roku.zip`](https://github.com/web-gdl/RokuYTclean/raw/main/dist/YTClean-Roku.zip) en el ordenador. No lo descomprimas.
3. **Abre `http://IP-DE-LA-TELE`** en el navegador (usuario `rokudev` y tu contraseña), elige el ZIP en **Upload** y pulsa **Install with zip** (o **Replace with zip** para actualizar).

Al actualizar se conservan guardados, suscripciones y ajustes. Si venías de 0.1.x con el historial desactivado, la app te pregunta una vez si quieres activarlo. Guía completa en [docs/instalacion.md](docs/instalacion.md).

## Enviar un vídeo desde el celular

![Enviar desde el celular](docs/img/celular.png)

1. Abre **YT Clean en la tele** (el celular solo la ve mientras está abierta).
2. En la **app de YouTube** del celular, en la misma Wi-Fi, toca **Transmitir** y elige **«YT Clean (nombre de tu Roku)»**.
3. El vídeo se ve en la tele sin anuncios; pausa, avanza o añade vídeos a la cola desde el celular.

Sin la misma red, o si el celular no la encuentra: **Ajustes → Vincular un celular con código de TV**. Desde la **app YT Clean de Android**, «Enviar a Roku» abre YT Clean en la tele aunque esté cerrada (requiere la versión de la app con ese cambio). Detalles y solución de problemas en [docs/enviar-desde-el-celular.md](docs/enviar-desde-el-celular.md).

## Usar

| Botón | Qué hace |
|---|---|
| **OK** | Reproduce el vídeo enfocado (siguiendo donde lo dejaste). En «Buscar», abre la búsqueda. |
| **\*** | Acciones del vídeo: ver desde el principio, guardar, ir al canal, suscribirse. |
| **Reproducir/Pausa** | En la búsqueda, busca lo escrito. |
| **Izquierda / Atrás** | Vuelve al menú. Atrás en el menú cierra la app. |

Más detalle en [docs/uso.md](docs/uso.md).

## Estado

- **Comprobado automáticamente:** análisis estático de BrightScript, 200 comprobaciones de la lógica, la app completa ejecutada y manejada con el control en el simulador brs-engine sin errores, y una prueba de punta a punta del envío desde el celular contra un servidor Lounge falso (vídeo recibido, cola, «siguiente», detener, token caducado, sesión perdida).
- **Revisado** por tres revisiones independientes (protocolo, ejecución en Roku y seguridad/privacidad) en tres rondas; todo lo encontrado está corregido o documentado como límite.
- **Pendiente de confirmar en una Roku real:** la reproducción (depende de que YouTube acepte alguno de los clientes sin JavaScript) y la parte de red local del envío (SSDP en el puerto 1900). Para comprobar esto último desde un ordenador: `python3 scripts/probar-dial.py`.

Si algo falla, mira **Ajustes → Diagnóstico de reproducción y envío** y [abre una incidencia](https://github.com/web-gdl/RokuYTclean/issues) con una foto.

## Privacidad, en corto

- Sin anuncios, cuentas, analítica ni servidor de YT Clean. Historial, búsquedas, guardados y suscripciones se quedan en la tele y se borran desde Ajustes.
- Las **sugerencias** envían a Google lo que escribes en el buscador (tras 1 s sin teclear). Se desactivan en Ajustes.
- **Recibir del celular** abre una sesión con YouTube cuando un celular busca la tele o vinculas uno con código, y deja un pequeño servidor en la red local mientras la app está abierta. Se desactiva en Ajustes.

Todo el detalle en [docs/privacidad.md](docs/privacidad.md). Este acceso a YouTube no es conforme a sus condiciones de servicio. Proyecto personal, sin afiliación con YouTube, Google ni Roku.

## Cómo está hecho

![Arquitectura](docs/img/arquitectura.png)

Una app Roku nativa (BrightScript + SceneGraph) que habla directamente con YouTube. Ver [docs/arquitectura.md](docs/arquitectura.md); si YouTube cambia algo, [docs/mantenimiento.md](docs/mantenimiento.md).

## Desarrollo

```bash
cd tools && npm ci && cd ..
tools/node_modules/.bin/bsc --project bsconfig.json   # comprobación estática
tests/run.sh                                          # pruebas de la lógica
tests/e2e_cast.sh robustez                            # envío desde el celular, de punta a punta
scripts/package.sh                                    # crea dist/YTClean-Roku.zip
```

Ver [docs/desarrollo.md](docs/desarrollo.md).

## Documentación

- [Instalación](docs/instalacion.md) · [Uso](docs/uso.md) · [Enviar desde el celular](docs/enviar-desde-el-celular.md)
- [Privacidad](docs/privacidad.md) · [Arquitectura](docs/arquitectura.md) · [Mantenimiento](docs/mantenimiento.md) · [Desarrollo](docs/desarrollo.md)
- [Novedades](CHANGELOG.md)

## Licencia

Dominio público ([Unlicense](LICENSE)). El código es propio; no incorpora NewPipeExtractor, Playlet ni código de otros proyectos (el protocolo de envío se implementó a partir de su comportamiento observable).
