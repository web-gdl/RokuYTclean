# Novedades

## 0.3.0 — 30-nov-2026

**Nuevo**

- **Filtros en la búsqueda.** Bajo el cuadro de búsqueda: **Ordenar** (relevancia, más vistos, más recientes), **Fecha** (última hora a este año), **Tipo** (vídeos, en directo, canales, listas) y **Duración**. Los resultados se recargan al elegir; el filtro activo se ve resaltado.
- **Canales y listas en los resultados**, con su tarjeta (avatar del canal, número de vídeos de la lista, insignias CANAL / LISTA / EN DIRECTO). Las listas se abren en su propia pantalla.
- **Cuadro de búsqueda en Inicio**, encima de «Vistos recientemente», con el foco directo en el último vídeo visto.
- Menú **\*** según el tipo: «Abrir el canal» / «Abrir la lista»; «Ir a…» no aparece dentro del mismo canal.

**Cambios**

- «Más recientes» se ordena en la tele (YouTube retiró el orden por fecha en 2025) y «Fecha» se vuelve a comprobar en la tele, porque YouTube deja pasar resultados fuera de rango.
- Si un filtro deja una página casi vacía, la app pide sola las siguientes (hasta 4) en vez de mostrar «sin resultados».
- Tarjetas con canal, vistas y fecha en una sola línea.

**Calidad**

- Prueba de contrato semanal contra YouTube real (`.github/workflows/contrato-youtube.yml`): valores de cada filtro, formato de las respuestas y sugerencias.
- Pruebas del analizador con respuestas reales capturadas (canal, lista, «show», directo, vídeo), ~310 comprobaciones.
- Prueba de mutaciones (`tests/mutate.py`, 18/18 detectadas) y comprobación de nodos y campos de los XML (`tests/check-xml.mjs`), ambas en CI.

## 0.2.1 — 30-nov-2026

**Corregido**

- **«Enviar a Roku» desde YT Clean para Android fallaba** con «failed to connect to … (port 8060)» cuando la Roku tenía limitado o desactivado el control por apps móviles, o había cambiado de IP. Ahora, con YT Clean abierta en la tele, el celular le manda el vídeo **directo a su servidor** (`POST /ytclean/play`, puerto 9087), sin pasar por el 8060. Necesita YT Clean para Android **0.11.0** o posterior.

**Nuevo**

- `GET /ytclean`: la app responde quién es (nombre, versión), para que el celular la encuentre.

## 0.2.0 — 29-nov-2026

**Nuevo**

- **Vistos recientemente al abrir.** La app abre en Inicio con los últimos 15 vídeos vistos y el foco en el más reciente. Barra de progreso en cada miniatura y **seguir donde lo dejaste** (aviso «Continuando desde…»; **\*** → «Ver desde el principio»). Los directos no se reanudan.
- **Búsqueda nueva.** Pantalla propia con teclado, **búsquedas recientes** (12, en la tele, se quitan con **\***) y **sugerencias** de YouTube mientras escribes (1 s tras la última tecla; no se envían enlaces ni ID). «Teclado completo» para enlaces e ID de vídeo.
- **Enviar desde el celular (DIAL + Lounge).** Con YT Clean abierta, la app de YouTube del celular la ve en **Transmitir**: el vídeo se ve sin anuncios y el celular controla pausa, posición, cola, siguiente/anterior y detener. También **Vincular con código de TV** (permanente) y **Desvincular los celulares**.
- **App YT Clean de Android:** cambio preparado para que «Enviar a Roku» abra YT Clean en la tele (con ECP) y siga en el mismo punto; se publica en su repositorio.
- Ajustes: historial de vídeos, historial de búsquedas, sugerencias, recibir del celular, vincular/desvincular, borrar solo el historial. Diagnóstico ampliado con el estado del envío.
- `scripts/probar-dial.py`: comprueba desde un ordenador que la tele responde como la verá el celular.

**Cambios**

- El historial viene **activado** en instalaciones nuevas. Al actualizar desde 0.1.x con el historial desactivado, la app **pregunta una vez** antes de activarlo.
- Guardados: máximo 30 (antes 40) y títulos de hasta 60 caracteres, para no llenar los 16 KB del registro. Si algo no cabe, se recorta el historial y se avisa.
- Enlaces directos (ECP): admiten `&t=SEGUNDOS`; se ignora un `contentId` que no sea un vídeo.
- El servidor interno del manifiesto responde también a `HEAD`.

**Calidad**

- Pruebas con el intérprete brs-engine (registro real, `roByteArray`), ~200 comprobaciones.
- Prueba de punta a punta del envío desde el celular en el simulador, contra un servidor Lounge falso.
- Capturas de la documentación generadas con la app real en el simulador.
- Revisión independiente en tres rondas (protocolo, ejecución en Roku, seguridad/privacidad). Entre lo corregido: el servidor DIAL rechaza páginas web y nombres que no son la IP de la tele, no se bloquea y cierra conexiones colgadas; la sesión con YouTube no se rinde, detecta respuestas atascadas, envía de uno en uno y no se cierra con un vídeo en curso; la lista de vídeos enviados conserva la posición al cambiar la cola.


## 0.1.1 — 15-nov-2026

Corrige que, al reproducir, la app mostrara «Cargando...» y volviera al menú sin reproducir ni avisar.

- Si el reproductor «termina» sin haber mostrado nada (YouTube rechazó los fragmentos), ya no se toma por un vídeo acabado: se prueba la fuente siguiente.
- Cada fuente (DASH, HLS, MP4) se comprueba con una petición real antes de reproducirla, y el servidor local del manifiesto también. Las rechazadas se descartan en el acto.
- Cuatro clientes de YouTube en cadena en vez de dos: `VISIONOS`, `IOS`, `ANDROID_VR` y `ANDROID`.
- Límite de 30 s por fuente: si no arranca, se pasa a la siguiente.
- El reproductor envía el `User-Agent` del cliente también en los metadatos del contenido.
- Si nada funciona, la app se queda en una pantalla que explica qué se intentó, con la opción de abrir el vídeo en la app oficial de YouTube de la Roku.
- **Ajustes → Diagnóstico de la última reproducción** muestra el detalle para poder informar del fallo.

## 0.1.0 — 15-nov-2026

Primera versión de YT Clean para Roku TV, adaptada de la app Android [YT Clean](https://github.com/web-gdl/YTClean).

- Búsqueda solo al enviar, con desplazamiento infinito; acepta enlaces e ID de vídeo.
- Reproductor de la Roku sin anuncios: DASH (H.264 + AAC) hasta la calidad elegida, HLS para directos y MP4 360p de reserva.
- SponsorBlock (patrocinios, autopromoción, recordatorios de suscripción y partes sin música).
- Suscripciones sin cuenta, guardados e historial opcional, todo en la tele.
- Pantalla de canal, Shorts ocultos por defecto y país o región del contenido.
- Enlace directo por ECP (`/launch/dev?contentId=ID`).

Pendiente de probar en un dispositivo real: ver «Estado» en el [README](README.md).
