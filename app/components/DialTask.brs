' Servidor DIAL en la red local: responde a la búsqueda SSDP de la app de
' YouTube del celular y recibe su código de emparejamiento. El hilo no se
' bloquea nunca: el registro del código en YouTube es asíncrono.

sub init()
    m.top.functionName = "serve"
end sub

' Primera IPv4 de la Roku en la red local, o "".
function localIp() as string
    addresses = CreateObject("roDeviceInfo").GetIPAddrs()
    if UIsAA(addresses)
        for each name in addresses
            ip = UStr(addresses[name])
            if ip <> "" and ip.Instr(":") < 0 then return ip
        end for
    end if
    return ""
end function

function baseUrl() as string
    return "http://" + localIp() + ":" + m.top.port.ToStr()
end function

sub serve()
    m.port = CreateObject("roMessagePort")

    ' TCP: descripción DIAL y lanzamiento.
    listener = invalid
    for each candidate in [9087, 9088, 9089, 9090, 9091, 9092]
        socket = CreateObject("roStreamSocket")
        socket.SetReuseAddr(true)
        address = CreateObject("roSocketAddress")
        address.SetPort(candidate)
        socket.SetMessagePort(m.port)
        if socket.SetAddress(address) and socket.Listen(6)
            socket.NotifyReadable(true)
            listener = socket
            m.top.port = candidate
            exit for
        end if
        socket.Close()
    end for
    if listener = invalid
        m.top.status = "noport"
        return
    end if

    ' UDP 1900: búsquedas SSDP. La Roku ya está unida al grupo multicast por
    ' su propio servicio, así que basta con escuchar en el puerto.
    udp = CreateObject("roDatagramSocket")
    udp.SetReuseAddr(true)
    udpAddress = CreateObject("roSocketAddress")
    udpAddress.SetPort(1900)
    udp.SetMessagePort(m.port)
    udpOk = udp.SetAddress(udpAddress)
    if udpOk
        group = CreateObject("roSocketAddress")
        group.SetHostName("239.255.255.250")
        udp.JoinGroup(group)
        udp.NotifyReadable(true)
    end if

    m.top.address = localIp()
    if udpOk then m.top.status = "ready" else m.top.status = "nossdp"

    m.recent = {}
    m.clock = CreateObject("roTimespan")
    m.lastCode = ""
    m.launch = invalid
    connections = {}
    while true
        msg = wait(1000, m.port)
        now = m.clock.TotalMilliseconds()
        ' Conexiones que no terminan de enviar su petición en 5 s se cierran.
        stale = []
        for each key in connections
            entry = connections[key]
            if not entry.waiting and now - entry.opened > 5000 then stale.Push(key)
        end for
        for each key in stale
            connections[key].socket.Close()
            connections.Delete(key)
        end for
        progressLaunch(connections)
        kind = type(msg)
        if kind = "roUrlEvent"
            finishLaunch(msg, connections)
        else if kind = "roSocketEvent"
            id = msg.GetSocketID()
            if udpOk and id = udp.GetID()
                if udp.IsReadable() then answerSearch(udp)
            else if id = listener.GetID()
                if listener.IsReadable()
                    connection = listener.Accept()
                    if connection <> invalid
                        if connections.Count() >= 8 or not m.top.enabled
                            connection.Close()
                        else
                            connection.SetMessagePort(m.port)
                            connection.NotifyReadable(true)
                            connections[connection.GetID().ToStr()] = { socket: connection, data: CreateObject("roByteArray"), opened: now, waiting: false }
                        end if
                    end if
                end if
            else
                key = id.ToStr()
                entry = connections[key]
                if entry <> invalid
                    if entry.socket.IsReadable() and not entry.waiting
                        if readRequest(key, entry)
                            entry.socket.Close()
                            connections.Delete(key)
                        end if
                    end if
                end if
            end if
        end if
    end while
end sub

' --- SSDP -----------------------------------------------------------------------

