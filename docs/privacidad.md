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
| `sponsor.ajay.app` | Al reproducir, con SponsorBlock activado | La IP de la tele y los 4 primeros caracteres del SHA-256 del ID del vídeo, que comparten muchos vídeos |
| `127.0.0.1` | Al reproducir | Nada sale de la tele: es el servidor interno del manifiesto |

Ninguna de estas conexiones es anónima: quien atiende la petición ve la IP de tu red.

YouTube devuelve un identificador de visitante en la primera búsqueda; la app lo reenvía en las peticiones siguientes de esa sesión, porque sin él YouTube rechaza más reproducciones. Se guarda solo en memoria y se pierde al cerrar la app.

## Qué se guarda en la tele

Ajustes, vídeos guardados, canales seguidos y, solo si lo activas, el historial. Se guardan en el registro de la app, no salen de la tele y se borran en **Ajustes → Borrar guardados, suscripciones e historial** o al desinstalar.

## Roku

La plataforma Roku recopila sus propios datos de uso de la tele (por ejemplo, qué apps se abren), según su política de privacidad. Eso no depende de esta app.

## Condiciones de YouTube

Este acceso a YouTube no es conforme a sus condiciones de servicio. Es un proyecto personal, sin afiliación con YouTube, Google ni Roku.
