' Cliente del canal «Lounge» de YouTube (protocolo BrowserChannel):
'   1. pantalla (screenId) y token: pairing/generate_screen_id, get_lounge_token_batch
'   2. sesión: POST bc/bind -> SID y gsessionid
'   3. escucha: GET bc/bind en espera larga (~30 s); cada respuesta trae órdenes
'   4. estado: POST bc/bind con req0__sc=onStateChange, nowPlaying... (uno a la vez)
'
' Mientras se quiera la sesión, nunca se da por vencida: reintenta con esperas
' crecientes (hasta 30 s). Sin celulares vinculados por código, se cierra sola
' tras 15 minutos sin actividad.

sub init()
    m.top.functionName = "loungeLoop"
end sub

function loungeBase() as string
    return CfgLoungeBase()
end function

function loungeHeaders() as object
    return {
        "User-Agent": CfgWebClient().ua
        "Content-Type": "application/x-www-form-urlencoded"
        "Origin": "https://www.youtube.com"
    }
end function

sub loungeLoop()
    m.port = CreateObject("roMessagePort")
    for each field in ["wanted", "coderequest", "reset", "outgoing"]
        m.top.observeField(field, m.port)
    end for
    ' La escena puede haber pedido la sesión antes de que arrancara este hilo.
    m.wanted = UTrue(m.top.wanted)
    m.wantCode = false
    m.remotes = {}
    m.sendClock = CreateObject("roTimespan")
    m.state = { code: -1, time: 0, dur: 0, videoid: "", index: 0, listid: "", hasprev: false, hasnext: false }
    m.screen = ""
    m.token = ""
    m.sid = ""
    m.gsid = ""
    m.acked = -1
    m.ofs = 0
    m.rid = 10000 + Rnd(50000)
    m.outbox = []
    m.inflight = invalid
    m.poll = invalid
    m.pollClock = CreateObject("roTimespan")
    m.activity = CreateObject("roTimespan")
    m.problem = ""
    m.top.status = "idle"
    while true
        if m.wanted
            session()
        else
            dispatch(wait(0, m.port))
        end if
    end while
end sub

' --- Eventos -------------------------------------------------------------------

' Atiende cualquier evento: de la escena o la respuesta de un envío. Si un
' envío revela que la sesión ya no vale, lo anota en m.problem.
sub dispatch(msg as dynamic)
    kind = type(msg)
    if kind = "roSGNodeEvent"
        onNodeEvent(msg)
    else if kind = "roUrlEvent"
        if m.inflight <> invalid and msg.GetSourceIdentity() = m.inflight.GetIdentity()
            m.sendClock.Mark()
            m.inflight = invalid
            code = msg.GetResponseCode()
            if code <> 200
                outcome = classify(code)
                if outcome <> "" then m.problem = outcome
            end if
            flush()
        end if
    end if
end sub

sub onNodeEvent(msg as object)
    field = msg.GetField()
    if field = "wanted"
        m.wanted = UTrue(msg.GetData())
        if m.wanted then m.activity.Mark()
    else if field = "coderequest"
        m.wantCode = true
        m.wanted = true
        m.activity.Mark()
    else if field = "reset"
        ' Olvida la pantalla: los celulares vinculados dejan de ver esta tele.
        m.wanted = false
        m.screen = ""
        m.token = ""
        m.remotes = {}
        StoreResetCast()
    else if field = "outgoing"
        data = msg.GetData()
        if not UIsAA(data) then return
        full = UStr(data.videoid) <> UStr(m.state.videoid) or UTrue(data.full)
        if UTrue(data.hasprev) <> UTrue(m.state.hasprev) or UTrue(data.hasnext) <> UTrue(m.state.hasnext) then full = true
        m.state = data
        if UStr(data.videoid) <> "" then m.activity.Mark()
        if m.sid <> "" then sendMessages(CastStateMessages(m.state, full))
    end if
end sub

' --- Sesión -------------------------------------------------------------------

sub session()
    failures = 0
    m.top.status = "joining"
    while m.wanted
        if failures > 0
            ' 1, 2, 4, 8... hasta 30 s, con algo de azar para no coincidir con otras teles.
            delay = 1000
            for i = 2 to failures
                delay = delay * 2
            end for
            if delay > 30000 then delay = 30000
            waitFor(delay + Rnd(1000))
            if not m.wanted then exit while
        end if
        ok = prepare()
        if ok then ok = bind()
        if ok
            failures = 0
            m.top.screenid = m.screen
            m.top.token = m.token
            m.top.status = "ready"
            outcome = listen()
            closeChannel()
            m.top.token = ""
            if outcome = "token" then m.token = ""
            if outcome = "stop" then exit while
            if m.wanted then m.top.status = "joining"
            ' Volver a unirse siempre tras una pausa: evita un bucle si el servidor rechaza.
            failures = 1
        else
            failures = failures + 1
            if failures >= 3 then m.top.status = "error"
            if m.wantCode and failures >= 3
                m.wantCode = false
                m.top.coderesult = { code: "", error: "No se pudo conectar con YouTube. Revisa la red de la Roku." }
            end if
        end if
    end while
    closeChannel()
    m.top.token = ""
    m.top.status = "idle"
