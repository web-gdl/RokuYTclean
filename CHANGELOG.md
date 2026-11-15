# Novedades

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
