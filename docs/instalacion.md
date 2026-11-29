# Instalación

YT Clean no está en la tienda de Roku: se instala como app de desarrollador («sideload»). Sirve cualquier Roku TV (Hitachi, TCL, Hisense…) o reproductor Roku.

![Instalación en tres pasos](img/instalar.png)

## 1. Activar el modo desarrollador

1. En la pantalla de Inicio de la Roku, pulsa en el control, seguido:
   **Inicio ×3, Arriba ×2, Derecha, Izquierda, Derecha, Izquierda, Derecha**.
2. Aparece la pantalla «Developer Settings». Anota la **dirección IP** que muestra (por ejemplo `192.168.1.50`).
3. Elige **Enable installer and restart**, acepta el acuerdo y escribe una **contraseña**. La tele se reinicia.

Solo hay que hacerlo una vez. La IP también está en **Configuración → Red → Acerca de**.

## 2. Descargar el ZIP

Descarga [`YTClean-Roku.zip`](https://github.com/web-gdl/RokuYTclean/raw/main/dist/YTClean-Roku.zip) en un ordenador que esté en la misma red que la tele. **No lo descomprimas.**

## 3. Instalar

1. En el navegador del ordenador abre `http://IP-DE-LA-TELE` (con `http`, no `https`).
2. Usuario: `rokudev`. Contraseña: la del paso 1.
3. En **Upload**, elige `YTClean-Roku.zip`.
4. Pulsa **Install with zip**. Si ya había una app instalada, el botón se llama **Replace with zip**.

La app se abre sola. Después la encontrarás al final de la pantalla de Inicio como «YT Clean».

## Actualizar

Descarga el ZIP nuevo y repite el paso 3 con **Replace with zip**. Los guardados, las suscripciones y los ajustes se conservan. Al pasar de 0.1.x a 0.2, si tenías el historial desactivado, la app pregunta una vez si quieres activarlo (para abrir en «Vistos recientemente»).

## Desinstalar

En `http://IP-DE-LA-TELE`, pulsa **Delete**. O en la tele: enfoca la app, pulsa **\*** y elige **Quitar canal**. Al desinstalar se borran sus datos.

## Problemas frecuentes

| Síntoma | Qué revisar |
|---|---|
| La página `http://IP` no abre | El ordenador y la tele deben estar en la misma red. Comprueba la IP y que usas `http://`. |
| No acepta la contraseña | El usuario es `rokudev`. Para cambiar la contraseña, repite la secuencia del paso 1. |
| «Install Failure: No manifest» | Se subió una carpeta recomprimida. Sube el ZIP tal como se descarga. |
| Desapareció otra app de desarrollador | Es normal: la Roku solo guarda una. |
| La app se cierra al abrir o no reproduce | Mira el registro con `telnet IP-DE-LA-TELE 8085` y [abre una incidencia](https://github.com/web-gdl/RokuYTclean/issues) con el texto del error. |
| «No hay conexión con YouTube» | La tele no tiene Internet o un filtro de la red bloquea `youtube.com`. |
| El celular no ve «YT Clean» al transmitir | Ver [Enviar desde el celular](enviar-desde-el-celular.md#si-no-funciona). |
| Un vídeo concreto no se reproduce | Los vídeos «para niños», con restricción de edad o de pago no están disponibles sin cuenta. |

Si dejan de funcionar todos los vídeos a la vez, casi siempre es un cambio de YouTube: ver [mantenimiento](mantenimiento.md).
