sub init()
    m.video = m.top.findNode("video")
    m.overlay = m.top.findNode("overlay")
    m.status = m.top.findNode("status")
    m.skip = m.top.findNode("skip")
    m.skipText = m.top.findNode("skipText")
    m.skipTimer = m.top.findNode("skipTimer")

    m.item = invalid
    m.reqid = 0
    m.clientIndex = 0
    m.sources = []
    m.sourceIndex = 0
    m.info = invalid
    m.segments = []
    m.started = false
    m.failed = false
    m.lastError = ""
    m.serial = 0
    m.lastSkip = -1
    m.skipClock = CreateObject("roTimespan")

    m.video.notificationInterval = 0.5
    m.video.observeField("state", "onState")
    m.video.observeField("position", "onPosition")
    m.skipTimer.observeField("fire", "onSkipTimer")
end sub

sub onActive()
    if m.top.active
        m.video.setFocus(true)
    else
        m.reqid = m.reqid + 1
        m.video.control = "stop"
    end if
end sub

sub onItem()
    m.item = m.top.item
    m.clientIndex = 0
    m.segments = []
    m.started = false
    m.failed = false
    requestStreams()
    if StoreSettings().sponsor
        task = CreateObject("roSGNode", "ApiTask")
        task.observeField("result", "onSponsor")
        task.request = { op: "sponsor", id: m.item.id, reqid: m.reqid }
        task.control = "run"
        m.sponsorTask = task
    end if
end sub

sub showStatus(text as string)
    m.status.text = text
    m.overlay.visible = true
end sub

sub requestStreams()
    showStatus("Cargando...")
    task = CreateObject("roSGNode", "ApiTask")
    task.observeField("result", "onStreams")
    task.request = { op: "player", id: m.item.id, clientindex: m.clientIndex, reqid: m.reqid }
    task.control = "run"
    m.playerTask = task
end sub

sub onStreams(event as object)
    result = event.getData()
    if result = invalid or result.reqid <> m.reqid then return
    if result.sources = invalid or result.sources.Count() = 0
        if result.error <> invalid and result.error <> "" then m.lastError = result.error
        nextClient()
        return
    end if
    m.info = result
    m.sources = result.sources
    m.sourceIndex = 0
    playSource()
end sub

sub nextClient()
    m.clientIndex = m.clientIndex + 1
    if m.clientIndex < CfgPlayerClients().Count()
        requestStreams()
        return
    end if
    m.failed = true
    message = m.lastError
    if message = "" then message = "No se pudo reproducir este vídeo."
    showStatus(message + Chr(10) + Chr(10) + "Pulsa Atrás para volver.")
end sub

sub playSource()
    ' Se descartan las fuentes DASH si el servidor local no llegó a arrancar.
    dashPort = 0
    server = m.global.dashserver
    if server <> invalid then dashPort = server.port
    while m.sourceIndex < m.sources.Count()
        if m.sources[m.sourceIndex].kind <> "dash" or dashPort > 0 then exit while
        m.sourceIndex = m.sourceIndex + 1
    end while
    if m.sourceIndex >= m.sources.Count()
        nextClient()
        return
    end if

    source = m.sources[m.sourceIndex]
    title = UStr(m.info.title)
    if title = "" then title = UStr(m.item.title)

    content = CreateObject("roSGNode", "ContentNode")
    content.title = title
    if source.kind = "dash"
        server.manifest = source.mpd
        m.serial = m.serial + 1
        content.url = "http://127.0.0.1:" + dashPort.ToStr() + "/video" + m.serial.ToStr() + ".mpd"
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
    if UTrue(m.info.live) then content.live = true

    agent = m.video.getHttpAgent()
    if agent <> invalid
        agent.SetCertificatesFile("common:/certs/ca-bundle.crt")
        agent.InitClientCertificates()
        agent.SetHeaders({ "User-Agent": source.ua })
    end if

    m.video.content = content
    m.video.control = "play"
    if m.top.active then m.video.setFocus(true)
end sub

sub onState()
    state = m.video.state
    if state = "playing"
        m.overlay.visible = false
        if not m.started
            m.started = true
            entry = {
                id: m.item.id
                title: UStr(m.info.title)
                channel: UStr(m.info.author)
                channelid: UStr(m.info.channelid)
                dur: UStr(m.item.dur)
            }
            if entry.title = "" then entry.title = UStr(m.item.title)
            StoreAddHistory(entry)
        end if
    else if state = "error"
        detail = UStr(m.video.errorMsg)
        m.lastError = "La Roku no pudo reproducir este vídeo."
        if detail <> "" then m.lastError = m.lastError + " (" + detail + ")"
        m.video.control = "stop"
        if m.started
            ' Falló a mitad de la reproducción: no se reintenta desde el principio.
            m.failed = true
            showStatus(m.lastError + Chr(10) + Chr(10) + "Pulsa Atrás para volver.")
        else
            m.sourceIndex = m.sourceIndex + 1
            playSource()
        end if
    else if state = "finished"
        m.top.action = { act: "close" }
    end if
end sub

sub onSponsor(event as object)
    result = event.getData()
    if result = invalid or result.reqid <> m.reqid then return
    if result.segments <> invalid then m.segments = result.segments
end sub

' SponsorBlock: al entrar en un tramo marcado se salta a su final.
sub onPosition()
    if m.segments.Count() = 0 then return
    position = m.video.position
    for each segment in m.segments
        if position >= segment.first and position < segment.last - 1
            ' Tras saltar, la posición tarda un instante en actualizarse: no se repite el salto.
            if m.lastSkip = segment.last and m.skipClock.TotalMilliseconds() < 4000 then return
            m.lastSkip = segment.last
            m.skipClock.Mark()
            duration = m.video.duration
            if duration > 0 and segment.last >= duration - 2
                m.video.control = "stop"
                m.top.action = { act: "close" }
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
