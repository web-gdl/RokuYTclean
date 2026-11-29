' Acceso directo a YouTube (API InnerTube) desde la Roku: sin servidor intermedio,
' sin clave de API y sin cuenta. Equivale a lo que hace NewPipeExtractor en la
' app Android, reducido a lo que una Roku puede hacer.

function YtLocale() as object
    info = CreateObject("roDeviceInfo")
    language = "es"
    locale = info.GetCurrentLocale()
    if UIsStr(locale) and locale.Len() >= 2 then language = LCase(locale.Left(2))
    country = StoreSettings().region
    if country = "" then country = info.GetUserCountryCode()
    if not UIsStr(country) or country.Len() <> 2 then country = "US"
    return { hl: language, gl: UCase(country) }
end function

function YtContext(client as object, visitor as string) as object
    locale = YtLocale()
    data = {
        "clientName": client.name
        "clientVersion": client.version
        "hl": locale.hl
        "gl": locale.gl
    }
    if client.name <> "WEB" then data["userAgent"] = client.ua
    for each key in client.extra
        data[key] = client.extra[key]
    end for
    if visitor <> "" then data["visitorData"] = visitor
    return { "client": data }
end function

function YtHeaders(client as object, visitor as string) as object
    headers = {
        "Content-Type": "application/json"
        "User-Agent": client.ua
        "X-YouTube-Client-Name": client.id
        "X-YouTube-Client-Version": client.version
        "Origin": "https://www.youtube.com"
    }
    if visitor <> "" then headers["X-Goog-Visitor-Id"] = visitor
    return headers
end function

' POST a un punto de InnerTube. Devuelve { json, error }.
function YtPost(endpoint as string, client as object, body as object, visitor as string) as object
    body["context"] = YtContext(client, visitor)
    url = "https://www.youtube.com/youtubei/v1/" + endpoint + "?prettyPrint=false"
    response = HttpRequest("POST", url, YtHeaders(client, visitor), FormatJson(body), 20000)
    if response.code = 0 then return { json: invalid, error: "No hay conexión con YouTube. Revisa la red de la Roku." }
    json = ParseJson(response.body)
    if response.code <> 200 or not UIsAA(json)
        return { json: invalid, error: "YouTube respondió con el error " + response.code.ToStr() + "." }
    end if
    return { json: json, error: "" }
end function

' --- Listas de vídeos -------------------------------------------------------

function YtText(node as dynamic) as string
    if UIsStr(node) then return node
    if not UIsAA(node) then return ""
    if UIsStr(node["simpleText"]) then return node["simpleText"]
    if UIsStr(node["content"]) then return node["content"]
    runs = node["runs"]
    out = ""
    if UIsArray(runs)
        for each piece in runs
            if UIsAA(piece) and UIsStr(piece["text"]) then out = out + piece["text"]
        end for
    end if
    return out
end function

' kind: "video", "channel" o "playlist". thumb: miniatura (solo canales y listas;
' la de un vídeo se deduce de su ID). count: «167 vídeos» en las listas.
function YtNewItem(id as string) as object
    return { id: id, kind: "video", title: "", channel: "", channelid: "", dur: "", views: "", when: "", live: false, short: false, thumb: "", count: "" }
end function

' Dirección absoluta de una imagen de YouTube ("//yt3..." -> "https://yt3...").
function YtImageUrl(url as dynamic) as string
    text = UStr(url)
    if text.Left(2) = "//" then return "https:" + text
    return text
end function

