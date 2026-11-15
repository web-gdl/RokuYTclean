' Peticiones HTTP (solo desde hilos Task). Sin cookies ni identificadores propios.

function HttpNew(url as string, headers as object, port as object) as object
    xfer = CreateObject("roUrlTransfer")
    xfer.SetMessagePort(port)
    xfer.SetUrl(url)
    xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    xfer.InitClientCertificates()
    xfer.EnableEncodings(true)
    xfer.RetainBodyOnError(true)
    for each name in headers
        xfer.AddHeader(name, headers[name])
    end for
    return xfer
end function

' Devuelve { code, body, error }. code = 0 si no hubo respuesta.
function HttpRequest(method as string, url as string, headers as object, body as string, timeoutMs as integer) as object
    port = CreateObject("roMessagePort")
    xfer = HttpNew(url, headers, port)
    if method = "POST"
        started = xfer.AsyncPostFromString(body)
    else
        started = xfer.AsyncGetToString()
    end if
    if not started then return { code: 0, body: "", error: "No se pudo iniciar la petición" }
    msg = wait(timeoutMs, port)
    if type(msg) = "roUrlEvent"
        return { code: msg.GetResponseCode(), body: msg.GetString(), error: msg.GetFailureReason() }
    end if
    xfer.AsyncCancel()
    return { code: 0, body: "", error: "Tiempo de espera agotado" }
end function

' Código HTTP de una petición HEAD (0 si no hubo respuesta). Sirve para comprobar
' una dirección de vídeo sin descargarla.
function HttpHead(url as string, headers as object, timeoutMs as integer) as integer
    port = CreateObject("roMessagePort")
    xfer = HttpNew(url, headers, port)
    if not xfer.AsyncHead() then return 0
    msg = wait(timeoutMs, port)
    if type(msg) = "roUrlEvent" then return msg.GetResponseCode()
    xfer.AsyncCancel()
    return 0
end function

' Varios GET a la vez (hasta `parallel` simultáneos). Devuelve los cuerpos en el
' mismo orden que las URL; "" para los que fallen.
function HttpGetMany(urls as object, headers as object, parallel as integer, timeoutMs as integer) as object
    port = CreateObject("roMessagePort")
    bodies = []
    for each url in urls
        bodies.Push("")
    end for
    active = {}
    nextIndex = 0
    done = 0
    clock = CreateObject("roTimespan")
    while done < urls.Count()
        while active.Count() < parallel and nextIndex < urls.Count()
            xfer = HttpNew(urls[nextIndex], headers, port)
            if xfer.AsyncGetToString()
                active[xfer.GetIdentity().ToStr()] = { xfer: xfer, index: nextIndex }
            else
                done = done + 1
            end if
            nextIndex = nextIndex + 1
        end while
        if active.Count() = 0 then exit while
        remaining = timeoutMs - clock.TotalMilliseconds()
        if remaining <= 0 then exit while
        msg = wait(remaining, port)
        if type(msg) = "roUrlEvent"
            key = msg.GetSourceIdentity().ToStr()
            entry = active[key]
            if entry <> invalid
                if msg.GetResponseCode() = 200 then bodies[entry.index] = msg.GetString()
                active.Delete(key)
                done = done + 1
            end if
        end if
    end while
    for each key in active
        active[key].xfer.AsyncCancel()
    end for
    return bodies
end function