end sub

' Espera sin dejar de atender a la escena ni a los envíos en curso.
sub waitFor(ms as integer)
    clock = CreateObject("roTimespan")
    while clock.TotalMilliseconds() < ms and m.wanted
        msg = wait(ms - clock.TotalMilliseconds() + 1, m.port)
        if msg <> invalid then dispatch(msg)
    end while
end sub

function loungeIdentity() as object
    return { name: m.top.devicename, device: m.top.deviceid, token: m.token }
end function

function nextRid() as string
    m.rid = m.rid + 1
    return m.rid.ToStr()
end function

' Pantalla y token. La pantalla se guarda para que los celulares vinculados
' con código sigan reconociendo la tele en el próximo arranque.
function prepare() as boolean
    if m.screen = "" then m.screen = UStr(StoreCastIdentity().screen)
    if m.screen = ""
        response = HttpRequest("GET", loungeBase() + "pairing/generate_screen_id", loungeHeaders(), "", 15000)
        screen = response.body.Trim()
        if response.code <> 200 or screen = "" or screen.Len() > 200 or screen.Instr("<") >= 0 then return false
        m.screen = screen
        StoreSetCastScreen(screen)
    end if
    if m.token = ""
        response = HttpRequest("POST", loungeBase() + "pairing/get_lounge_token_batch", loungeHeaders(), CastForm([["screen_ids", m.screen]]), 15000)
        if response.code <> 200 then return false
        token = UStr(UDig(ParseJson(response.body), ["screens", "0", "loungeToken"]))
        if token = ""
            ' YouTube ya no reconoce la pantalla: se pide otra.
            m.screen = ""
            StoreSetCastScreen("")
            return false
        end if
        m.token = token
    end if
    return true
end function

function bind() as boolean
    m.sid = ""
    m.gsid = ""
    m.acked = -1
    m.ofs = 0
    m.problem = ""
    url = loungeBase() + "bc/bind?" + CastForm(CastBindPairs(loungeIdentity(), nextRid()))
    response = HttpRequest("POST", url, loungeHeaders(), "count=0", 15000)
    if response.code = 401
        m.token = ""
        return false
    end if
    if response.code <> 200 then return false
    readFrames(response.body)
    return m.sid <> "" and m.gsid <> ""
end function

sub closeChannel()
    if m.poll <> invalid then m.poll.AsyncCancel()
    m.poll = invalid
    if m.inflight <> invalid then m.inflight.AsyncCancel()
    m.inflight = invalid
    m.outbox = []
    m.sid = ""
    m.gsid = ""
    ' Los celulares tendrán que volver a anunciarse en la sesión nueva.
    m.remotes = {}
end sub

' Escucha hasta que haga falta reconectar ("rebind"), renovar el token
' ("token") o dejarlo ("stop").
function listen() as string
    errors = 0
    stalls = 0
    m.activity.Mark()
    startPoll()
    ' Lo que estaba pendiente de contar al celular se envía con la sesión nueva.
    if m.state.videoid <> "" then sendMessages(CastStateMessages(m.state, true))
    while true
        if m.wantCode then requestCode()
        if m.problem <> "" then return m.problem
        if not m.wanted then return "stop"
        ' Sin celulares vinculados, la sesión se cierra tras 15 min sin actividad;
        ' nunca con un celular conectado ni con un vídeo en curso.
        if m.activity.TotalMilliseconds() > 15 * 60000 and m.remotes.Count() = 0
            active = m.state.code = 1 or m.state.code = 2 or m.state.code = 3
            if not active and not StoreCastIdentity().paired and not StoreCodePending()
                m.wanted = false
                return "stop"
            end if
        end if
        ' Un envío sin respuesta en 15 s se da por perdido (los siguientes no esperan).
        if m.inflight <> invalid and m.sendClock.TotalMilliseconds() > 15000
            m.inflight.AsyncCancel()
            m.inflight = invalid
            flush()
        end if
        ' Si no se pudo abrir la espera, se reintenta (o se reconecta).
        if m.poll = invalid
            errors = errors + 1
            if errors > 3 then return "rebind"
            waitFor(1000 * errors)
            startPoll()
        end if
        ' El servidor contesta como mucho a los ~30 s; si no, la conexión se perdió.
        if m.poll <> invalid and m.pollClock.TotalMilliseconds() > 45000
            m.poll.AsyncCancel()
            m.poll = invalid
            errors = errors + 1
            if errors > 3 then return "rebind"
            startPoll()
        end if
        msg = wait(2000, m.port)
        if type(msg) = "roUrlEvent" and m.poll <> invalid and msg.GetSourceIdentity() = m.poll.GetIdentity()
            m.poll = invalid
            code = msg.GetResponseCode()
            if code = 200
                before = m.acked
                body = msg.GetString()
                readFrames(body)
                if m.sid = "" then return "rebind"
                if m.acked = before
                    ' Nada nuevo: una respuesta vacía o un bloque que no se pudo leer.
                    stalls = stalls + 1
                    if stalls >= 3 then return "rebind"
                    waitFor(1000 * stalls)
                else
                    stalls = 0
                    errors = 0
                end if
            else
                outcome = classify(code)
                if outcome <> "" then return outcome
                errors = errors + 1
                if errors > 3 then return "rebind"
                waitFor(1000 * errors)
            end if
            if not m.wanted then return "stop"
            if m.problem <> "" then return m.problem
            startPoll()
        else if msg <> invalid
            dispatch(msg)
        end if
    end while
    return "stop"
