' Reproduce un vídeo probando, por orden, las fuentes que entrega cada cliente
' de YouTube. Nunca vuelve al menú en silencio: si nada funciona, se queda en
' una pantalla que explica qué se intentó.

sub init()
    m.video = m.top.findNode("video")
    m.overlay = m.top.findNode("overlay")
    m.status = m.top.findNode("status")
    m.step = m.top.findNode("step")
    m.details = m.top.findNode("details")
    m.hint = m.top.findNode("hint")
    m.skip = m.top.findNode("skip")
    m.skipText = m.top.findNode("skipText")
    m.skipTimer = m.top.findNode("skipTimer")
    m.watchTimer = m.top.findNode("watchTimer")

    m.item = invalid
    m.reqid = 0
    m.clientIndex = 0
    m.sources = []
    m.sourceIndex = 0
    m.current = invalid
    m.info = invalid
    m.segments = []
    m.started = false
    m.failed = false
    m.lastError = ""
    m.log = []
    m.serial = 0
    m.lastSkip = -1
    m.skipClock = CreateObject("roTimespan")
    m.start = 0
    m.saveClock = CreateObject("roTimespan")
    m.lastPosition = 0
    m.pendingSeek = -1

    m.video.notificationInterval = 0.5
    m.video.observeField("state", "onState")
    m.video.observeField("position", "onPosition")
    m.skipTimer.observeField("fire", "onSkipTimer")
    m.watchTimer.observeField("fire", "onWatchTimer")
end sub

sub onActive()
    if m.top.active
        if m.failed then m.top.setFocus(true) else m.video.setFocus(true)
    else
        saveProgress()
        m.reqid = m.reqid + 1
        m.watchTimer.control = "stop"
        m.video.control = "stop"
    end if
end sub

function isLive() as boolean
    if m.info = invalid then return false
    return UTrue(m.info.live)
end function

' Guarda por dónde va el vídeo para «Vistos recientemente».
sub saveProgress()
    if not m.started or m.item = invalid or isLive() then return
    duration = Int(m.video.duration)
    if duration <= 0 then return
    StoreSetProgress(m.item.id, Int(m.video.position), duration)
    m.saveClock.Mark()
end sub

' Informa del estado al celular (si hay alguno conectado, la escena lo reenvía).
sub emitState(code as integer)
    if m.item = invalid then return
    duration = 0
    if m.started then duration = Int(m.video.duration)
    if duration <= 0 and m.info <> invalid then duration = UInt(m.info.duration)
    position = 0.0
    if m.started then position = m.video.position
    m.lastPosition = position
    m.top.caststate = { code: code, time: position, dur: duration, videoid: m.item.id }
end sub

sub onRemote()
    command = m.top.remote
    if command = invalid then return
    kind = UStr(command.type)
    if kind = "pause"
        if m.started then m.video.control = "pause"
    else if kind = "play"
        if m.started
            if m.video.state = "paused" then m.video.control = "resume"
        end if
    else if kind = "seek"
        if m.started
            m.video.seek = UInt(command.time)
        else
            m.pendingSeek = UInt(command.time)
        end if
    else if kind = "speed"
        if m.started and m.video.hasField("playbackSpeed") and not isLive()
            m.video.playbackSpeed = command.speed
        end if
    end if
end sub

sub onItem()
    m.item = m.top.item
    m.clientIndex = 0
    m.segments = []
    m.started = false
    m.failed = false
    m.lastError = ""
    m.log = []
    m.info = invalid
    m.current = invalid
    m.start = UInt(m.item.start)
    m.pendingSeek = -1
    requestStreams()
    emitState(3)
    if StoreSettings().sponsor
        task = CreateObject("roSGNode", "ApiTask")
        task.observeField("result", "onSponsor")
        task.request = { op: "sponsor", id: m.item.id, reqid: m.reqid }
        task.control = "run"
        m.sponsorTask = task
    end if
end sub

sub showLoading(stepText as string)
    m.status.text = "Cargando..."
    m.step.text = stepText
    m.step.visible = true
    m.details.visible = false
    m.hint.visible = false
    m.overlay.visible = true
end sub

sub note(text as string)
    m.log.Push(text)
    saveDiagnostics("")
end sub

sub saveDiagnostics(heading as string)
    lines = []
    if heading <> "" then lines.Push(heading)
    lines.Append(m.log)
    title = ""
    if m.item <> invalid then title = UStr(m.item.id)
    m.global.lastdiag = { video: title, lines: lines }
