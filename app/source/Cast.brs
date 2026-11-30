' Recepción de vídeos desde el celular. Funciones puras (sin red ni nodos) para
' los tres protocolos que intervienen:
'
'   SSDP  el celular pregunta por la red local qué teles hay (UDP 1900).
'   DIAL  la app de YouTube lee la descripción de la tele y le pasa un código
'         de emparejamiento (HTTP en la red local).
'   Lounge  la tele se conecta a los servidores de YouTube y recibe por ahí las
'         órdenes del celular (reproducir, pausa, adelantar...) y le informa
'         del estado.
'
' Implementación propia a partir del comportamiento observable del protocolo.

function CastDialService() as string
    return "urn:dial-multiscreen-org:service:dial:1"
end function

' --- Formularios y URL --------------------------------------------------------

function CastEnc(value as dynamic) as string
    return UStr(value).EncodeUriComponent()
end function

function CastDec(value as string) as string
    return value.Replace("+", " ").DecodeUriComponent()
end function

' pairs: lista de [clave, valor]. Devuelve "a=1&b=2" codificado.
function CastForm(pairs as object) as string
    out = ""
    for each pair in pairs
        if out <> "" then out = out + "&"
        out = out + CastEnc(pair[0]) + "=" + CastEnc(pair[1])
    end for
    return out
end function

' "a=1&b=x+y" -> { a: "1", b: "x y" } (claves con mayúsculas tal cual).
function CastParseForm(text as string) as object
    out = {}
    out.SetModeCaseSensitive()
    if text = "" then return out
    for each part in text.Split("&")
        if part <> ""
            cut = part.Instr("=")
            if cut < 0
                out[CastDec(part)] = ""
            else
                out[CastDec(part.Left(cut))] = CastDec(part.Mid(cut + 1))
            end if
        end if
    end for
    return out
end function

' --- SSDP ---------------------------------------------------------------------

' Petición M-SEARCH -> { method, uri, protocol, headers } (cabeceras en
' mayúsculas), o invalid si no lo es.
function CastParseSsdp(text as string) as dynamic
    if not UIsStr(text) then return invalid
    lines = text.Replace(Chr(13), "").Split(Chr(10))
    if lines.Count() = 0 then return invalid
    first = lines[0].Trim().Split(" ")
    if first.Count() <> 3 then return invalid
    headers = {}
    for i = 1 to lines.Count() - 1
        line = lines[i]
        cut = line.Instr(":")
        if cut > 0 then headers[UCase(line.Left(cut).Trim())] = line.Mid(cut + 1).Trim()
    end for
    return { method: UCase(first[0]), uri: first[1], protocol: UCase(first[2]), headers: headers }
end function

' true si el mensaje busca dispositivos DIAL (o cualquier dispositivo).
function CastSsdpWanted(message as dynamic) as boolean
    if not UIsAA(message) then return false
    if message.method <> "M-SEARCH" or message.uri <> "*" or message.protocol <> "HTTP/1.1" then return false
    man = UStr(message.headers["MAN"]).Replace(Chr(34), "")
    if LCase(man) <> "ssdp:discover" then return false
    target = UStr(message.headers["ST"])
    return target = CastDialService() or LCase(target) = "ssdp:all"
end function

function CastSsdpReply(target as string, location as string, uuid as string) as string
    crlf = Chr(13) + Chr(10)
    out = "HTTP/1.1 200 OK" + crlf
    out = out + "CACHE-CONTROL: max-age=1800" + crlf
    out = out + "EXT:" + crlf
    out = out + "LOCATION: " + location + crlf
    out = out + "SERVER: Roku/12 UPnP/1.0 YTClean/" + CfgVersion() + crlf
    out = out + "ST: " + target + crlf
    out = out + "USN: uuid:" + uuid + "::" + target + crlf
    out = out + "BOOTID.UPNP.ORG: 1" + crlf + crlf
    return out
end function

' --- DIAL ---------------------------------------------------------------------

