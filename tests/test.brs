sub main()
    m.fail = 0
    m.total = 0
    ' --- Util
    check("id watch", UVideoIdFromInput("https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=3"), "dQw4w9WgXcQ")
    check("id short", UVideoIdFromInput("https://youtu.be/dQw4w9WgXcQ"), "dQw4w9WgXcQ")
    check("id shorts", UVideoIdFromInput("youtube.com/shorts/abcDEF12345?x=1"), "abcDEF12345")
    check("id bare", UVideoIdFromInput("dQw4w9WgXcQ"), "dQw4w9WgXcQ")
    check("word not id", UVideoIdFromInput("guitarristas"), invalid)
    check("query not id", UVideoIdFromInput("musica para estudiar"), invalid)
    check("ago", UAgoText(3 * 86400), "hace 3 días")
    check("ago1", UAgoText(3700), "hace 1 hora")
    check("dig", UDig({ "a": [{ "b": "x" }] }, ["a", "0", "b"]), "x")
    check("dig miss", UDig({ "a": [] }, ["a", "0", "b"]), invalid)
    check("xml", UXmlEscape("a&b<c"), "a&amp;b&lt;c")
    check("join", UJoin(["a", "", "b"]), "a · b")

    ' --- Listas
    json = ParseJson(ReadAsciiFile("pkg:/tests/search.json"))
    r = YtListResult(json, true)
    ' 3 vídeos + 1 lista (la lista se reconoce; el filtro de tipo la separa de los vídeos).
    check("search count hide shorts", r.items.Count(), 4)
    check("search videos only", YtFilterResults(r.items, invalid).Count(), 3)
    check("search playlist parsed", YtFilterResults(r.items, { type: "playlist" })[0].id, "PLxxxx")
    check("search cont", r.cont, "TOKEN123")
    check("v1 id", r.items[0].id, "AAAAAAAAAAa")
    check("v1 title", r.items[0].title, "Primer vídeo")
    check("v1 channel", r.items[0].channel, "Canal Uno")
    check("v1 channelid", r.items[0].channelid, "UC1111111111111111111111")
    check("v1 dur", r.items[0].dur, "12:34")
    check("v1 views", r.items[0].views, "1,2 M de vistas")
    check("case-sensitive ids kept", r.items[1].id, "aaaaaaaaaaA")
    check("live", r.items[1].live, true)
    check("lockup title", r.items[2].title, "Vídeo lockup")
    check("lockup dur", r.items[2].dur, "3:21")
    check("lockup channel", r.items[2].channel, "Canal Tres")
    check("lockup when", r.items[2].when, "hace 2 días")
    r2 = YtListResult(json, false)
    check("search count with shorts", r2.items.Count(), 6)
    check("search videos with shorts", YtFilterResults(r2.items, invalid).Count(), 5)

    ' --- RSS
    items = YtParseFeed(ReadAsciiFile("pkg:/tests/feed.txt"), 1794700800)
    check("feed count", items.Count(), 2)
    check("feed id", items[0].id, "VIDEOID0001")
    check("feed title", items[0].title, "Tom & Jerry " + Chr(34) + "hoy" + Chr(34))
    check("feed channel", items[0].channel, "Mi Canal")
    check("feed channelid", items[0].channelid, "UCabc")
    check("feed sortkey", items[0].sortkey, "2026-11-10T15:00:07+00:00")
    check("feed short", items[1].short, true)
    print "feed when: "; items[0].when

    ' --- DASH
    player = ParseJson(ReadAsciiFile("pkg:/tests/player.json"))
    built = DashBuild(player["streamingData"]["adaptiveFormats"], 720, 213)
    mpd = built.xml
    check("dash probe audio", built.urls[0], "https://gv.example/videoplayback?a=1&itag=140")
    check("dash probe video", built.urls[1], "https://gv.example/videoplayback?a=1&itag=136")
    print mpd
    check("mpd has 720", mpd.Instr("height=" + Chr(34) + "720" + Chr(34)) >= 0, true)
    check("mpd no 1080", mpd.Instr("1080") >= 0, false)
    check("mpd no vp9", mpd.Instr("vp9") >= 0, false)
    check("mpd 30fps preferred", mpd.Instr("id=" + Chr(34) + "136" + Chr(34)) >= 0, true)
    check("mpd no 60fps dup", mpd.Instr("id=" + Chr(34) + "298" + Chr(34)) >= 0, false)
    check("mpd audio original", mpd.Instr("id=" + Chr(34) + "140" + Chr(34)) >= 0, true)
    check("mpd no dubbed", mpd.Instr("dubbed") >= 0, false)
    check("mpd escaped", mpd.Instr("&amp;itag=136") >= 0, true)
    check("mpd no cipher fmt", mpd.Instr("id=" + Chr(34) + "135" + Chr(34)) >= 0, false)
    check("mpd ranges", mpd.Instr("indexRange=" + Chr(34) + "741-1200" + Chr(34)) >= 0, true)
    low = DashBuild(player["streamingData"]["adaptiveFormats"], 144, 213).xml
    check("fallback lowest", low.Instr("height=" + Chr(34) + "360" + Chr(34)) >= 0, true)
    check("muxed", YtMuxedUrl(player["streamingData"]["formats"]), "https://gv.example/videoplayback?itag=18")
    check("no formats", DashBuild(invalid, 720, 10).xml, "")

    ' --- Contexto
    ctx = FormatJson(YtContext(CfgPlayerClients()[2], "VIS"))
    check("clients", CfgPlayerClients().Count(), 4)
    rx = CreateObject("roRegex", "^(https?://\S+)\s*$", "m").Match("#EXTM3U" + Chr(10) + "#EXT-X-STREAM-INF:BANDWIDTH=1" + Chr(10) + "https://m.example/a/b.m3u8" + Chr(10))
    check("hls variant regex", rx[1], "https://m.example/a/b.m3u8")
    print ctx
    check("ctx camelCase", ctx.Instr(Chr(34) + "androidSdkVersion" + Chr(34) + ":32") >= 0, true)
    check("ctx visitor", ctx.Instr(Chr(34) + "visitorData" + Chr(34)) >= 0, true)
    check("ctx clientName", ctx.Instr(Chr(34) + "clientName" + Chr(34) + ":" + Chr(34) + "ANDROID_VR") >= 0, true)

    ' --- Almacén
    StoreClearAll()
    it = { id: "abcDEF12345", title: "T", channel: "C", channelid: "UCx", dur: "1:00" }
    check("save", StoreToggleSaved(it), "on")
    check("is saved", StoreIsSaved("abcDEF12345"), true)
    check("case", StoreIsSaved("ABCDEF12345"), false)
    check("unsave", StoreToggleSaved(it), "off")
    check("sub", StoreToggleSub("UCx", "C"), "on")
    check("subbed", StoreIsSubscribed("UCx"), true)
    check("unsub", StoreToggleSub("UCx", "C"), "off")
    s = StoreSettings()
    check("default q", s.quality, 720)
    s.quality = 1080
    s.sponsor = false
    StoreSaveSettings(s)
    s2 = StoreSettings()
    check("saved q", s2.quality, 1080)
    check("saved sponsor", s2.sponsor, false)
    check("kept shorts", s2.shorts, false)


    ' --- Filtros de búsqueda (valores comprobados contra YouTube real en tests/live)
    check("p base", SearchParams(invalid), "EgIQAQ%3D%3D")
    check("p defaults", SearchParams(SearchDefaultFilters()), "EgIQAQ%3D%3D")
    check("p popular", SearchParams({ sort: 3 }), "CAMSAhAB")
    check("p hour", SearchParams({ date: 1 }), "EgQIARAB")
    check("p today", SearchParams({ date: 2 }), "EgQIAhAB")
    check("p week", SearchParams({ date: 3 }), "EgQIAxAB")
    check("p month", SearchParams({ date: 4 }), "EgQIBBAB")
    check("p year", SearchParams({ date: 5 }), "EgQIBRAB")
    check("p short", SearchParams({ dur: 1 }), "EgQQARgB")
    check("p medium", SearchParams({ dur: 3 }), "EgQQARgD")
    check("p long", SearchParams({ dur: 2 }), "EgQQARgC")
    check("p live", SearchParams({ type: "live" }), "EgQQAUAB")
    check("p channel", SearchParams({ type: "channel" }), "EgIQAg%3D%3D")
    check("p playlist", SearchParams({ type: "playlist" }), "EgIQAw%3D%3D")
    check("p combo", SearchParams({ sort: 3, date: 4, dur: 3 }), "CAMSBggEEAEYAw%3D%3D")
    ' Orden por fecha retirado por YouTube: ya no se genera.
    check("p date sort gone", SearchParams({ sort: 2 }), "EgIQAQ%3D%3D")
    check("p wrong kinds", SearchParams({ sort: "3", date: "x", type: 5, dur: true }), "EgIQAQ%3D%3D")
    check("p channel resets", SearchParams({ type: "channel", sort: 3, date: 2, dur: 1 }), "EgIQAg%3D%3D")
    check("p live keeps date", SearchParams({ type: "live", date: 2 }), "EgYIAhABQAE%3D")
    check("bytes popular", FormatJson(SearchParamBytes({ sort: 3 })), "[8,3,18,2,16,1]")
    n = SearchNormalizeFilters({ type: "playlist", dur: 2 })
    check("norm playlist dur", n.dur, 0)
    check("norm keeps type", n.type, "playlist")
    check("chip default", SearchChipText(SearchDefaultFilters(), "sort"), "Ordenar: Relevancia")
    check("chip recent", SearchChipText({ sort: 9 }, "sort"), "Ordenar: Más recientes")
    check("p recent is local", SearchParams({ sort: 9 }), "EgIQAQ%3D%3D")
    check("p recent + week", SearchParams({ sort: 9, date: 3 }), "EgQIAxAB")
    check("sorts by age", SearchSortsByAge({ sort: 9 }), true)
    check("sorts by age no", SearchSortsByAge({ sort: 3 }), false)
    check("chip dur", SearchChipText({ dur: 3 }, "dur"), "Duración: 4-20 min")
    check("chip type", SearchChipText({ type: "live" }, "type"), "Tipo: En directo")
    check("applies type", SearchFilterApplies({ type: "channel" }, "type"), true)
    check("applies date channel", SearchFilterApplies({ type: "channel" }, "date"), false)
    check("applies date video", SearchFilterApplies({ type: "video" }, "date"), true)
    check("is default", SearchFilterIsDefault({ sort: 0 }, "sort"), true)
    check("not default", SearchFilterIsDefault({ sort: 3 }, "sort"), false)
    check("summary none", SearchFiltersSummary(SearchDefaultFilters()), "")
    check("summary", SearchFiltersSummary({ sort: 3, date: 2, type: "live" }), "En directo · Más vistos primero · Hoy")
    for each name in ["sort", "date", "type", "dur"]
        for each option in SearchFilterOptions(name)
            check("chip fits " + name + " " + option.short, (SearchFilterTitle(name) + ": " + option.short).Len() <= 22, true)
        end for
    end for

    ' --- Base64 (RFC 4648), UTF-8 y URL
    check("b64 empty", UBase64([]), "")
    check("b64 f", UBase64(UUtf8Bytes("f")), "Zg==")
    check("b64 fo", UBase64(UUtf8Bytes("fo")), "Zm8=")
    check("b64 foo", UBase64(UUtf8Bytes("foo")), "Zm9v")
    check("b64 foob", UBase64(UUtf8Bytes("foob")), "Zm9vYg==")
    check("b64 fooba", UBase64(UUtf8Bytes("fooba")), "Zm9vYmE=")
    check("b64 foobar", UBase64(UUtf8Bytes("foobar")), "Zm9vYmFy")
    check("b64 high", UBase64([255, 254, 253]), "//79")
    check("url", UUrlEncode("a b&c=d/é?"), "a%20b%26c%3Dd%2F%C3%A9%3F")
    check("url safe", UUrlEncode("AZaz09-_.~"), "AZaz09-_.~")
    check("url emoji", UUrlEncode("pan 🎵"), "pan%20%F0%9F%8E%B5")
    check("url cjk", UUrlEncode(Chr(26085)), "%E6%97%A5")
    check("bytelen", UByteLen("añ🎵"), 7)
    check("bytelen ascii", UByteLen("hola"), 4)
    check("same kind", USameKind(1, "1"), false)
    check("same kind num", USameKind(1, 2.5), true)
    check("same kind inv", USameKind(invalid, invalid), false)

    ' --- Fechas de los resultados
    check("age es h", SearchAgeSeconds("hace 3 horas"), 10800)
    check("age es d", SearchAgeSeconds("Emitido hace 2 días"), 172800)
    check("age en", SearchAgeSeconds("3 hours ago"), 10800)
    check("age en streamed", SearchAgeSeconds("Streamed 5 days ago"), 432000)
    check("age min", SearchAgeSeconds("hace 59 minutos"), 3540)
    check("age mes", SearchAgeSeconds("hace 2 meses"), 5184000)
    check("age año", SearchAgeSeconds("hace 1 año"), 31536000)
    check("age none", SearchAgeSeconds(""), -1)
    check("age invalid", SearchAgeSeconds(invalid), -1)
    check("age text", SearchAgeSeconds("ayer"), -1)
    check("keep hour 1h", SearchKeepByDate({ when: "hace 1 hora" }, 1), true)
    check("drop hour 2h", SearchKeepByDate({ when: "hace 2 horas" }, 1), false)
    check("drop hour 12h en", SearchKeepByDate({ when: "12 hours ago" }, 1), false)
    check("keep today 1d", SearchKeepByDate({ when: "hace 1 día" }, 2), true)
    check("drop today 2d", SearchKeepByDate({ when: "hace 2 días" }, 2), false)
    check("keep week", SearchKeepByDate({ when: "hace 1 semana" }, 3), true)
    check("keep month 4w", SearchKeepByDate({ when: "hace 4 semanas" }, 4), true)
    check("drop month 2m", SearchKeepByDate({ when: "hace 2 meses" }, 4), false)
    check("keep year 11m", SearchKeepByDate({ when: "hace 11 meses" }, 5), true)
    check("drop year 2y", SearchKeepByDate({ when: "hace 2 años" }, 5), false)
    check("keep no date", SearchKeepByDate({ when: "" }, 1), true)
    check("keep any", SearchKeepByDate({ when: "hace 9 años" }, 0), true)
    items = [
        { kind: "video", when: "hace 1 hora" }
        { kind: "video", when: "hace 12 horas" }
        { kind: "channel", when: "" }
        { kind: "video", when: "" }
    ]
    check("filter hour", YtFilterResults(items, { date: 1 }).Count(), 2)
    check("filter channels", YtFilterResults(items, { type: "channel" }).Count(), 1)
    check("filter all videos", YtFilterResults(items, invalid).Count(), 3)

    ' --- Lista de la pantalla de búsqueda
    recents = ["Pan casero", "recetas de pasta", "pan de muerto", "guitarra", "panqueques", "el pan"]
    rows = SearchRows(recents, [], "", 4)
    check("rows empty count", rows.Count(), 4)
    check("rows empty kind", rows[0].kind, "recent")
    rows = SearchRows(recents, ["pan casero", "pan dulce", "Pan de Muerto", "panadería"], "pan", 8)
    check("rows prefix first", rows[0].text, "Pan casero")
    check("rows prefix 2", rows[1].text, "pan de muerto")
    check("rows recents cap", rows[2].text, "panqueques")
    check("rows then suggest", rows[3].kind, "suggest")
    check("rows dedupe", rows[3].text, "pan dulce")
    check("rows total", rows.Count(), 5)
    rows = SearchRows(recents, ["el pan de cada dia"], "el p", 8)
    check("rows contains", rows[0].text, "el pan")
    rows = SearchRows([], ["a", "b", "c"], "x", 2)
    check("rows max", rows.Count(), 2)
    rows = SearchRows(["a", "A"], [], "", 5)
    check("rows dedupe case", rows.Count(), 1)

    ' --- Sugerencias reales de YouTube (tests/live-samples, capturadas en CI)
    sug = YtParseSuggest(ReadAsciiFile("pkg:/tests/live-samples/sugerencias_youtube.txt"))
    check("sug yt count", sug.Count() >= 5, true)
    check("sug yt first", sug[0], "pan casero")
    sug = YtParseSuggest(ReadAsciiFile("pkg:/tests/live-samples/sugerencias_firefox.txt"))
    check("sug ff count", sug.Count() >= 5, true)
    check("sug ff first", sug[0], "pan casero")
    check("sug jsonp", YtParseSuggest("window.google.ac.h([" + Chr(34) + "q" + Chr(34) + ",[[" + Chr(34) + "uno" + Chr(34) + ",0],[" + Chr(34) + "dos" + Chr(34) + ",0]],{}])").Count(), 2)
    check("sug garbage", YtParseSuggest("<html>error</html>").Count(), 0)
    check("sug empty", YtParseSuggest("").Count(), 0)
    check("sug bad shape", YtParseSuggest("[1,2,3]").Count(), 0)
    check("sug max 10", YtParseSuggest("[" + Chr(34) + "q" + Chr(34) + ",[" + Chr(34) + "1" + Chr(34) + "," + Chr(34) + "2" + Chr(34) + "," + Chr(34) + "3" + Chr(34) + "," + Chr(34) + "4" + Chr(34) + "," + Chr(34) + "5" + Chr(34) + "," + Chr(34) + "6" + Chr(34) + "," + Chr(34) + "7" + Chr(34) + "," + Chr(34) + "8" + Chr(34) + "," + Chr(34) + "9" + Chr(34) + "," + Chr(34) + "10" + Chr(34) + "," + Chr(34) + "11" + Chr(34) + "]]").Count(), 10)
    check("suggest url", YtSuggestUrl("pan ñ").Instr("&q=pan%20%C3%B1") > 0, true)
    check("suggest url utf8", YtSuggestUrl("x").Instr("ie=utf-8&oe=utf-8") > 0, true)
    check("link url", SearchLooksLikeLink("https://youtu.be/dQw4w9WgXcQ"), true)
    check("link id", SearchLooksLikeLink("dQw4w9WgXcQ"), true)
    check("link words", SearchLooksLikeLink("pan casero"), false)
    check("link path", SearchLooksLikeLink("canal/videos"), true)

    ' --- Orden por fecha propio (YouTube ya no lo hace)
    sorted = SearchSortByAge([
        { id: "a", when: "hace 2 días" }
        { id: "b", when: "" }
        { id: "c", when: "hace 3 horas" }
        { id: "d", when: "hace 1 año" }
        { id: "e", when: "5 minutes ago" }
    ])
    order = ""
    for each item in sorted
        order = order + item.id
    end for
    check("sort by age", order, "ecadb")
    check("sort by age clean", sorted[0].DoesExist("agekey"), false)
    check("sort by age empty", SearchSortByAge([]).Count(), 0)
    mix = YtItemFromLockup({ "contentId": "RDabc", "contentType": "LOCKUP_CONTENT_TYPE_PLAYLIST" })
    check("mix skipped", mix, invalid)

    ' --- Analizador con respuestas reales de YouTube (canal, lista, «show», directo, vídeo)
    parts = []
    for each name in ["channelRenderer", "lockup_LOCKUP_CONTENT_TYPE_PLAYLIST", "lockup_LOCKUP_CONTENT_TYPE_SHOW", "videoRenderer_live", "videoRenderer"]
        parts.Push(ParseJson(ReadAsciiFile("pkg:/tests/live-samples/" + name + ".json")))
    end for
    live = YtListResult({ "contents": parts }, true)
    check("live parsed", live.items.Count(), 5)
    ch = live.items[0]
    check("ch kind", ch.kind, "channel")
    check("ch id", ch.id, "UC2zeO_TL70Yx8bswPmod0vg")
    check("ch title", ch.title, "cooking videos")
    check("ch thumb https", ch.thumb.Left(23), "https://yt3.ggpht.com/f")
    check("ch thumb big", ch.thumb.Instr("s176") > 0, true)
    check("ch meta", ch.views, "@mosescookingvideos · 35.7K subscribers")
    pl = live.items[1]
    check("pl kind", pl.kind, "playlist")
    check("pl id", pl.id, "PLtIqkw7GCACH8L1KxBP6Rn_IyA43v0NI8")
    check("pl title", pl.title, "Miniature Cooking")
    check("pl channel", pl.channel, "Miniature Cooking")
    check("pl count", pl.count, "167 videos")
    check("pl thumb", pl.thumb.Left(27), "https://i.ytimg.com/vi/ySOZ")
    check("pl no views", pl.views, "")
    sh = live.items[2]
    check("show is list", sh.kind, "playlist")
    check("show id", sh.id, "PLcl0kBajtGOxxqzYF5xZgC10iamoTqVD1")
    check("show count", sh.count, "369 episodes")
    check("show channel", sh.channel, "Allrecipes")
    lv = live.items[3]
    check("live kind", lv.kind, "video")
    check("live flag", lv.live, true)
    check("live no dur", lv.dur, "")
    vd = live.items[4]
    check("video kind", vd.kind, "video")
    check("video not live", vd.live, false)
    check("video has dur", vd.dur <> "", true)
    check("video has when", SearchAgeSeconds(vd.when) > 0, true)
    check("filter keeps lists", YtFilterResults(live.items, { type: "playlist" }).Count(), 2)
    check("filter keeps channel", YtFilterResults(live.items, { type: "channel" }).Count(), 1)
    check("filter keeps videos", YtFilterResults(live.items, { type: "video" }).Count(), 2)

    ' --- Búsquedas recientes
    StoreClearAll()
    check("history default on", StoreSettings().history, true)
    check("suggest default on", StoreSettings().suggest, true)
    StoreAddSearch("  pan   casero ")
    StoreAddSearch("Guitarra")
    StoreAddSearch("PAN CASERO")
    list = StoreSearches()
    check("searches dedupe", list.Count(), 2)
    check("searches newest first", list[0], "PAN CASERO")
    check("searches clean", StoreCleanSearch("  a   b  "), "a b")
    check("searches long", StoreCleanSearch(String(150, "x")).Len(), 100)
    StoreAddSearch("")
    check("searches skip empty", StoreSearches().Count(), 2)
    for i = 1 to 30
        StoreAddSearch("consulta " + i.ToStr())
    end for
    check("searches cap", StoreSearches().Count(), CfgLimits().searches)
    check("searches newest kept", StoreSearches()[0], "consulta 30")
    StoreRemoveSearch("CONSULTA 30")
    check("searches remove", StoreSearches()[0], "consulta 29")
    s3 = StoreSettings()
    s3.history = false
    StoreSaveSettings(s3)
    StoreAddSearch("no se guarda")
    check("searches off", StoreSearches()[0], "consulta 29")
    StoreAddHistory({ id: "abcDEF12345", title: "T" })
    check("history off", StoreRead("history", []).Count(), 0)
    s3.history = true
    StoreSaveSettings(s3)
    StoreAddHistory({ id: "abcDEF12345", title: "T", channel: "C", channelid: "UCx", dur: "1:00" })
    StoreToggleSaved({ id: "zzzDEF12345", title: "S", channel: "C", channelid: "UCx", dur: "1:00" })
    StoreClearHistory()
    check("clear history", StoreRead("history", []).Count() + StoreSearches().Count(), 0)
    check("clear history keeps saved", StoreIsSaved("zzzDEF12345"), true)

    ' --- Límite de 16 KB del registro
    StoreClearAll()
    long = String(70, "x")
    for i = 1 to 40
        StoreToggleSaved({ id: "s" + Right("0000000000" + i.ToStr(), 10), title: long, channel: String(30, "c"), channelid: "UC" + String(22, "a"), dur: "1:23:45" })
        StoreToggleSub("UC" + Right(String(22, "0") + i.ToStr(), 22), String(30, "n"))
    end for
    check("budget saved ascii all fit", StoreRead("saved", []).Count(), 40)
    check("budget subs ascii all fit", StoreSubs().Count(), 40)
    for i = 1 to 15
        StoreAddHistory({ id: "h" + Right("0000000000" + i.ToStr(), 10), title: long, channel: String(30, "c"), channelid: "UC" + String(22, "a"), dur: "12:34" })
    end for
    for i = 1 to 20
        StoreAddSearch(String(60, "q") + i.ToStr())
    end for
    used = StoreUsedBytes("")
    print "registro, peor caso ASCII: "; used; " bytes; historial "; StoreRead("history", []).Count(); "; búsquedas "; StoreSearches().Count()
    check("budget under limit", used <= CfgLimits().bytes, true)
    check("budget history kept some", StoreRead("history", []).Count() >= 5, true)
    check("budget newest history", StoreRead("history", [])[0].id, "h0000000015")
    check("budget settings still save", StoreSaveSettings(StoreSettings()), true)
    ' Títulos con caracteres de 3 bytes: guardar debe avisar en vez de fallar en silencio.
    StoreClearAll()
    wide = String(70, Chr(26085))
    outcome = ""
    for i = 1 to 40
        outcome = StoreToggleSaved({ id: "w" + Right("0000000000" + i.ToStr(), 10), title: wide, channel: String(30, Chr(26085)), channelid: "UC" + String(22, "a"), dur: "1:00" })
        if outcome = "full" then exit for
    end for
    check("budget wide nospace reported", outcome, "nospace")
    check("budget wide under limit", StoreUsedBytes("") <= CfgLimits().bytes, true)
    check("budget wide saved consistent", StoreRead("saved", []).Count() < 40, true)

    ' --- Historial oculto si está desactivado; espacio que se recupera
    StoreClearAll()
    StoreAddHistory({ id: "visible0001", title: "T", channel: "C", channelid: "UCx", dur: "1:00" })
    StoreAddSearch("algo")
    check("visible history", StoreVisibleHistory().Count(), 1)
    check("in history", StoreIsInHistory("visible0001"), true)
    s4 = StoreSettings()
    s4.history = false
    StoreSaveSettings(s4)
    check("hidden history", StoreVisibleHistory().Count(), 0)
    check("hidden searches", StoreVisibleSearches().Count(), 0)
    check("kept while hidden", StoreRead("history", []).Count(), 1)
    s4.history = true
    StoreSaveSettings(s4)
    StoreRemoveHistory("visible0001")
    check("remove history", StoreIsInHistory("visible0001"), false)
    ' Guardar un vídeo cuando el historial y las búsquedas ocupan el espacio: se recortan ellos.
    StoreClearAll()
    StoreRawWrite("history", FormatJson([{ id: "x", title: String(6000, "h") }, { id: "y", title: String(3400, "h") }]))
    StoreRawWrite("searches", FormatJson([String(3500, "s"), String(2500, "s")]))
    check("reclaim starts full", StoreUsedBytes("") > CfgLimits().bytes - 200, true)
    outcome = StoreToggleSaved({ id: "reclaim0001", title: String(70, "t"), channel: "C", channelid: "UCx", dur: "1:00" })
    check("reclaim saved", outcome, "on")
    check("reclaim under limit", StoreUsedBytes("") <= CfgLimits().bytes, true)
    check("reclaim searches first", StoreSearches().Count() < 2, true)
    check("notice key counted", StoreKeys().Count(), 6)
    ' Historial sin sitio para todo: se recorta lo más antiguo y se conserva lo último visto.
    StoreClearAll()
    StoreRawWrite("saved", FormatJson([{ id: "big", title: String(13500, "g") }]))
    for i = 1 to 15
        StoreAddHistory({ id: "t" + Right("0000000000" + i.ToStr(), 10), title: String(70, "x"), channel: String(30, "c"), channelid: "UC" + String(22, "a"), dur: "12:34" })
    end for
    trimmed = StoreRead("history", [])
    check("trim needed", trimmed.Count() < 15 and trimmed.Count() > 0, true)
    check("trim keeps newest", trimmed[0].id, "t0000000015")
    check("trim drops oldest", trimmed[trimmed.Count() - 1].id <> "t0000000001", true)
    check("trim under limit", StoreUsedBytes("") <= CfgLimits().bytes, true)

    print "comprobaciones: "; m.total
    if m.fail = 0 then print "ALL OK" else print "FAILED: "; m.fail
end sub

sub check(name as string, got as dynamic, want as dynamic)
    m.total = m.total + 1
    ok = false
    if got = invalid or want = invalid
        ok = (got = invalid and want = invalid)
    else
        ok = (got = want)
    end if
    if not ok
        m.fail = m.fail + 1
        print "FAIL "; name; " got="; got; " want="; want
    end if
end sub