end sub

sub requestStreams()
    clients = CfgPlayerClients()
    showLoading("Pidiendo el vídeo a YouTube (" + (m.clientIndex + 1).ToStr() + " de " + clients.Count().ToStr() + ")")
    task = CreateObject("roSGNode", "ApiTask")
    task.observeField("result", "onStreams")
    task.request = { op: "player", id: m.item.id, clientindex: m.clientIndex, reqid: m.reqid }
    task.control = "run"
    m.playerTask = task
end sub

sub onStreams(event as object)
    result = event.getData()
    if result = invalid or result.reqid <> m.reqid then return
    if result.diag <> invalid and result.diag <> "" then note(result.diag)
    if m.info = invalid or UStr(result.title) <> "" then m.info = result
    if result.sources = invalid or result.sources.Count() = 0
        if result.error <> invalid and result.error <> "" then m.lastError = result.error
        nextClient()
        return
    end if
    m.sources = result.sources
    m.sourceIndex = 0
    playSource()
end sub

sub nextClient()
    m.clientIndex = m.clientIndex + 1
    if m.clientIndex < CfgPlayerClients().Count()
        requestStreams()
    else
        showFailure()
    end if
end sub

sub showFailure()
    m.failed = true
    ' El celular deja de mostrar «cargando».
    emitState(-1)
    m.watchTimer.control = "stop"
    message = m.lastError
    if message = "" then message = "No se pudo reproducir este vídeo."
    m.status.text = message
    m.step.visible = false
    text = "Qué se intentó:"
    for each line in m.log
        text = text + Chr(10) + "- " + line
    end for
    m.details.text = text
    m.details.visible = true
    m.hint.text = "OK: abrir en la app de YouTube de la Roku (con anuncios)     Atrás: volver"
    m.hint.visible = true
    m.overlay.visible = true
    saveDiagnostics("No se pudo reproducir: " + message)
    if m.top.active then m.top.setFocus(true)
end sub

sub playSource()
    if m.sourceIndex >= m.sources.Count()
        nextClient()
        return
    end if
    source = m.sources[m.sourceIndex]
    m.current = source
    title = UStr(m.info.title)
    if title = "" then title = UStr(m.item.title)

    content = CreateObject("roSGNode", "ContentNode")
    content.title = title
    if source.kind = "dash"
        server = m.global.dashserver
        server.manifest = source.mpd
        m.serial = m.serial + 1
        content.url = "http://127.0.0.1:" + server.port.ToStr() + "/video" + m.serial.ToStr() + ".mpd"
        content.streamformat = "dash"
    else if source.kind = "hls"
        content.url = source.url
        content.streamformat = "hls"
        ' Límite de calidad para listas adaptativas, en kbps.
        limits = { "360": 1200, "480": 2500, "720": 5000, "1080": 9000 }
        limit = limits[StoreSettings().quality.ToStr()]
        if limit <> invalid then content.maxbandwidth = limit
    else
        content.url = source.url
        content.streamformat = "mp4"
    end if
    if UTrue(m.info.live)
        content.live = true
    else if m.start > 0
        content.playStart = m.start
    end if

    ' YouTube solo sirve el vídeo al mismo cliente que lo pidió: el reproductor
    ' debe presentarse con su mismo User-Agent.
    content.httpheaders = ["User-Agent: " + source.ua]
    agent = m.video.getHttpAgent()
    if agent <> invalid
        agent.SetCertificatesFile("common:/certs/ca-bundle.crt")
        agent.InitClientCertificates()
        agent.SetHeaders({ "User-Agent": source.ua })
    end if

    showLoading("Abriendo el vídeo (" + UStr(source.client) + ", " + source.kind + ")")
    m.video.content = content
    m.video.control = "play"
    m.watchTimer.control = "stop"
    m.watchTimer.control = "start"
    if m.top.active then m.video.setFocus(true)
end sub

' La fuente actual no sirve: se anota el motivo y se prueba la siguiente.
sub sourceFailed(reason as string)
    m.watchTimer.control = "stop"
    label = "fuente"
    if m.current <> invalid then label = UStr(m.current.client) + " " + UStr(m.current.kind)
    note(label + ": " + reason)
    m.lastError = "La Roku no pudo reproducir este vídeo."
    m.video.control = "stop"
    m.sourceIndex = m.sourceIndex + 1
    playSource()