function CastDeviceXml(name as string, uuid as string) as string
    q = Chr(34)
    nl = Chr(10)
    xml = "<?xml version=" + q + "1.0" + q + " encoding=" + q + "UTF-8" + q + "?>" + nl
    xml = xml + "<root xmlns=" + q + "urn:schemas-upnp-org:device-1-0" + q + ">" + nl
    xml = xml + "<specVersion><major>1</major><minor>0</minor></specVersion>" + nl
    xml = xml + "<device>" + nl
    xml = xml + "<deviceType>urn:dial-multiscreen-org:device:dial:1</deviceType>" + nl
    xml = xml + "<friendlyName>" + UXmlEscape(name) + "</friendlyName>" + nl
    xml = xml + "<manufacturer>YT Clean</manufacturer>" + nl
    xml = xml + "<modelName>YT Clean para Roku</modelName>" + nl
    xml = xml + "<UDN>uuid:" + UXmlEscape(uuid) + "</UDN>" + nl
    xml = xml + "<serviceList><service>" + nl
    xml = xml + "<serviceType>" + CastDialService() + "</serviceType>" + nl
    xml = xml + "<serviceId>urn:dial-multiscreen-org:serviceId:dial</serviceId>" + nl
    xml = xml + "<controlURL/><eventSubURL/><SCPDURL/>" + nl
    xml = xml + "</service></serviceList>" + nl
    xml = xml + "</device>" + nl + "</root>" + nl
    return xml
end function

' Estado de la «app» YouTube de esta tele. Con la sesión de Lounge abierta se
' añaden screenId y loungeToken: así el celular se conecta sin código.
function CastAppXml(lounge as object) as string
    q = Chr(34)
    nl = Chr(10)
    xml = "<?xml version=" + q + "1.0" + q + " encoding=" + q + "UTF-8" + q + "?>" + nl
    xml = xml + "<service xmlns=" + q + "urn:dial-multiscreen-org:schemas:dial" + q + " dialVer=" + q + "1.7" + q + ">" + nl
    xml = xml + "<name>YouTube</name>" + nl
    xml = xml + "<options allowStop=" + q + "true" + q + "/>" + nl
    xml = xml + "<state>running</state>" + nl
    xml = xml + "<link rel=" + q + "run" + q + " href=" + q + "run" + q + "/>" + nl
    screen = UStr(lounge.screen)
    token = UStr(lounge.token)
    if screen <> "" and token <> ""
        xml = xml + "<additionalData>" + nl
        xml = xml + "<theme>cl</theme>" + nl
        xml = xml + "<deviceId>" + UXmlEscape(UStr(lounge.device)) + "</deviceId>" + nl
        xml = xml + "<screenId>" + UXmlEscape(screen) + "</screenId>" + nl
        xml = xml + "<loungeToken>" + UXmlEscape(token) + "</loungeToken>" + nl
        xml = xml + "</additionalData>" + nl
    end if
    xml = xml + "</service>" + nl
    return xml
end function

' --- Quién puede usar el servidor DIAL -----------------------------------------

' Las apps nativas no envían Origin o envían «package:...»; de las páginas web
' solo se aceptan las de YouTube (como en cualquier tele con DIAL).
function CastAllowedOrigin(origin as string) as boolean
    if origin = "" then return true
    if origin.Left(8) = "package:" then return true
    allowed = { "https://www.youtube.com": true, "https://m.youtube.com": true }
    return allowed.DoesExist(LCase(origin))
end function

' La cabecera Host debe ser la IP de la tele (o 127.0.0.1); sin ella, se acepta.
function CastAllowedHost(host as string, ip as string) as boolean
    if host = "" then return true
    name = host
    cut = name.Instr(":")
    if cut >= 0 then name = name.Left(cut)
    return name = ip or name = "127.0.0.1"
end function

' IPv4 privada (10/8, 172.16/12, 192.168/16) o de enlace local (169.254/16).
function CastIsPrivateIp(ip as string) as boolean
    parts = ip.Split(".")
    if parts.Count() <> 4 then return false
    for each part in parts
        if not CreateObject("roRegex", "^[0-9]{1,3}$", "").IsMatch(part) then return false
    end for
    a = parts[0].ToInt()
    b = parts[1].ToInt()
    if a = 10 then return true
    if a = 192 and b = 168 then return true
    if a = 172 and b >= 16 and b <= 31 then return true
    if a = 169 and b = 254 then return true
    return false
end function

' --- HTTP mínimo (servidor DIAL) ---------------------------------------------