' videoRenderer, gridVideoRenderer, compactVideoRenderer y playlistVideoRenderer.
function YtItemFromRenderer(renderer as dynamic) as dynamic
    if not UIsAA(renderer) or not UIsStr(renderer["videoId"]) then return invalid
    item = YtNewItem(renderer["videoId"])
    item.title = YtText(renderer["title"])
    for each key in ["ownerText", "longBylineText", "shortBylineText"]
        if item.channel = "" and renderer[key] <> invalid
            item.channel = YtText(renderer[key])
            item.channelid = UStr(UDig(renderer[key], ["runs", "0", "navigationEndpoint", "browseEndpoint", "browseId"]))
        end if
    end for
    item.dur = YtText(renderer["lengthText"])
    item.views = YtText(renderer["shortViewCountText"])
    if item.views = "" then item.views = YtText(renderer["viewCountText"])
    item.when = YtText(renderer["publishedTimeText"])
    overlays = renderer["thumbnailOverlays"]
    if UIsArray(overlays)
        for each overlay in overlays
            style = UStr(UDig(overlay, ["thumbnailOverlayTimeStatusRenderer", "style"]))
            if style = "LIVE" then item.live = true
            if style = "SHORTS" then item.short = true
            if item.dur = "" and style = "DEFAULT"
                item.dur = YtText(UDig(overlay, ["thumbnailOverlayTimeStatusRenderer", "text"]))
            end if
        end for
    end if
    ' Los directos se marcan también (o solo) con una insignia «LIVE».
    badges = renderer["badges"]
    if UIsArray(badges)
        for each badge in badges
            style = UStr(UDig(badge, ["metadataBadgeRenderer", "style"]))
            if style.Instr("LIVE_NOW") >= 0 then item.live = true
        end for
    end if
    if UDig(renderer, ["navigationEndpoint", "reelWatchEndpoint"]) <> invalid then item.short = true
    if item.live then item.dur = ""
    return item
end function

' channelRenderer: un canal en los resultados de búsqueda.
function YtItemFromChannel(renderer as dynamic) as dynamic
    if not UIsAA(renderer) or not UIsStr(renderer["channelId"]) then return invalid
    item = YtNewItem(renderer["channelId"])
    item.kind = "channel"
    item.title = YtText(renderer["title"])
    item.channel = item.title
    item.channelid = renderer["channelId"]
    thumbs = UDig(renderer, ["thumbnail", "thumbnails"])
    if UIsArray(thumbs) and thumbs.Count() > 0 then item.thumb = YtImageUrl(UDig(thumbs[thumbs.Count() - 1], ["url"]))
    ' YouTube pone el identificador (@nombre) y los suscriptores en campos cambiados según la versión.
    item.views = UJoin([YtText(renderer["subscriberCountText"]), YtText(renderer["videoCountText"])])
    return item
end function

' playlistRenderer: el formato antiguo de una lista en los resultados.
function YtItemFromPlaylist(renderer as dynamic) as dynamic
    if not UIsAA(renderer) or not UIsStr(renderer["playlistId"]) then return invalid
    item = YtNewItem(renderer["playlistId"])
    item.kind = "playlist"
    item.title = YtText(renderer["title"])
    item.channel = YtText(renderer["shortBylineText"])
    item.channelid = UStr(UDig(renderer, ["shortBylineText", "runs", "0", "navigationEndpoint", "browseEndpoint", "browseId"]))
    thumbs = UDig(renderer, ["thumbnails", "0", "thumbnails"])
    if UIsArray(thumbs) and thumbs.Count() > 0 then item.thumb = YtImageUrl(UDig(thumbs[thumbs.Count() - 1], ["url"]))
    count = UStr(renderer["videoCount"])
    if count <> "" then item.count = count + " vídeos"
    return item
end function