sub answerSearch(udp as object)
    text = udp.ReceiveStr(2048)
    from = udp.GetReceivedFromAddress()
    if not m.top.enabled then return
    if not CastSsdpWanted(CastParseSsdp(text)) then return
    ' Solo se responde a equipos de la red local.
    host = from.GetHostName()
    if not CastIsPrivateIp(host) then return
    ' Como mucho 3 respuestas cada 5 s por equipo: algunos celulares preguntan en ráfaga.
    if m.recent.Count() > 64 then m.recent = {}
    now = m.clock.TotalMilliseconds()
    times = m.recent[host]
    if times = invalid then times = []
    kept = []
    for each t in times
        if now - t < 5000 then kept.Push(t)
    end for
    if kept.Count() >= 3 then return
    kept.Push(now)
    m.recent[host] = kept
    ip = localIp()
    if ip = "" then return
    location = "http://" + ip + ":" + m.top.port.ToStr() + "/dd.xml"
    udp.SetSendToAddress(from)
    udp.SendStr(CastSsdpReply(CastDialService(), location, m.top.deviceid))
end sub

' --- HTTP -----------------------------------------------------------------------

' Lee lo disponible. Devuelve true cuando hay que cerrar la conexión.
function readRequest(key as string, entry as object) as boolean
    buffer = CreateObject("roByteArray")
    buffer[4095] = 0
    received = entry.socket.Receive(buffer, 0, 4096)
    if received <= 0 then return true
    for i = 0 to received - 1
        entry.data.Push(buffer[i])
    end for
    if entry.data.Count() > 16384 then return true
    request = CastParseHttp(entry.data.ToAsciiString())
    if not request.complete then return false
    if not m.top.enabled
        send(entry.socket, CastHttpResponse("404 Not Found", [], ""))
        return true
    end if
    answer = respond(request, key)
    ' Un lanzamiento queda abierto hasta que YouTube confirme el código.
    if answer = "" 
        entry.waiting = true
        return false
    end if
    send(entry.socket, answer)
    return true
end function

sub send(socket as object, text as string)
    packet = CreateObject("roByteArray")
    packet.FromAsciiString(text)
    sent = 0
    attempts = 0
    while sent < packet.Count() and attempts < 100
        count = socket.Send(packet, sent, packet.Count() - sent)
        if count > 0
            sent = sent + count
        else
            ' Búfer lleno: se reintenta; cualquier otro error (el otro extremo cerró): se deja.
            if count < 0 and not (socket.eAgain() or socket.eWouldBlock()) then exit while
            sleep(10)
        end if
        attempts = attempts + 1
    end while
end sub

function xmlHeaders() as object
    return [["Content-Type", "text/xml; charset=" + Chr(34) + "utf-8" + Chr(34)], ["Cache-Control", "no-cache"]]
end function

' Respuesta completa, o "" si queda pendiente (lanzamiento en curso).
function respond(request as object, key as string) as string
    path = LCase(request.path)
    method = request.method
    ' Ninguna página web puede usar este servidor (solo apps, como la de YouTube)
    ' y el nombre pedido debe ser la IP de la tele (evita el «DNS rebinding»).
    if not CastAllowedOrigin(UStr(request.headers["origin"])) or not CastAllowedHost(UStr(request.headers["host"]), localIp())
        return CastHttpResponse("403 Forbidden", [["Content-Type", "text/plain"]], "Forbidden")
    end if
    if (method = "GET" or method = "HEAD") and (path = "/dd.xml" or path = "/")
        headers = xmlHeaders()
        headers.Push(["Application-URL", baseUrl() + "/apps"])
        answer = CastHttpResponse("200 OK", headers, CastDeviceXml(m.top.devicename, m.top.deviceid))
        if method = "HEAD" then answer = CastHeadOnly(answer)
        return answer
    end if
    if path = "/apps/youtube"
        if method = "GET" or method = "HEAD"
            answer = appState()
            if method = "HEAD" then answer = CastHeadOnly(answer)
            return answer
        end if
        if method = "POST" then return launch(request, key)
    end if
    ' Envío directo desde la app YT Clean de Android: no depende del control
    ' por apps móviles de la Roku (puerto 8060), solo de que la app esté abierta.
    if path = "/ytclean" and (method = "GET" or method = "HEAD")
        answer = CastHttpResponse("200 OK", [["Content-Type", "application/json"]], CastInfoJson(m.top.devicename))
        if method = "HEAD" then answer = CastHeadOnly(answer)
        return answer
    end if
    if path = "/ytclean/play" and method = "POST"
        play = CastParsePlay(request.body)
        if play = invalid then return CastHttpResponse("400 Bad Request", [["Content-Type", "application/json"]], FormatJson({ ok: false, error: "ID de vídeo no válido" }))
        m.top.event = { type: "play", id: play.id, t: play.t }
        return CastHttpResponse("200 OK", [["Content-Type", "application/json"]], FormatJson({ ok: true }))
    end if
    if path = "/apps/youtube/run" and method = "DELETE"
        m.top.event = { type: "stop" }
        return CastHttpResponse("200 OK", [], "")
    end if
    return CastHttpResponse("404 Not Found", [["Content-Type", "text/plain"]], "Not Found")