' Petición HTTP recibida -> { complete, method, path, query, headers, body }.
' complete = false mientras falten datos (cabeceras o cuerpo).
function CastParseHttp(raw as string) as object
    crlf = Chr(13) + Chr(10)
    result = { complete: false, method: "", path: "", query: {}, headers: {}, body: "" }
    cut = raw.Instr(crlf + crlf)
    if cut < 0 then return result
    lines = raw.Left(cut).Split(crlf)
    first = lines[0].Split(" ")
    if first.Count() < 2
        result.complete = true
        return result
    end if
    result.method = UCase(first[0])
    target = first[1]
    mark = target.Instr("?")
    if mark >= 0
        result.query = CastParseForm(target.Mid(mark + 1))
        target = target.Left(mark)
    end if
    ' Barras repetidas («//apps») se tratan como una sola.
    while target.Instr("//") >= 0
        target = target.Replace("//", "/")
    end while
    result.path = target
    for i = 1 to lines.Count() - 1
        line = lines[i]
        colon = line.Instr(":")
        if colon > 0 then result.headers[LCase(line.Left(colon).Trim())] = line.Mid(colon + 1).Trim()
    end for
    body = raw.Mid(cut + 4)
    length = UInt(result.headers["content-length"])
    if length > 0 and CastByteLength(body) < length then return result
    result.body = body
    result.complete = true
    return result
end function

function CastByteLength(text as string) as integer
    bytes = CreateObject("roByteArray")
    bytes.FromAsciiString(text)
    return bytes.Count()
end function

' headers: lista de [nombre, valor].
function CastHttpResponse(status as string, headers as object, body as string) as string
    crlf = Chr(13) + Chr(10)
    out = "HTTP/1.1 " + status + crlf
    for each header in headers
        out = out + header[0] + ": " + header[1] + crlf
    end for
    out = out + "Content-Length: " + CastByteLength(body).ToStr() + crlf
    out = out + "Connection: close" + crlf + crlf
    return out + body
end function

' --- Envío directo desde la app YT Clean de Android ---------------------------

' Cuerpo de POST /ytclean/play («v=ID&t=SEGUNDOS») -> { id, t }, o invalid si
' el ID no es de un vídeo.
function CastParsePlay(body as string) as dynamic
    form = CastParseForm(body)
    id = UStr(form["v"]).Trim()
    if not CastIsVideoId(id) then return invalid
    t = 0
    raw = UStr(form["t"])
    if CreateObject("roRegex", "^[0-9]{1,6}$", "").IsMatch(raw) then t = raw.ToInt()
    return { id: id, t: t }
end function

' Respuesta de GET /ytclean: la app Android la usa para saber que YT Clean está
' abierta en esta tele y en qué puerto.
function CastInfoJson(name as string) as string
    return FormatJson({ app: "YT Clean", version: CfgVersion(), name: name, api: 1 })
end function

' La misma respuesta sin cuerpo (para HEAD).
function CastHeadOnly(response as string) as string
    crlf = Chr(13) + Chr(10)
    cut = response.Instr(crlf + crlf)
    if cut < 0 then return response
    return response.Left(cut + 4)
end function

' --- Lounge: lectura -----------------------------------------------------------

' Una respuesta de Lounge es una sucesión de bloques «<longitud>\n<json>». La
' longitud se mide en bytes (lo habitual); si así algún bloque no es JSON
' válido, se prueba midiéndola en caracteres. Un bloque cortado detiene la
' lectura.
function CastFrames(text as string) as object
    frames = CastFramesByBytes(text)
    if CastFramesValid(frames) then return frames
    alternative = CastFramesByChars(text)
    if CastFramesValid(alternative) and alternative.Count() >= frames.Count() then return alternative
    return frames
end function

function CastFramesValid(frames as object) as boolean
    for each frame in frames
        if not UIsArray(ParseJson(frame)) then return false
    end for
    return true
end function

function CastFramesByBytes(text as string) as object
    frames = []
    body = CreateObject("roByteArray")
    body.FromAsciiString(text)
    count = body.Count()
    cursor = 0
    while cursor < count
        byte = body[cursor]
        if byte = 10 or byte = 13 or byte = 32
            cursor = cursor + 1
        else
            length = 0
            digits = 0
            while cursor < count and body[cursor] >= 48 and body[cursor] <= 57 and length <= count
                length = length * 10 + body[cursor] - 48
                cursor = cursor + 1
                digits = digits + 1
            end while
            if cursor < count and body[cursor] = 13 then cursor = cursor + 1
            if digits = 0 or cursor >= count or body[cursor] <> 10 or length = 0 then exit while
            start = cursor + 1
            if count - start < length then exit while
            chunk = CreateObject("roByteArray")
            for i = start to start + length - 1
                chunk.Push(body[i])
            end for
            frames.Push(chunk.ToAsciiString())
            cursor = start + length
        end if
    end while
    return frames
end function