' lockupViewModel: el formato nuevo de tarjetas que YouTube va introduciendo.
' Sirve para vídeos y para listas (PLAYLIST, y SHOW o PODCAST, que también son listas).
function YtItemFromLockup(model as dynamic) as dynamic
    if not UIsAA(model) or not UIsStr(model["contentId"]) then return invalid
    contentType = UStr(model["contentType"])
    isVideo = (contentType = "LOCKUP_CONTENT_TYPE_VIDEO")
    isList = (contentType = "LOCKUP_CONTENT_TYPE_PLAYLIST" or contentType = "LOCKUP_CONTENT_TYPE_SHOW" or contentType = "LOCKUP_CONTENT_TYPE_PODCAST")
    if not isVideo and not isList then return invalid
    ' Las mezclas automáticas («Mix», RD…) no se pueden abrir como lista.
    if isList and model["contentId"].Left(2) = "RD" then return invalid
    item = YtNewItem(model["contentId"])
    meta = UDig(model, ["metadata", "lockupMetadataViewModel"])
    item.title = YtText(UDig(meta, ["title"]))
    rows = UDig(meta, ["metadata", "contentMetadataViewModel", "metadataRows"])
    if UIsArray(rows)
        for i = 0 to rows.Count() - 1
            parts = UDig(rows[i], ["metadataParts"])
            if UIsArray(parts)
                texts = []
                for each part in parts
                    texts.Push(YtText(UDig(part, ["text"])).Trim())
                end for
                if i = 0 and texts.Count() > 0
                    item.channel = texts[0]
                else if i = 1 and isVideo
                    if texts.Count() > 0 then item.views = texts[0]
                    if texts.Count() > 1 then item.when = texts[1]
                end if
            end if
        end for
    end if
    item.channelid = UStr(UFind(meta, "browseId"))
    if item.channelid.Left(2) <> "UC" then item.channelid = ""
    badge = UFind(model["contentImage"], "thumbnailBadgeViewModel")
    if isList
        item.kind = "playlist"
        sources = UFind(model["contentImage"], "sources")
        if UIsArray(sources) and sources.Count() > 0 then item.thumb = YtImageUrl(UDig(sources[0], ["url"]))
        if UIsAA(badge) then item.count = UStr(badge["text"])
        return item
    end if
    if UIsAA(badge)
        text = UStr(badge["text"])
        if CreateObject("roRegex", "^[0-9:]+$", "").IsMatch(text)
            item.dur = text
        else if UStr(badge["badgeStyle"]).Instr("LIVE") >= 0
            item.live = true
        end if
    end if
    return item
end function

function YtItemFromShort(model as dynamic) as dynamic
    id = UFind(UDig(model, ["onTap"]), "videoId")
    if not UIsStr(id) then id = UDig(model, ["videoId"])
    if not UIsStr(id) then return invalid
    item = YtNewItem(id)
    item.title = YtText(UDig(model, ["overlayMetadata", "primaryText"]))
    if item.title = "" then item.title = YtText(UDig(model, ["headline"]))
    item.views = YtText(UDig(model, ["overlayMetadata", "secondaryText"]))
    item.short = true
    return item
end function

' Recorre toda la respuesta y recoge los vídeos y el testigo de la página
' siguiente, estén donde estén. Así un cambio de maquetación de YouTube no
' rompe la búsqueda mientras conserve los mismos bloques.
sub YtCollect(node as dynamic, out as object)
    if UIsAA(node)
        for each key in node
            child = node[key]
            item = invalid
            handled = true
            if key = "videoRenderer" or key = "gridVideoRenderer" or key = "compactVideoRenderer" or key = "playlistVideoRenderer"
                item = YtItemFromRenderer(child)
            else if key = "channelRenderer"
                item = YtItemFromChannel(child)
            else if key = "playlistRenderer"
                item = YtItemFromPlaylist(child)
            else if key = "lockupViewModel"
                item = YtItemFromLockup(child)
            else if key = "shortsLockupViewModel" or key = "reelItemRenderer"
                item = YtItemFromShort(child)
            else if key = "continuationItemRenderer"
                token = UDig(child, ["continuationEndpoint", "continuationCommand", "token"])
                if UIsStr(token) then out.cont = token
            else
                handled = false
            end if
            if item <> invalid and item.title <> "" and not out.seen.DoesExist(item.id)
                out.seen[item.id] = true
                out.items.Push(item)
            end if
            if not handled and (UIsAA(child) or UIsArray(child)) then YtCollect(child, out)
        end for
    else if UIsArray(node)
        for each child in node
            if UIsAA(child) or UIsArray(child) then YtCollect(child, out)
        end for
    end if
end sub

function YtListResult(json as dynamic, hideShorts as boolean) as object
    out = { items: [], cont: "", seen: {} }
    out.seen.SetModeCaseSensitive()
    YtCollect(json, out)
    items = []
    for each item in out.items
        if not (hideShorts and item.short and item.kind = "video") then items.Push(item)
    end for
    return { items: items, cont: out.cont, error: "" }
end function