end function

function appState() as string
    lounge = m.top.lounge
    data = { screen: "", token: "", device: m.top.deviceid }
    if lounge <> invalid
        data.screen = lounge.screenid
        data.token = lounge.token
        ' Un celular está mirando: se prepara la sesión para cuando envíe el código.
        if data.token = "" then lounge.wanted = true
    end if
    return CastHttpResponse("200 OK", xmlHeaders(), CastAppXml(data))
end function

' El celular envía «pairingCode»: se registra en YouTube (sin bloquear el hilo)
' para que pueda unirse a la sesión de esta tele.
function launch(request as object, key as string) as string
    form = CastParseForm(request.body)
    code = UStr(form["pairingCode"])
    lounge = m.top.lounge
    if code = "" or code.Len() > 100 or lounge = invalid then return CastHttpResponse("400 Bad Request", [], "")
    ' El celular a veces repite el mismo lanzamiento: ya está registrado.
    if code = m.lastCode then return created()
    ' Un lanzamiento a la vez.
    if m.launch <> invalid then return CastHttpResponse("503 Service Unavailable", [["Retry-After", "3"]], "")
    m.top.event = { type: "pairing" }
    if lounge.token = "" then lounge.wanted = true
    m.launch = { key: key, code: code, started: m.clock.TotalMilliseconds(), xfer: invalid }
    return ""
end function

function created() as string
    return CastHttpResponse("201 Created", [["LOCATION", baseUrl() + "/apps/YouTube/run"]], "")
end function

' Avanza el lanzamiento pendiente: cuando hay sesión, registra el código.
sub progressLaunch(connections as object)
    if m.launch = invalid then return
    ' Como mucho 15 s en total, haya empezado o no el registro en YouTube.
    if m.clock.TotalMilliseconds() - m.launch.started > 15000
        if m.launch.xfer <> invalid then m.launch.xfer.AsyncCancel()
        m.top.event = { type: "failed" }
        endLaunch(connections, CastHttpResponse("503 Service Unavailable", [], ""))
        return
    end if
    if m.launch.xfer <> invalid then return
    lounge = m.top.lounge
    if lounge.token <> ""
        form = [
            ["pairing_code", m.launch.code]
            ["screen_id", lounge.screenid]
            ["screen_name", m.top.devicename]
            ["device_id", m.top.deviceid]
        ]
        headers = { "User-Agent": CfgWebClient().ua, "Content-Type": "application/x-www-form-urlencoded", "Origin": "https://www.youtube.com" }
        xfer = HttpNew(CfgLoungeBase() + "pairing/register_pairing_code", headers, m.port)
        if xfer.AsyncPostFromString(CastForm(form))
            m.launch.xfer = xfer
        end if
    end if
end sub

sub finishLaunch(msg as object, connections as object)
    if m.launch = invalid or m.launch.xfer = invalid then return
    if msg.GetSourceIdentity() <> m.launch.xfer.GetIdentity() then return
    if msg.GetResponseCode() = 200
        m.lastCode = m.launch.code
        endLaunch(connections, created())
    else
        m.top.event = { type: "failed" }
        endLaunch(connections, CastHttpResponse("503 Service Unavailable", [], ""))
    end if
end sub

sub endLaunch(connections as object, answer as string)
    entry = connections[m.launch.key]
    if entry <> invalid
        send(entry.socket, answer)
        entry.socket.Close()
        connections.Delete(m.launch.key)
    end if
    m.launch = invalid
end sub
