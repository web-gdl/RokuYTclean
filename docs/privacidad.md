# Privacidad

## Qué no hay

- Anuncios, cuentas, analítica, telemetría, píxeles ni identificadores propios.
- Servidor de YT Clean: no existe.
- Cookies: la app no las guarda ni las envía.

## Con quién habla la tele

| Destino | Cuándo | Qué recibe |
|---|---|---|
| `www.youtube.com` | Al buscar, abrir un canal, reproducir o actualizar suscripciones | La IP de la tele y lo que consultas, sin cuenta |
| `*.googlevideo.com` | Al reproducir (y al comprobar antes cada fuente) | La IP de la tele y el vídeo que se descarga |
| `i.ytimg.com` | Al mostrar listas | La IP de la tele y las miniaturas pedidas |
| `suggestqueries-clients6.youtube.com` | Al escribir en la búsqueda, con las sugerencias activadas (0,35 s después de la última tecla) | La IP de la tele, el idioma y el país, y el texto que estás escribiendo (también si luego no buscas). Sin cuenta ni cookies. Los enlaces e ID de vídeo no se envían. |
| `sponsor.ajay.app` | Al reproducir, con SponsorBlock activado | La IP de la tele y los 4 primeros caracteres del SHA-256 del ID del vídeo, que comparten muchos vídeos |
| `127.0.0.1` | Al reproducir | Nada sale de la tele: es el servidor interno del manifiesto |

Ninguna de estas conexiones es anónima: quien atiende la petición ve la IP de tu red.

YouTube devuelve un identificador de visitante en la primera búsqueda; la app lo reenvía en las peticiones siguientes de esa sesión, porque sin él YouTube rechaza más reproducciones. Se guarda solo en memoria y se pierde al cerrar la app.

## Qué se guarda en la tele

Ajustes, vídeos guardados, canales seguidos, el historial de vídeos (los 15 últimos) y las búsquedas recientes (las 20 últimas). Se guardan en el registro de la app y no salen de la tele.

- El historial y las búsquedas vienen **activados** desde la versión 0.2.0, para mostrarlos al abrir la app y al buscar. La primera vez que se abre la versión nueva, un aviso lo explica y deja desactivarlo.
- Desactivado, no se guarda nada nuevo y lo anterior deja de mostrarse.
- Se borran en **Ajustes → Borrar historial y búsquedas recientes**, en **Borrar guardados, suscripciones e historial** o al desinstalar. Un vídeo suelto se quita con **\* → Quitar del historial**, y una búsqueda con **\*** en la pantalla de búsqueda.

## Roku

La plataforma Roku recopila sus propios datos de uso de la tele (por ejemplo, qué apps se abren), según su política de privacidad. Eso no depende de esta app.

## Condiciones de YouTube

Este acceso a YouTube no es conforme a sus condiciones de servicio. Es un proyecto personal, sin afiliación con YouTube, Google ni Roku.
