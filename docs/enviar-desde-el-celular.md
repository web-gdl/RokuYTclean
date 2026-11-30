# Enviar vídeos desde el celular

YT Clean para Roku recibe vídeos como lo haría la app oficial de YouTube de una tele: aparece en el botón **Transmitir** de la app de YouTube del celular, y desde el celular se controla la reproducción. El vídeo se ve con el reproductor de YT Clean, sin anuncios.

![Enviar desde el celular](img/celular.png)

## Tres formas

| Forma | Cuándo usarla | Requisitos |
|---|---|---|
| **Transmitir** desde la app de YouTube | La habitual | YT Clean **abierta** en la tele y el celular en la **misma Wi-Fi** |
| **Código de TV** | El celular no encuentra la tele (red de invitados, varias redes) | YT Clean abierta en la tele; el celular puede estar en cualquier red |
| **Enviar a Roku** desde la app YT Clean de Android | Si usas YT Clean en el celular | Misma Wi-Fi; abre YT Clean en la tele aunque esté cerrada |

### 1. Transmitir desde la app de YouTube

1. Abre YT Clean en la tele.
2. En la app de YouTube del celular, abre un vídeo y toca el icono **Transmitir** (o Más → Ver en la TV).
3. Elige **«YT Clean (nombre de tu Roku)»**. Aparece un aviso en la tele: «Conectando con el celular...».

En la misma lista puede salir también **la app oficial de YouTube de tu Roku** (con anuncios): elige la de YT Clean.

> El celular solo ve YT Clean **mientras está abierta en la tele**. Las apps instaladas en modo desarrollador no pueden registrarse en el sistema de la Roku para que el celular las abra; por eso, si la app está cerrada, el celular abrirá la app oficial de YouTube.

### 2. Vincular con código de TV

1. En la tele: **Ajustes → Vincular un celular con código de TV**. Aparece un código de 12 cifras.
2. En la app de YouTube del celular: **Configuración → Ver en la TV → Vincular con código de TV** (en algunas versiones, «Ingresar código de TV») y escribe el código.

![Código de TV](img/codigo-tv.png)

El celular queda vinculado de forma permanente: cada vez que abras YT Clean en la tele, aparecerá en su botón Transmitir, aunque no esté en la misma red. Para deshacerlo: **Ajustes → Desvincular los celulares** (la tele tendrá un código nuevo).

### 3. Desde la app YT Clean de Android

En el reproductor del celular: **Más → Enviar a Roku**, elige la Roku y **«En YT Clean de la Roku»**. La Roku abre YT Clean (aunque estuviera cerrada) y el vídeo sigue en el mismo punto en que iba en el celular.

> Necesita **YT Clean para Android 0.11.0 o posterior** ([descargar APK](https://github.com/web-gdl/YTClean/releases/latest/download/YTClean.apk)). Con versiones anteriores, «Enviar a Roku» usa el puerto 8060 de la Roku y puede fallar con «failed to connect to … (port 8060)».

**Cómo llega el vídeo:**

- **Con YT Clean abierta en la tele** (lo más fiable): el celular lo manda directo a la app (`POST http://IP-DE-LA-TELE:9087/ytclean/play`). No depende del ajuste de control por apps móviles de la Roku.
- **Con YT Clean cerrada:** el celular pide a la Roku que la abra (puerto 8060). Para eso la Roku necesita **Configuración → Sistema → Configuración avanzada del sistema → Control por aplicaciones móviles → Acceso a la red: «Activado»** (en versiones anteriores, «Predeterminado» o «Permisivo»).
- Si la tele cambió de IP, el celular la vuelve a buscar en la Wi-Fi y guarda la nueva. Si aun así no responde, explica qué revisar (tele encendida, misma Wi-Fi, el ajuste anterior).

## Qué se puede hacer desde el celular

| Desde el celular | En la tele |
|---|---|
| Elegir un vídeo | Se abre y empieza (desde el punto del celular, si lo había) |
| Pausa / reanudar | Pausa / reanuda |
| Mover la barra de tiempo | Salta a ese punto |
| Añadir a la cola, siguiente, anterior | Al terminar un vídeo de la cola, sigue el siguiente |
| Detener o desconectar | Cierra el vídeo |
| Velocidad de reproducción | Solo si la Roku lo admite |

Los vídeos que se envían desde cualquier celular quedan en «Vistos recientemente», como los que eliges en la tele.

## Si no funciona

| Síntoma | Qué revisar |
|---|---|
| El celular no muestra «YT Clean (...)» | YT Clean abierta en la tele; misma Wi-Fi (no la de invitados); **Ajustes → Recibir vídeos del celular: Activado**. Prueba con el código de TV. |
| Sale, pero al elegirla no pasa nada | Mira el aviso en la tele. Abre **Ajustes → Diagnóstico de reproducción y envío**: la línea «Recibir del celular» dice si la sesión con YouTube está conectada. |
| «No se pudo conectar con el celular» | YouTube no aceptó el emparejamiento a tiempo. Vuelve a intentarlo; si se repite, usa el código de TV. |
| «Sin conexión con YouTube para recibir del celular» | La Roku no llega a youtube.com. La app lo reintenta sola (cada vez menos a menudo, hasta cada 30 s). |
| Llega el vídeo pero no se reproduce | Es un problema de reproducción, no del envío: ver [mantenimiento](mantenimiento.md). |
| Vídeos con restricción de edad o privados | No se pueden ver: YT Clean no usa cuenta. |

Para comprobar desde un ordenador de la misma red que la tele responde como lo vería el celular:

```bash
python3 scripts/probar-dial.py               # la busca en la red
python3 scripts/probar-dial.py 192.168.1.50  # o directamente por IP
```

## Cómo funciona (resumen)

1. **Descubrimiento (SSDP):** el celular pregunta en la red qué teles hay; YT Clean responde desde el puerto UDP 1900 con la dirección de su descripción.
2. **DIAL (HTTP, puerto 9087):** la app de YouTube lee la descripción y le pasa a la tele un código de emparejamiento.
3. **Lounge:** la tele registra ese código en YouTube y abre una sesión con los servidores de YouTube; por ahí llegan las órdenes del celular y la tele le informa del estado.

Más detalle técnico en [arquitectura](arquitectura.md); qué datos salen de la tele, en [privacidad](privacidad.md).