function CastFramesByChars(text as string) as object
    frames = []
    total = text.Len()
    cursor = 0
    digitsOnly = CreateObject("roRegex", "^[0-9]+$", "")
    while cursor < total
        ch = text.Mid(cursor, 1)
        if ch = Chr(10) or ch = Chr(13) or ch = " "
            cursor = cursor + 1
        else
            newline = text.Instr(cursor, Chr(10))
            if newline < 0 then exit while
            head = text.Mid(cursor, newline - cursor).Trim()
            if not digitsOnly.IsMatch(head) then exit while
            length = head.ToInt()
            start = newline + 1
            if length <= 0 or total - start < length then exit while
            frames.Push(text.Mid(start, length))
            cursor = start + length
        end if
    end while
    return frames
end function

' Órdenes nuevas de una lista de bloques. acked = índice de la última orden ya
' procesada; las repetidas se descartan. Devuelve { commands, acked }.
function CastCommands(frames as object, acked as integer) as object
    commands = []
    for each frame in frames
        entries = ParseJson(frame)
        if UIsArray(entries)
            for each entry in entries
                if UIsArray(entry) and entry.Count() >= 2
                    index = entry[0]
                    if GetInterface(index, "ifInt") <> invalid and index > acked
                        acked = index
                        data = entry[1]
                        if UIsArray(data) and data.Count() > 0 and UIsStr(data[0])
                            args = invalid
                            if data.Count() > 1 then args = data[1]
                            commands.Push({ index: index, type: data[0], args: args })
                        end if
                    end if
                end if
            end for
        end if
    end for
    return { commands: commands, acked: acked }
end function

function CastIsVideoId(text as string) as boolean
    return CreateObject("roRegex", "^[A-Za-z0-9_-]{11}$", "").IsMatch(text)
end function

' Traduce una orden de Lounge a una orden para la escena, o invalid si no hace
' falta hacer nada con ella.
function CastToScene(command as object) as dynamic
    kind = command.type
    args = command.args
    if not UIsAA(args) then args = {}
    if kind = "setPlaylist" or kind = "updatePlaylist"
        ids = []
        for each id in UStr(args["videoIds"]).Split(",")
            id = id.Trim()
            if CastIsVideoId(id) then ids.Push(id)
        end for
        videoId = UStr(args["videoId"])
        if not CastIsVideoId(videoId) then videoId = ""
        index = -1
        rawIndex = UStr(args["currentIndex"])
        if CreateObject("roRegex", "^[0-9]+$", "").IsMatch(rawIndex) then index = rawIndex.ToInt()
        if videoId <> ""
            if ids.Count() = 0 then ids.Push(videoId)
            if index < 0 or index >= ids.Count() or ids[index] <> videoId
                index = -1
                for i = 0 to ids.Count() - 1
                    if ids[i] = videoId
                        index = i
                        exit for
                    end if
                end for
                if index < 0
                    ids.Unshift(videoId)
                    index = 0
                end if
            end if
        end if
        if index >= ids.Count() then index = ids.Count() - 1
        time = Int(Val(UStr(args["currentTime"])))
        if time < 0 then time = 0
        return { type: "playlist", ids: ids, index: index, videoid: videoId, time: time, listid: UStr(args["listId"]) }
    else if kind = "play" or kind = "pause" or kind = "next" or kind = "previous"
        return { type: kind }
    else if kind = "stopVideo"
        return { type: "stop" }
    else if kind = "seekTo"
        time = Int(Val(UStr(args["newTime"])))
        if time < 0 then time = 0
        return { type: "seek", time: time }
    else if kind = "setPlaybackSpeed"
        speed = Val(UStr(args["playbackSpeed"]))
        if speed <= 0 then speed = 1
        return { type: "speed", speed: speed }
    else if kind = "remoteConnected"
        return { type: "connected", name: UStr(args["name"]), user: UStr(args["user"]) }
    else if kind = "remoteDisconnected"
        return { type: "disconnected", name: UStr(args["name"]) }
    end if
    return invalid
end function

' --- Lounge: escritura ----------------------------------------------------------

' Estado del reproductor de la Roku -> código de estado de YouTube.
function CastStateCode(state as string) as integer
    if state = "playing" then return 1
    if state = "paused" then return 2
    if state = "buffering" then return 3
    if state = "finished" then return 0
    return -1
end function

