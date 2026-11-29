sub init()
    m.top.functionName = "execute"
end sub

sub execute()
    request = m.top.request
    op = UStr(request.op)
    visitor = UStr(m.global.visitordata)
    result = { items: [], cont: "", error: "" }

    if op = "search"
        result = YtSearch(UStr(request.query), UStr(request.cont), visitor, request.filters)
        if UStr(result.visitor) <> "" and visitor = "" then m.global.visitordata = result.visitor
    else if op = "channel"
        result = YtChannel(UStr(request.id), UStr(request.name), UStr(request.cont), visitor)
    else if op = "playlist"
        result = YtPlaylist(UStr(request.id), UStr(request.name), UStr(request.cont), visitor)
    else if op = "suggest"
        result = YtSuggest(UStr(request.text))
        result.text = UStr(request.text)
    else if op = "subs"
        result = YtSubscriptions(StoreSubs())
    else if op = "player"
        result = YtPlayer(UStr(request.id), UInt(request.clientindex), visitor)
        result = checkDashServer(result)
    else if op = "sponsor"
        result = { segments: YtSponsorSegments(UStr(request.id)) }
    end if

    result.reqid = UInt(request.reqid)
    result.op = op
    m.top.result = result
end sub

' Antes de ofrecer una fuente DASH se comprueba que el servidor local entrega el
' manifiesto completo; si no, se descarta y se usará HLS o MP4.
function checkDashServer(result as object) as object
    kept = []
    for each source in result.sources
        keep = true
        if source.kind = "dash"
            server = m.global.dashserver
            port = 0
            if server <> invalid then port = server.port
            note = "servidor local no arrancó"
            keep = false
            if port > 0
                server.manifest = source.mpd
                response = HttpRequest("GET", "http://127.0.0.1:" + port.ToStr() + "/prueba.mpd", {}, "", 4000)
                if response.code = 200 and response.body.Len() = source.mpd.Len()
                    keep = true
                    note = "servidor local OK"
                else
                    note = "servidor local falló (" + response.code.ToStr() + ")"
                end if
            end if
            result.diag = result.diag + " · " + note
        end if
        if keep then kept.Push(source)
    end for
    result.sources = kept
    if kept.Count() = 0 and result.error = "" then result.error = "No se pudo preparar ninguna fuente de vídeo."
    return result
end function