' Búsqueda (solo al enviar; sin tendencias ni recomendaciones) con los filtros de
' Search.brs. Solo se devuelven resultados del tipo elegido, y con un filtro de
' fecha se descartan los que YouTube cuela fuera de rango.
' «Más recientes»: YouTube ya no ordena por fecha, así que se piden hasta 3
' páginas por relevancia (unos 60 resultados) y se ordenan aquí por fecha. En ese
' modo no hay más páginas.
function YtSearch(query as string, cont as string, visitor as string, filters as dynamic) as object
    f = SearchNormalizeFilters(filters)
    byAge = SearchSortsByAge(f) and cont = ""
    pages = 1
    if byAge then pages = 3
    items = []
    nextCont = cont
    visitorOut = ""
    for page = 1 to pages
        if nextCont <> ""
            body = { "continuation": nextCont }
        else
            body = { "query": query, "params": SearchParams(f) }
        end if
        response = YtPost("search", CfgWebClient(), body, visitor)
        if response.error <> ""
            if items.Count() > 0 then exit for
            return { items: [], cont: "", error: response.error }
        end if
        if visitorOut = "" then visitorOut = UStr(UDig(response.json, ["responseContext", "visitorData"]))
        result = YtListResult(response.json, not StoreSettings().shorts)
        items.Append(YtFilterResults(result.items, f))
        nextCont = result.cont
        if nextCont = "" then exit for
    end for
    if byAge
        items = SearchSortByAge(items)
        nextCont = ""
    end if
    return { items: items, cont: nextCont, error: "", visitor: visitorOut }
end function

' Solo los resultados del tipo buscado y, con filtro de fecha, dentro del rango.
function YtFilterResults(items as object, filters as dynamic) as object
    f = SearchNormalizeFilters(filters)
    wanted = "video"
    if f.type = "channel" or f.type = "playlist" then wanted = f.type
    kept = []
    for each item in items
        if item.kind = wanted and SearchKeepByDate(item, f.date) then kept.Push(item)
    end for
    return kept
end function

' Vídeos de una lista de reproducción de YouTube.
function YtPlaylist(playlistId as string, name as string, cont as string, visitor as string) as object
    if cont <> ""
        body = { "continuation": cont }
    else
        body = { "browseId": "VL" + playlistId }
    end if
    response = YtPost("browse", CfgWebClient(), body, visitor)
    if response.error <> "" then return { items: [], cont: "", error: response.error }
    result = YtListResult(response.json, not StoreSettings().shorts)
    videos = []
    for each item in result.items
        if item.kind = "video" then videos.Push(item)
    end for
    result.items = videos
    title = YtText(UDig(response.json, ["metadata", "playlistMetadataRenderer", "title"]))
    if title = "" then title = name
    result.name = title
    return result
end function

' Pestaña «Vídeos» de un canal (no incluye Shorts ni directos pasados).
function YtChannel(channelId as string, name as string, cont as string, visitor as string) as object
    if cont <> ""
        body = { "continuation": cont }
    else
        body = { "browseId": channelId, "params": "EgZ2aWRlb3PyBgQKAjoA" }
    end if
    response = YtPost("browse", CfgWebClient(), body, visitor)
    if response.error <> "" then return { items: [], cont: "", error: response.error }
    result = YtListResult(response.json, not StoreSettings().shorts)
    title = UStr(UDig(response.json, ["metadata", "channelMetadataRenderer", "title"]))
    if title = "" then title = name
    for each item in result.items
        if item.channel = "" then item.channel = title
        if item.channelid = "" then item.channelid = channelId
    end for
    result.name = title
    return result
end function

' --- Sugerencias al escribir ------------------------------------------------

' Lista de sugerencias de la respuesta de suggestqueries. Admite los dos formatos
' conocidos: ["q", ["a", "b"]] y ["q", [["a", 0, [512]], ...], {...}], con o sin
' envoltorio JSONP ("window.google.ac.h(...)"). Devuelve como mucho 10 textos.
function YtParseSuggest(body as string) as object
    out = []
    first = body.Instr("[")
    if first < 0 then return out
    last = first
    position = body.Instr(first, "]")
    while position >= 0
        last = position
        position = body.Instr(position + 1, "]")
    end while
    json = ParseJson(body.Mid(first, last - first + 1))
    if not UIsArray(json) or json.Count() < 2 or not UIsArray(json[1]) then return out
    for each entry in json[1]
        value = invalid
        if UIsStr(entry)
            value = entry
        else if UIsArray(entry) and entry.Count() > 0 and UIsStr(entry[0])
            value = entry[0]
        end if
        if value <> invalid and value.Trim() <> "" and out.Count() < 10 then out.Push(value.Trim())
    end for
    return out