end function

function classify(code as integer) as string
    if code = 401 then return "token"
    if code = 400 or code = 404 or code = 410 then return "rebind"
    return ""
end function

sub startPoll()
    pairs = CastBindPairs(loungeIdentity(), "rpc")
    pairs.Append([["SID", m.sid], ["gsessionid", m.gsid], ["CI", "1"], ["TYPE", "xmlhttp"], ["AID", m.acked]])
    xfer = HttpNew(loungeBase() + "bc/bind?" + CastForm(pairs), loungeHeaders(), m.port)
    if xfer.AsyncGetToString()
        m.poll = xfer
    else
        m.poll = invalid
    end if
    m.pollClock.Mark()
end sub

sub readFrames(text as string)
    parsed = CastCommands(CastFrames(text), m.acked)
    m.acked = parsed.acked
    for each command in parsed.commands
        onCommand(command)
    end for
end sub

sub onCommand(command as object)
    kind = command.type
    if kind <> "noop" and kind <> "loungeStatus" and kind <> "c" and kind <> "S" then m.activity.Mark()
    if kind = "c"
        m.sid = UStr(command.args)
    else if kind = "S"
        m.gsid = UStr(command.args)
    else if kind = "getNowPlaying"
        sendMessages(CastStateMessages(m.state, true))
    else if kind = "getVolume"
        sendMessages([{ name: "onVolumeChanged", args: { "volume": "100", "muted": "false" } }])
    else
        forward = CastToScene(command)
        if forward <> invalid
            ' Un celular se conectó tras pedir un código: queda vinculado de forma permanente.
            if forward.type = "connected"
                if StoreCodePending() then StoreSetCastPaired(true)
                id = UStr(UDig(command.args, ["id"]))
                if id = "" then id = forward.name
                m.remotes[id] = true
            else if forward.type = "disconnected"
                id = UStr(UDig(command.args, ["id"]))
                if id = "" then id = forward.name
                m.remotes.Delete(id)
            end if
            m.top.command = forward
        end if
    end if
end sub

' Los mensajes se envían de uno en uno (como exige el protocolo); los que llegan
' mientras tanto se juntan y solo cuenta el último estado de cada tipo.
sub sendMessages(messages as object)
    if messages.Count() = 0 or m.sid = "" then return
    m.outbox.Append(messages)
    flush()
end sub

sub flush()
    if m.inflight <> invalid or m.outbox.Count() = 0 or m.sid = "" then return
    messages = CastMergeMessages(m.outbox)
    m.outbox = []
    pairs = CastBindPairs(loungeIdentity(), nextRid())
    pairs.Append([["SID", m.sid], ["gsessionid", m.gsid], ["AID", m.acked]])
    body = CastOutgoingForm(messages, m.ofs)
    xfer = HttpNew(loungeBase() + "bc/bind?" + CastForm(pairs), loungeHeaders(), m.port)
    if xfer.AsyncPostFromString(body)
        m.ofs = m.ofs + messages.Count()
        m.inflight = xfer
        m.sendClock.Mark()
    end if
end sub

' Código de 12 cifras para «Vincular con código de TV» en la app del celular.
sub requestCode()
    m.wantCode = false
    form = [
        ["lounge_token", m.token]
        ["screen_id", m.screen]
        ["screen_name", m.top.devicename]
        ["device_id", m.top.deviceid]
        ["access_type", "permanent"]
        ["app", "YT Clean"]
    ]
    response = HttpRequest("POST", loungeBase() + "pairing/get_pairing_code?ctx=pair", loungeHeaders(), CastForm(form), 15000)
    code = response.body.Trim()
    if response.code = 200 and CreateObject("roRegex", "^[0-9]{8,16}$", "").IsMatch(code)
        StoreSetCodeIssued()
        m.activity.Mark()
        m.top.coderesult = { code: CastFormatCode(code), error: "" }
    else
        m.top.coderesult = { code: "", error: "YouTube no generó el código (error " + response.code.ToStr() + ")." }
    end if
end sub