end sub

sub onWatchTimer()
    if m.started or m.failed then return
    sourceFailed("no empezó en 30 s (estado " + UStr(m.video.state) + ")")
end sub

sub onState()
    state = m.video.state
    if m.started and (state = "playing" or state = "paused" or state = "buffering") then emitState(CastStateCode(state))
    if m.started and state = "paused" then saveProgress()
    if state = "playing"
        m.watchTimer.control = "stop"
        m.overlay.visible = false
        if not m.started
            m.started = true
            m.saveClock.Mark()
            if m.pendingSeek >= 0
                m.video.seek = m.pendingSeek
                m.pendingSeek = -1
            end if
            if m.current <> invalid then note("Reproduciendo con " + UStr(m.current.client) + " " + UStr(m.current.kind))
            entry = {
                id: m.item.id
                title: UStr(m.info.title)
                channel: UStr(m.info.author)
                channelid: UStr(m.info.channelid)
                dur: UStr(m.item.dur)
            }
            if entry.title = "" then entry.title = UStr(m.item.title)
            if entry.dur = "" and not isLive() and UInt(m.info.duration) > 0 then entry.dur = UClock(UInt(m.info.duration))
            StoreAddHistory(entry)
            emitState(1)
        end if
    else if state = "error"
        detail = "error " + UStr(m.video.errorCode)
        if UStr(m.video.errorMsg) <> "" then detail = detail + " " + UStr(m.video.errorMsg)
        if m.started
            ' Falló a mitad de la reproducción: no se reintenta desde el principio.
            note("a mitad del vídeo: " + detail)
            m.video.control = "stop"
            m.lastError = "La reproducción se interrumpió."
            showFailure()
        else
            sourceFailed(detail)
        end if
    else if state = "finished"
        if m.started
            if not isLive() then StoreSetProgress(m.item.id, Int(m.video.duration), Int(m.video.duration))
            emitState(0)
            m.top.action = { act: "finished" }
        else
            ' «Terminado» sin haber mostrado nada: YouTube rechazó los fragmentos.
            sourceFailed("terminó sin reproducir nada")
        end if
    end if
end sub

sub onSponsor(event as object)
    result = event.getData()
    if result = invalid or result.reqid <> m.reqid then return
    if result.segments <> invalid then m.segments = result.segments
end sub

' SponsorBlock: al entrar en un tramo marcado se salta a su final.
sub onPosition()
    if not m.started then return
    position = m.video.position
    ' Un salto (adelantar o retroceder) se comunica al celular al momento.
    if Abs(position - m.lastPosition) > 3 then emitState(CastStateCode(m.video.state))
    m.lastPosition = position
    if m.saveClock.TotalMilliseconds() > 120000 then saveProgress()
    if m.segments.Count() = 0 then return
    for each segment in m.segments
        if position >= segment.first and position < segment.last - 1
            ' Tras saltar, la posición tarda un instante en actualizarse: no se repite el salto.
            if m.lastSkip = segment.last and m.skipClock.TotalMilliseconds() < 4000 then return
            m.lastSkip = segment.last
            m.skipClock.Mark()
            duration = m.video.duration
            if duration > 0 and segment.last >= duration - 2
                if not isLive() then StoreSetProgress(m.item.id, Int(duration), Int(duration))
                m.video.control = "stop"
                emitState(0)
                m.top.action = { act: "finished" }
            else
                m.video.seek = segment.last
                m.skipText.text = "Se saltó: " + CfgSponsorLabel(UStr(segment.category))
                m.skip.visible = true
                m.skipTimer.control = "start"
            end if
            return
        end if
    end for
end sub

sub onSkipTimer()
    m.skip.visible = false
end sub

' Último recurso: abrir el vídeo en la app oficial de YouTube de la Roku.
sub openInYouTubeApp()
    manager = CreateObject("roAppManager")
    if manager = invalid or FindMemberFunction(manager, "LaunchApp") = invalid
        m.hint.text = "Esta Roku no permite abrir la app de YouTube desde aquí.     Atrás: volver"
        return
    end if
    m.hint.text = "Abriendo la app de YouTube..."
    manager.LaunchApp("837", "", { "contentId": m.item.id, "mediaType": "movie" })
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.failed and (key = "OK" or key = "play")
        openInYouTubeApp()
        return true
    end if
    return false
end function