end function

function YtSuggestUrl(text as string) as string
    locale = YtLocale()
    return "https://suggestqueries-clients6.youtube.com/complete/search?client=youtube&ds=yt&xhr=t&ie=utf-8&oe=utf-8&hl=" + locale.hl + "&gl=" + locale.gl + "&q=" + UUrlEncode(text)
end function

' Sugerencias de YouTube para lo que se está escribiendo. Sin cookies ni cuenta.
function YtSuggest(text as string) as object
    if text.Trim() = "" then return { suggestions: [], error: "" }
    response = HttpRequest("GET", YtSuggestUrl(text), { "User-Agent": CfgWebClient().ua }, "", 5000)
    if response.code <> 200 then return { suggestions: [], error: "sin sugerencias" }
    return { suggestions: YtParseSuggest(response.body), error: "" }
end function

' --- Suscripciones ----------------------------------------------------------

' Vídeos de un RSS de canal de YouTube.
function YtParseFeed(xml as string, nowSeconds as integer) as object
    items = []
    entries = xml.Split("<entry>")
    idRegex = CreateObject("roRegex", "<yt:videoId>([^<]+)</yt:videoId>", "")
    titleRegex = CreateObject("roRegex", "<title>([^<]*)</title>", "")
    dateRegex = CreateObject("roRegex", "<published>([^<]+)</published>", "")
    nameRegex = CreateObject("roRegex", "<name>([^<]*)</name>", "")
    channelRegex = CreateObject("roRegex", "<yt:channelId>([^<]+)</yt:channelId>", "")
    for i = 1 to entries.Count() - 1
        entry = entries[i]
        id = idRegex.Match(entry)
        title = titleRegex.Match(entry)
        if id.Count() > 1 and title.Count() > 1
            item = YtNewItem(id[1])
            item.title = UXmlUnescape(title[1])
            name = nameRegex.Match(entry)
            if name.Count() > 1 then item.channel = UXmlUnescape(name[1])
            channel = channelRegex.Match(entry)
            if channel.Count() > 1 then item.channelid = channel[1]
            date = dateRegex.Match(entry)
            item.sortkey = ""
            if date.Count() > 1
                item.sortkey = date[1]
                item.when = UAgo(date[1], nowSeconds)
            end if
            if entry.Instr("/shorts/") >= 0 then item.short = true
            items.Push(item)
        end if
    end for
    return items
end function

' Novedades de los canales seguidos, de más reciente a más antigua. Usa los RSS
' públicos de YouTube: son pequeños y traen la fecha exacta.
function YtSubscriptions(channels as object) as object
    if channels.Count() = 0 then return { items: [], cont: "", error: "" }
    hideShorts = not StoreSettings().shorts
    urls = []
    for each channel in channels
        id = UStr(channel.id)
        if hideShorts and id.Left(2) = "UC"
            ' La lista UULF de un canal contiene solo sus vídeos normales (sin Shorts ni directos).
            urls.Push("https://www.youtube.com/feeds/videos.xml?playlist_id=UULF" + id.Mid(2))
        else
            urls.Push("https://www.youtube.com/feeds/videos.xml?channel_id=" + id)
        end if
    end for
    bodies = HttpGetMany(urls, { "User-Agent": CfgWebClient().ua }, 6, 25000)
    now = CreateObject("roDateTime").AsSeconds()
    all = []
    failed = 0
    for i = 0 to bodies.Count() - 1
        if bodies[i] = ""
            failed = failed + 1
        else
            items = YtParseFeed(bodies[i], now)
            count = 0
            for each item in items
                if count < 10 and not (hideShorts and item.short)
                    if item.channelid = "" then item.channelid = UStr(channels[i].id)
                    if item.channel = "" then item.channel = UStr(channels[i].name)
                    all.Push(item)
                    count = count + 1
                end if
            end for
        end if
    end for
    all.SortBy("sortkey", "r")
    while all.Count() > 150
        all.Pop()
    end while
    message = ""
    if all.Count() = 0 and failed > 0 then message = "No se pudieron cargar las novedades. Revisa la red de la Roku."
    return { items: all, cont: "", error: message }
