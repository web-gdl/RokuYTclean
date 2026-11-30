# Privacidad

## Qué no hay

- Anuncios, cuentas, analítica, telemetría ni píxeles.
- Servidor de YT Clean: no existe. La tele habla directamente con los servicios de la tabla de abajo.
- Cookies: la app no las guarda ni las envía.

## Qué se guarda en la tele

Todo en el registro de la app (16 KB), sin salir de la tele:

| Dato | Límite | Cómo borrarlo |
|---|---|---|
| Ajustes | — | Desinstalar la app |
| Historial de vídeos (con el punto en que lo dejaste) | 15 | Ajustes → Borrar el historial de vídeos y búsquedas |
| Búsquedas recientes | 12 | Lo mismo, o **\*** sobre una búsqueda en la pantalla de búsqueda |
| Guardados | 30 | Ajustes → Borrar todo |
| Canales seguidos | 40 | Ajustes → Borrar todo |
| Identidad para el envío desde el celular | — | Ajustes → Desvincular los celulares (o Borrar todo) |

**El historial de vídeos viene activado** en las instalaciones nuevas: la app abre en «Vistos recientemente». Si actualizas desde 0.1.x, donde venía desactivado, la app pregunta una vez antes de activarlo. Desactivarlo deja de guardar lo que ves, pero no borra lo ya guardado. Los vídeos enviados desde cualquier celular también quedan en el historial.

La identidad para el envío desde el celular consiste en un ID de dispositivo aleatorio (no es el número de serie de la Roku) y el identificador de «pantalla» que asigna YouTube. Ambos se conservan entre usos hasta que desvinculas los celulares o borras todo.

## Con quién habla la tele

| Destino | Cuándo | Qué recibe |
|---|---|---|
| `www.youtube.com` (búsqueda, canales, listas, vídeos, RSS) | Al buscar, abrir un canal o una lista, reproducir o actualizar suscripciones | La IP de la tele y lo que consultas (con los filtros elegidos), sin cuenta. Los filtros no se guardan en la tele |
| `suggestqueries.google.com` | Mientras escribes en la búsqueda, 1 s después de la última tecla, si **Sugerencias al escribir** está activado | La IP de la tele, el texto escrito hasta ese momento (no si parece un enlace o un ID), el idioma y el país |
| `www.youtube.com/api/lounge` | Solo con **Recibir vídeos del celular** activado: cuando un celular de la red busca la tele, al pedir un código de TV y, si hay celulares vinculados por código, cada vez que abres la app | La IP de la tele, el ID de dispositivo aleatorio, la «pantalla» de YouTube, el nombre **«YT Clean (nombre de tu Roku)»** y lo que se reproduce mientras hay sesión (vídeo, posición, estado) |
| `*.googlevideo.com` | Al reproducir (y al comprobar antes cada fuente) | La IP de la tele y el vídeo que se descarga |
| `i.ytimg.com` | Al mostrar listas | La IP de la tele y las miniaturas pedidas |
| `sponsor.ajay.app` | Al reproducir, con SponsorBlock activado | La IP de la tele y los 4 primeros caracteres del SHA-256 del ID del vídeo, que comparten muchos vídeos |
| `127.0.0.1` | Al reproducir | Nada sale de la tele: es el servidor interno del manifiesto |

Ninguna de estas conexiones es anónima: quien atiende la petición ve la IP de tu red.

YouTube devuelve un identificador de visitante en la primera búsqueda; la app lo reenvía en las peticiones siguientes de esa sesión, porque sin él YouTube rechaza más reproducciones. Se guarda solo en memoria y se pierde al cerrar la app.

## Recibir vídeos del celular

Con **Ajustes → Recibir vídeos del celular** activado (lo está por defecto):

- **En la red local**, mientras la app está abierta, la tele responde a las búsquedas SSDP (UDP 1900) y tiene un pequeño servidor HTTP (TCP 9087, o el siguiente libre hasta el 9092). Cualquier equipo de tu red puede verla, enviarle un vídeo o detener el que se está viendo, igual que con la app oficial de YouTube de una tele. Las páginas web no pueden usarlo (solo apps), solo responde a equipos con IP privada y el nombre pedido debe ser la IP de la tele. Con el ajuste desactivado, el puerto sigue abierto pero no responde a nada.
- **Con YouTube**, la sesión de envío se abre solo cuando hace falta: cuando un celular de tu red busca la tele (la app de YouTube lo hace al abrir el menú Transmitir), cuando pides un código de TV, o al abrir la app si hay celulares vinculados por código. Sin celulares vinculados, se cierra sola tras 15 minutos sin actividad.
- **Vincular con código** es permanente: ese celular podrá enviar vídeos a la tele desde cualquier red mientras la app esté abierta, y YouTube puede asociar esta «pantalla» a la cuenta de Google del celular. Se deshace con **Ajustes → Desvincular los celulares**.
- El nombre que ven el celular y YouTube es «YT Clean (nombre de tu Roku)». Si el nombre de tu Roku incluye el tuyo, cámbialo en la Roku (Configuración → Sistema → Acerca de → Nombre del dispositivo) o desactiva la función.

## Roku

La plataforma Roku recopila sus propios datos de uso de la tele (por ejemplo, qué apps se abren), según su política de privacidad. Eso no depende de esta app.

## Condiciones de YouTube

Este acceso a YouTube no es conforme a sus condiciones de servicio. Es un proyecto personal, sin afiliación con YouTube, Google ni Roku.
