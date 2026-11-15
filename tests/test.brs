sub main()
    m.fail = 0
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
    check("search count hide shorts", r.items.Count(), 3)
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
    check("search count with shorts", r2.items.Count(), 5)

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
    check("save", StoreToggleSaved(it), true)
    check("is saved", StoreIsSaved("abcDEF12345"), true)
    check("case", StoreIsSaved("ABCDEF12345"), false)
    check("unsave", StoreToggleSaved(it), false)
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

    if m.fail = 0 then print "ALL OK" else print "FAILED: "; m.fail
end sub

sub check(name as string, got as dynamic, want as dynamic)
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
