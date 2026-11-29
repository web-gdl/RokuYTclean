# Novedades

## 0.2.0 — 29-nov-2026

Búsqueda nueva, historial al abrir y filtros.

- **Vistos recientemente al abrir la app.** «Buscar» muestra una barra de búsqueda y, debajo, los últimos vídeos reproducidos. El historial pasa a venir **activado** (solo en la tele); un aviso único lo explica y deja desactivarlo. Desactivado, no se guarda ni se muestra.
- **Pantalla de búsqueda** con el teclado de la Roku, **búsquedas recientes** (hasta 20; \* para quitar una) y **sugerencias de YouTube** mientras escribes. Las sugerencias se desactivan en Ajustes y no se piden para enlaces ni ID. Un ID suelto ofrece «Reproducir el vídeo» o «Buscar».
- **Filtros** en los resultados:
  - **Ordenar:** relevancia, más vistos o más recientes. YouTube dejó de ordenar por fecha en 2025: «Más recientes» ordena en la tele los 60 resultados más relevantes.
  - **Fecha:** de la última hora a este año.
  - **Tipo:** vídeos, en directo, canales o listas.
  - **Duración.**
  - Todos comprobados contra YouTube real.
- **Canales y listas de reproducción** en los resultados (también las listas tipo «show»), con su propia pantalla. Los directos se marcan aunque YouTube solo lo indique con una insignia.
- Si los filtros dejan una página casi vacía, se pide la siguiente sola. Y si YouTube cuela resultados fuera del rango de fecha, se descartan.
- **Espacio del registro (16 KB):**
  - Se controla el total.
  - Historial y búsquedas ceden espacio a guardados y canales.
  - La app avisa cuando no cabe algo, en vez de fallar en silencio.
- «Quitar del historial» en las acciones de un vídeo y «Borrar historial y búsquedas recientes» en Ajustes.
- Tarjetas más compactas: canal, vistas y fecha en una línea.

Calidad:

- 260 comprobaciones automáticas, con respuestas reales de YouTube.
- Prueba de contrato semanal contra YouTube en GitHub Actions.
- Validación de nodos y campos de los XML.
- Prueba de mutaciones.
- Dos revisiones independientes.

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