' Número para el protocolo: entero tal cual; decimal con hasta 3 cifras y sin
' ceros sobrantes («12.5», no «12.500»).
function CastNum(value as dynamic) as string
    if value = invalid then return "0"
    if GetInterface(value, "ifFloat") <> invalid or GetInterface(value, "ifDouble") <> invalid
        if value < 0 then value = 0
        millis = Int(value * 1000 + 0.5)
        whole = Int(millis / 1000)
        rest = millis - whole * 1000
        if rest = 0 then return whole.ToStr()
        text = rest.ToStr()
        while text.Len() < 3
            text = "0" + text
        end while
        while text.Right(1) = "0"
            text = text.Left(text.Len() - 1)
        end while
        return whole.ToStr() + "." + text
    end if
    return UStr(value)
end function

' Mensajes que describen el estado actual al celular.
' state: { code, time, dur, videoid, index, listid, hasprev, hasnext }
' full = true añade nowPlaying (al cambiar de vídeo o cuando se pide).
function CastStateMessages(state as object, full as boolean) as object
    messages = []
    code = UInt(state.code)
    dur = UInt(state.dur)
    time = CastNum(state.time)
    loaded = "0"
    if code = 1 or code = 2 or code = 3 then loaded = dur.ToStr()
    videoId = UStr(state.videoid)
    if full
        if videoId = ""
            messages.Push({ name: "nowPlaying", args: {} })
        else
            playing = {
                "videoId": videoId
                "currentTime": time
                "state": code.ToStr()
                "duration": dur.ToStr()
                "currentIndex": UInt(state.index).ToStr()
                "loadedTime": loaded
                "seekableStartTime": "0"
                "seekableEndTime": dur.ToStr()
            }
            if UStr(state.listid) <> "" then playing["listId"] = state.listid
            messages.Push({ name: "nowPlaying", args: playing })
        end if
        messages.Push({ name: "onHasPreviousNextChanged", args: { "hasPrevious": UTrue(state.hasprev).ToStr(), "hasNext": UTrue(state.hasnext).ToStr() } })
    end if
    if videoId = ""
        if full then messages.Push({ name: "onStateChange", args: { "state": "-1", "currentTime": "0", "duration": "0", "loadedTime": "0", "seekableStartTime": "0", "seekableEndTime": "0" } })
    else
        messages.Push({ name: "onStateChange", args: {
            "state": code.ToStr()
            "currentTime": time
            "duration": dur.ToStr()
            "loadedTime": loaded
            "seekableStartTime": "0"
            "seekableEndTime": dur.ToStr()
        } })
    end if
    return messages
end function

' Junta mensajes pendientes de enviar: de cada tipo vale el último (el estado
' más reciente sustituye a los anteriores). Conserva el orden de llegada.
function CastMergeMessages(messages as object) as object
    lastIndex = {}
    lastIndex.SetModeCaseSensitive()
    for i = 0 to messages.Count() - 1
        lastIndex[messages[i].name] = i
    end for
    out = []
    for i = 0 to messages.Count() - 1
        if lastIndex[messages[i].name] = i then out.Push(messages[i])
    end for
    return out
end function

' Cuerpo del POST que envía mensajes al canal de Lounge.
function CastOutgoingForm(messages as object, offset as integer) as string
    pairs = [["count", messages.Count()], ["ofs", offset]]
    for i = 0 to messages.Count() - 1
        prefix = "req" + i.ToStr() + "_"
        message = messages[i]
        pairs.Push([prefix + "_sc", message.name])
        for each key in message.args
            pairs.Push([prefix + key, message.args[key]])
        end for
    end for
    return CastForm(pairs)
end function

' Parámetros comunes de la URL del canal (sin ID de sesión).
function CastBindPairs(who as object, rid as string) as object
    return [
        ["device", "LOUNGE_SCREEN"]
        ["theme", "cl"]
        ["capabilities", "vsp"]
        ["mdxVersion", "2"]
        ["VER", "8"]
        ["v", "2"]
        ["t", "1"]
        ["app", "lb-v4"]
        ["name", who.name]
        ["id", who.device]
        ["loungeIdToken", who.token]
        ["RID", rid]
        ["zx", CastRandomId()]
    ]
end function

function CastRandomId() as string
    letters = "abcdefghijklmnopqrstuvwxyz0123456789"
    out = ""
    for i = 1 to 12
        out = out + letters.Mid(Rnd(36) - 1, 1)
    end for
    return out
end function

' Código de vinculación con espacios cada 3 cifras («123 456 789 012»).
function CastFormatCode(code as string) as string
    digits = code.Trim()
    out = ""
    for i = 0 to digits.Len() - 1 step 3
        if out <> "" then out = out + " "
        out = out + digits.Mid(i, 3)
    end for
    return out
end function
