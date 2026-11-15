# Uso

## Pantalla principal

A la izquierda está el menú; a la derecha, el contenido de la sección elegida.

![Resultados de búsqueda](img/buscar.png)

| Sección | Qué muestra |
|---|---|
| **Buscar** | Los resultados de la última búsqueda. Pulsa **OK** para buscar. |
| **Suscripciones** | Los vídeos más recientes de los canales que sigues, del más nuevo al más antiguo. |
| **Guardados** | Los vídeos que has guardado. |
| **Historial** | Los últimos vídeos vistos, si lo activas en Ajustes. |
| **Ajustes** | Calidad, SponsorBlock, Shorts, historial, país y borrado de datos. |

## Control remoto

| Botón | En las listas | En el reproductor |
|---|---|---|
| **OK** | Reproduce el vídeo | Pausa o reanuda |
| **\*** | Abre las acciones del vídeo | — |
| **Flechas** | Mueven el foco; Izquierda vuelve al menú | Izquierda y Derecha avanzan o retroceden |
| **Atrás** | Vuelve al menú; en el menú, cierra la app | Cierra el vídeo |
| **Reproducir/Pausa** | Reproduce el vídeo enfocado | Pausa o reanuda |
| **Avance / Retroceso** | — | Avance y retroceso rápidos |

## Buscar

![Teclado de búsqueda](img/teclado.png)

Elige **Buscar**, pulsa **OK**, escribe y elige **Buscar**. Solo se busca al enviar: no hay sugerencias, tendencias ni recomendaciones. Si el control tiene micrófono, el teclado de la Roku admite dictado.

También puedes escribir un enlace de YouTube (`youtube.com/watch?v=…`, `youtu.be/…`, `/shorts/…`) o un ID de vídeo de 11 caracteres: se reproduce directamente.

Al llegar al final de la lista se cargan más resultados.

> El teclado es el del sistema de la Roku; su aspecto depende de la versión de Roku OS.

## Acciones de un vídeo

![Acciones de un vídeo](img/acciones.png)

Pulsa **\*** sobre cualquier vídeo:

- **Reproducir**
- **Guardar** / **Quitar de guardados**
- **Ir a** su canal
- **Suscribirse** / **Dejar de seguir**

## Reproductor

![Reproductor](img/reproductor.png)

Es el reproductor de la Roku, sin anuncios. Con SponsorBlock activado, al llegar a un tramo marcado se salta a su final y aparece un aviso («Se saltó: patrocinio»).

Si un formato falla, la app prueba el siguiente sola: primero vídeo y audio separados en la calidad elegida (DASH), luego la lista adaptativa de YouTube (HLS) y, por último, un MP4 de 360p. Agotados los formatos de un cliente de YouTube, prueba con el siguiente (hay cuatro). Mientras tanto, bajo «Cargando...» se ve en qué paso va.

### Si no se puede reproducir

La app no vuelve al menú por su cuenta: se queda en una pantalla con el motivo y la lista de lo que intentó. Desde ahí:

- **OK** abre el mismo vídeo en la app oficial de YouTube de la Roku (con anuncios), si está instalada.
- **Atrás** vuelve a la lista.

El mismo detalle queda en **Ajustes → Diagnóstico de la última reproducción**.

## Suscripciones

![Suscripciones](img/suscripciones.png)

Sigue un canal desde las acciones de cualquiera de sus vídeos. No hace falta cuenta: la lista vive en la tele. Las novedades se actualizan al entrar en la sección y, como mucho, cada 10 minutos. Máximo: 40 canales.

## Ajustes

![Ajustes](img/ajustes.png)

Pulsa **OK** sobre un ajuste para cambiarlo.

| Ajuste | Valores | Por defecto |
|---|---|---|
| Calidad máxima | 360p, 480p, 720p, 1080p | 720p |
| SponsorBlock | Activado / Desactivado | Activado |
| Shorts | Ocultos / Visibles | Ocultos |
| Historial | Activado / Desactivado | Desactivado |
| País o región del contenido | Automático, MX, ES, AR, CO, CL, PE, VE, EC, US | Automático (el de la Roku) |
| Borrar guardados, suscripciones e historial | Pide confirmación | — |
| Diagnóstico de la última reproducción | Muestra qué clientes y formatos se probaron y con qué resultado | — |

En una tele de 720p (como muchas de 32"), 720p es la opción adecuada: pedir 1080p solo gasta más red.

## Enviar un vídeo a la tele desde otro dispositivo

La app acepta enlaces directos por el protocolo de control de Roku (ECP, puerto 8060):

```bash
# Abre la app y reproduce el vídeo
curl -d '' "http://IP-DE-LA-TELE:8060/launch/dev?contentId=ID_DEL_VIDEO"

# Con la app ya abierta
curl -d '' "http://IP-DE-LA-TELE:8060/input?contentId=ID_DEL_VIDEO"
```

`contentId` admite el ID o el enlace completo del vídeo. Requiere **Configuración → Sistema → Configuración avanzada del sistema → Control por aplicaciones móviles** en «Predeterminado» o «Permisivo».