end function

' --- Reproducción -----------------------------------------------------------

function YtPlayerClientCount() as integer
    return CfgPlayerClients().Count()
end function

' Pide los flujos de un vídeo con el cliente indicado y devuelve las fuentes
' que la Roku puede reproducir, por orden de preferencia:
'   dash: vídeo H.264 + audio AAC por separado (hasta la calidad elegida)
'   hls:  lista adaptativa de YouTube (directos y, si la hay, también vídeos)
'   mp4:  archivo único de 360p
' Cada fuente se comprueba con una petición real antes de darla por buena: si
' YouTube la rechaza (403) se descarta aquí, en vez de dejar al reproductor
' esperando. `diag` resume lo ocurrido para la pantalla de diagnóstico.
function YtPlayer(videoId as string, clientIndex as integer, visitor as string) as object
    client = CfgPlayerClients()[clientIndex]
    result = { sources: [], error: "", diag: "", title: "", author: "", channelid: "", duration: 0, live: false, client: client.name }
    body = {
        "videoId": videoId
        "contentCheckOk": true
        "racyCheckOk": true
        "playbackContext": { "contentPlaybackContext": { "html5Preference": "HTML5_PREF_WANTS" } }
    }
    response = YtPost("player", client, body, visitor)
    if response.error <> ""
        result.error = response.error
        result.diag = client.name + ": " + response.error
        return result
    end if
    json = response.json

    details = json["videoDetails"]
    if UIsAA(details)
        result.title = UStr(details["title"])
        result.author = UStr(details["author"])
        result.channelid = UStr(details["channelId"])
        result.duration = UInt(details["lengthSeconds"])
        if UTrue(details["isLive"]) then result.live = true
    end if

    status = UStr(UDig(json, ["playabilityStatus", "status"]))
    if status <> "OK"
        reason = UStr(UDig(json, ["playabilityStatus", "reason"]))
        if reason = "" then reason = YtText(UFind(json["playabilityStatus"], "reason"))
        if reason = "" then reason = "YouTube no permite reproducir este vídeo (" + status + ")."
        result.error = reason
        result.diag = client.name + ": " + status + " - " + UTruncate(reason, 70)
        return result
    end if

    streaming = json["streamingData"]
    if not UIsAA(streaming)
        result.error = "YouTube no devolvió ningún flujo para este vídeo."
        result.diag = client.name + ": respuesta OK pero sin flujos"
        return result
    end if

    notes = []
    adaptive = streaming["adaptiveFormats"]
    total = 0
    direct = 0
    if UIsArray(adaptive)
        total = adaptive.Count()
        for each format in adaptive
            if UIsAA(format)
                if UIsStr(format["url"]) then direct = direct + 1
            end if
        end for
    end if
    notes.Push("formatos " + direct.ToStr() + "/" + total.ToStr() + " con URL")

    quality = StoreSettings().quality
    probeHeaders = { "User-Agent": client.ua }

    if not result.live
        dash = DashBuild(adaptive, quality, result.duration)
        if dash.xml <> ""
            audioCode = HttpHead(dash.urls[0], probeHeaders, 8000)
            videoCode = HttpHead(dash.urls[1], probeHeaders, 8000)
            notes.Push("dash " + audioCode.ToStr() + "/" + videoCode.ToStr())
            if YtCodeOk(audioCode) and YtCodeOk(videoCode)
                result.sources.Push({ kind: "dash", mpd: dash.xml, url: "", ua: client.ua, client: client.name })
            end if
        else
            notes.Push("dash no")
        end if
    end if

    hls = UStr(streaming["hlsManifestUrl"])
    if hls <> ""
        hlsCode = YtProbeHls(hls, probeHeaders)
        notes.Push("hls " + hlsCode)
        if hlsCode.Instr("401") < 0 and hlsCode.Instr("403") < 0 and hlsCode.Instr("404") < 0 and hlsCode.Instr("410") < 0 and hlsCode <> "sin lista"
            result.sources.Push({ kind: "hls", url: hls, mpd: "", ua: client.ua, client: client.name })
        end if
    else
        notes.Push("hls no")
    end if

    if not result.live
        muxed = YtMuxedUrl(streaming["formats"])
        if muxed <> ""
            muxedCode = HttpHead(muxed, probeHeaders, 8000)
            notes.Push("mp4 " + muxedCode.ToStr())
            if YtCodeOk(muxedCode) then result.sources.Push({ kind: "mp4", url: muxed, mpd: "", ua: client.ua, client: client.name })
        else
            notes.Push("mp4 no")
        end if
    end if

    result.diag = client.name + ": " + UJoin(notes)
    if result.sources.Count() = 0
        result.error = "YouTube entregó el vídeo pero rechazó su descarga desde esta Roku."
    end if
    return result
end function

' Solo se descarta una fuente cuando YouTube la rechaza de forma explícita. Ante
' cualquier otra respuesta (o ninguna) se deja que lo intente el reproductor.
function YtCodeOk(code as integer) as boolean
    return not (code = 401 or code = 403 or code = 404 or code = 410)
end function

' Comprueba una lista HLS: la principal y su primera variante. Devuelve "200"
' si ambas responden, o el código (o motivo) del fallo como texto.
function YtProbeHls(url as string, headers as object) as string
    master = HttpRequest("GET", url, headers, "", 8000)
    if master.code <> 200 then return master.code.ToStr()
    if master.body.Instr("#EXTM3U") < 0 then return "sin lista"
    variant = CreateObject("roRegex", "^(https?://\S+)\s*$", "m").Match(master.body)
    if variant.Count() < 2 then return "200"
    inner = HttpRequest("GET", variant[1], headers, "", 8000)
    if inner.code <> 200 then return "variante " + inner.code.ToStr()
    return "200"
end function

' Dirección del MP4 con vídeo y audio juntos (normalmente 360p), o "".
function YtMuxedUrl(formats as dynamic) as string
    if not UIsArray(formats) then return ""
    best = ""
    bestHeight = 0
    for each format in formats
        if UIsAA(format) and UIsStr(format["url"]) and UStr(format["mimeType"]).Left(9) = "video/mp4"
            height = UInt(format["height"])
            if best = "" or (height > bestHeight and height <= 720)
                best = format["url"]
                bestHeight = height
            end if
        end if
    end for
    return best
end function

' --- SponsorBlock -----------------------------------------------------------

' Tramos a saltar, en segundos. Por privacidad se consulta por prefijo de hash:
' solo salen los 4 primeros caracteres del SHA-256 del ID del vídeo.
function YtSponsorSegments(videoId as string) as object
    bytes = CreateObject("roByteArray")
    bytes.FromAsciiString(videoId)
    digest = CreateObject("roEVPDigest")
    digest.Setup("sha256")
    prefix = digest.Process(bytes).Left(4)
    categories = FormatJson(CfgSponsorCategories()).EncodeUriComponent()
    url = "https://sponsor.ajay.app/api/skipSegments/" + prefix + "?categories=" + categories + "&actionType=skip"
    response = HttpRequest("GET", url, { "User-Agent": "YTClean" }, "", 8000)
    segments = []
    if response.code <> 200 then return segments
    json = ParseJson(response.body)
    if not UIsArray(json) then return segments
    for each video in json
        if UIsAA(video) and UStr(video["videoID"]) = videoId and UIsArray(video["segments"])
            for each entry in video["segments"]
                range = UDig(entry, ["segment"])
                if UIsArray(range) and range.Count() >= 2
                    first = range[0]
                    last = range[1]
                    if last - first >= 1 then segments.Push({ first: first, last: last, category: UStr(entry["category"]) })
                end if
            end for
        end if
    end for
    segments.SortBy("first")
    return segments
end function
