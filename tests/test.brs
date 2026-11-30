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


    ' --- Historial con progreso y búsquedas
    wipe()
    s3 = StoreSettings()
    check("history default on", s3.history, true)
    check("searches default on", s3.searches, true)
    check("suggest default on", s3.suggest, true)
    check("cast default on", s3.cast, true)
    check("fresh install no prompt", StoreNeedsHistoryPrompt(), false)
    check("fresh install history on", StoreSettings().history, true)
    StoreInitSettings()
    StoreAddHistory({ id: "fresh000001", title: "t", channel: "", channelid: "", dur: "" })
    check("fresh install stays on after first video", StoreSettings().history, true)
    check("fresh install no prompt later", StoreNeedsHistoryPrompt(), false)
    wipe()
    StoreWrite("settings", { quality: 480, history: false, sponsor: true })
    check("v1 off stays off", StoreSettings().history, false)
    check("v1 off asks", StoreNeedsHistoryPrompt(), true)
    check("migrate keeps quality", StoreSettings().quality, 480)
    StoreWrite("settings", { quality: 480, history: true })
    check("v1 on no prompt", StoreNeedsHistoryPrompt(), false)
    wipe()
    StoreWrite("saved", [])
    check("upgrade without settings asks", StoreNeedsHistoryPrompt(), true)
    check("upgrade without settings off", StoreSettings().history, false)
    off = StoreSettings()
    off.history = false
    StoreSaveSettings(off)
    check("v2 respects off", StoreSettings().history, false)
    wipe()
    on = StoreSettings()
    on.history = true
    StoreSaveSettings(on)
    vid = { id: "abcDEF12345", title: "Vídeo", channel: "C", channelid: "UCx", dur: "10:00" }
    StoreAddHistory(vid)
    StoreSetProgress("abcDEF12345", 125, 600)
    check("resume", StoreResumePosition("abcDEF12345"), 125)
    StoreAddHistory({ id: "abcDEF12345", title: "", channel: "", channelid: "", dur: "" })
    check("resume kept on re-add", StoreResumePosition("abcDEF12345"), 125)
    check("title kept on re-add", StoreRead("history", [])[0].title, "Vídeo")
    StoreSetProgress("abcDEF12345", 590, 600)
    check("near end resets", StoreResumePosition("abcDEF12345"), 0)
    StoreSetProgress("abcDEF12345", 10, 600)
    check("too early no resume", StoreResumePosition("abcDEF12345"), 0)
    check("unknown no resume", StoreResumePosition("zzzzzzzzzzz"), 0)
    StoreAddSearch("  Guitarra  ")
    StoreAddSearch("piano")
    StoreAddSearch("GUITARRA")
    sr = StoreSearches()
    check("searches dedupe", sr.Count(), 2)
    check("searches newest first", sr[0], "GUITARRA")
    for i = 1 to 20
        StoreAddSearch("q" + i.ToStr())
    end for
    check("searches capped", StoreSearches().Count(), 12)
    StoreDeleteSearch("q20")
    check("search deleted", StoreSearches()[0], "q19")
    StoreToggleSaved({ id: "keepme00001", title: "k", channel: "", channelid: "", dur: "" })
    StoreClearHistory()
    check("clear history keeps saved", StoreIsSaved("keepme00001"), true)
    check("clear history clears searches", StoreSearches().Count(), 0)
    StoreAddSearch("q19")
    StoreAddSearch("")
    check("empty search ignored", StoreSearches()[0], "q19")

    ' --- Sugerencias
    sg = YtParseSuggest("[" + Chr(34) + "gui" + Chr(34) + ",[" + Chr(34) + "gui" + Chr(34) + "," + Chr(34) + "guitarra" + Chr(34) + "," + Chr(34) + "Guitarra" + Chr(34) + "," + Chr(34) + "guía" + Chr(34) + "]]", "gui")
    check("suggest count", sg.Count(), 2)
    check("suggest first", sg[0], "guitarra")
    check("suggest accent", sg[1], "guía")
    check("suggest bad json", YtParseSuggest("window.google.ac.h([])", "x").Count(), 0)

    ' --- Formularios
    check("form", CastForm([["a b", "x&y"], ["n", 5]]), "a%20b=x%26y&n=5")
    pf = CastParseForm("pairingCode=abc-123&theme=cl&v=xyz+1&empty=&flag")
    check("parse form", pf["pairingCode"], "abc-123")
    check("parse form plus", pf["v"], "xyz 1")
    check("parse form empty", pf["empty"], "")
    check("parse form case", pf["pairingcode"], invalid)

    ' --- SSDP
    crlf = Chr(13) + Chr(10)
    search = "M-SEARCH * HTTP/1.1" + crlf + "HOST: 239.255.255.250:1900" + crlf + "MAN: " + Chr(34) + "ssdp:discover" + Chr(34) + crlf + "MX: 1" + crlf + "ST: urn:dial-multiscreen-org:service:dial:1" + crlf + crlf
    msg = CastParseSsdp(search)
    check("ssdp wanted", CastSsdpWanted(msg), true)
    check("ssdp lower headers", CastSsdpWanted(CastParseSsdp(search.Replace("MAN:", "Man:").Replace("ST:", "st:"))), true)
    check("ssdp roku ecp ignored", CastSsdpWanted(CastParseSsdp(search.Replace("urn:dial-multiscreen-org:service:dial:1", "roku:ecp"))), false)
    check("ssdp all", CastSsdpWanted(CastParseSsdp(search.Replace("urn:dial-multiscreen-org:service:dial:1", "ssdp:all"))), true)
    check("ssdp notify ignored", CastSsdpWanted(CastParseSsdp("NOTIFY * HTTP/1.1" + crlf + crlf)), false)
    check("ssdp garbage", CastSsdpWanted(CastParseSsdp("hola")), false)
    reply = CastSsdpReply("urn:dial-multiscreen-org:service:dial:1", "http://192.168.1.5:8099/dd.xml", "u-1")
    check("ssdp reply location", reply.Instr("LOCATION: http://192.168.1.5:8099/dd.xml" + crlf) >= 0, true)
    check("ssdp reply usn", reply.Instr("USN: uuid:u-1::urn:dial-multiscreen-org:service:dial:1") >= 0, true)
    check("ssdp reply ends", reply.Right(4), crlf + crlf)

    ' --- DIAL
    dd = CastDeviceXml("YT Clean · Sala & <Tele>", "u-1")
    check("dd escaped", dd.Instr("Sala &amp; &lt;Tele&gt;") >= 0, true)
    check("dd udn", dd.Instr("<UDN>uuid:u-1</UDN>") >= 0, true)
    app0 = CastAppXml({ screen: "", token: "", device: "d" })
    check("app no data", app0.Instr("additionalData") >= 0, false)
    app1 = CastAppXml({ screen: "S1", token: "T&1", device: "d" })
    check("app data", app1.Instr("<screenId>S1</screenId>") >= 0, true)
    check("app token escaped", app1.Instr("<loungeToken>T&amp;1</loungeToken>") >= 0, true)
    req = CastParseHttp("POST //apps/YouTube?x=1 HTTP/1.1" + crlf + "Host: a" + crlf + "Content-Length: 25" + crlf + crlf + "pairingCode=abc&theme=cl")
    check("http incomplete body", req.complete, false)
    req = CastParseHttp("POST //apps/YouTube?x=1 HTTP/1.1" + crlf + "Host: a" + crlf + "Content-Length: 24" + crlf + crlf + "pairingCode=abc&theme=cl")
    check("http complete", req.complete, true)
    check("http path", req.path, "/apps/YouTube")
    check("http method", req.method, "POST")
    check("http query", req.query["x"], "1")
    check("http body", CastParseForm(req.body)["pairingCode"], "abc")
    check("http no head yet", CastParseHttp("GET /dd.xml HTTP/1.1" + crlf).complete, false)
    resp = CastHttpResponse("200 OK", [["Application-URL", "http://x/apps"]], "ñ")
    check("http resp length bytes", resp.Instr("Content-Length: 2" + crlf) >= 0, true)

    ' --- Lounge
    f1 = "[[0,[" + Chr(34) + "c" + Chr(34) + "," + Chr(34) + "SID1" + Chr(34) + "," + Chr(34) + Chr(34) + ",8]],[1,[" + Chr(34) + "S" + Chr(34) + "," + Chr(34) + "GS1" + Chr(34) + "]]]"
    f2 = "[[2,[" + Chr(34) + "setPlaylist" + Chr(34) + ",{" + Chr(34) + "videoId" + Chr(34) + ":" + Chr(34) + "dQw4w9WgXcQ" + Chr(34) + "," + Chr(34) + "currentTime" + Chr(34) + ":" + Chr(34) + "12.7" + Chr(34) + "," + Chr(34) + "currentIndex" + Chr(34) + ":" + Chr(34) + "1" + Chr(34) + "," + Chr(34) + "videoIds" + Chr(34) + ":" + Chr(34) + "AAAAAAAAAAA,dQw4w9WgXcQ,bad" + Chr(34) + "}]],[3,[" + Chr(34) + "noop" + Chr(34) + "]]]"
    stream = CastByteLength(f1).ToStr() + Chr(10) + f1 + CastByteLength(f2).ToStr() + Chr(10) + f2
    frames = CastFrames(stream)
    check("frames count", frames.Count(), 2)
    check("frames first", frames[0], f1)
    utf = "[[4,[" + Chr(34) + "remoteConnected" + Chr(34) + ",{" + Chr(34) + "name" + Chr(34) + ":" + Chr(34) + "Teléfono de Ana" + Chr(34) + "}]]]"
    check("frames utf8 bytes", CastFrames(CastByteLength(utf).ToStr() + Chr(10) + utf)[0], utf)
    check("frames cut", CastFrames("50" + Chr(10) + "[[1]]").Count(), 0)
    ' Longitud en caracteres (no en bytes): también se lee.
    byChars = utf.Len().ToStr() + Chr(10) + utf + f1.Len().ToStr() + Chr(10) + f1
    fc = CastFrames(byChars)
    check("frames by chars count", fc.Count(), 2)
    check("frames by chars first", fc[0], utf)
    check("frames by chars second", fc[1], f1)
    check("frames junk", CastFrames("xyz").Count(), 0)
    parsed = CastCommands(frames, -1)
    check("cmd acked", parsed.acked, 3)
    check("cmd count", parsed.commands.Count(), 4)
    check("cmd sid", parsed.commands[0].args, "SID1")
    check("cmd gsid", parsed.commands[1].args, "GS1")
    again = CastCommands(frames, 2)
    check("cmd dedupe", again.commands.Count(), 1)
    scene = CastToScene(parsed.commands[2])
    check("scene playlist", scene.type, "playlist")
    check("scene ids filtered", scene.ids.Count(), 2)
    check("scene index", scene.index, 1)
    check("scene time", scene.time, 12)
    check("scene video", scene.videoid, "dQw4w9WgXcQ")
    lone = CastToScene({ type: "setPlaylist", args: { "videoId": "dQw4w9WgXcQ" } })
    check("scene lone ids", lone.ids.Count(), 1)
    check("scene lone index", lone.index, 0)
    mism = CastToScene({ type: "setPlaylist", args: { "videoId": "dQw4w9WgXcQ", "videoIds": "AAAAAAAAAAA", "currentIndex": "0" } })
    check("scene mismatch prepends", mism.ids[0], "dQw4w9WgXcQ")
    check("scene mismatch index", mism.index, 0)
    upd = CastToScene({ type: "updatePlaylist", args: { "videoIds": "AAAAAAAAAAA,BBBBBBBBBBB" } })
    check("scene update no video", upd.videoid, "")
    check("scene seek", CastToScene({ type: "seekTo", args: { "newTime": "61.9" } }).time, 61)
    check("scene stop", CastToScene({ type: "stopVideo", args: invalid }).type, "stop")
    check("scene connected", CastToScene({ type: "remoteConnected", args: { "name": "Pixel" } }).name, "Pixel")
    check("scene ignore", CastToScene({ type: "getVolume", args: invalid }), invalid)
    check("scene bad args", CastToScene({ type: "seekTo", args: "x" }).time, 0)

    msgs = CastStateMessages({ code: 1, time: 12.5, dur: 300, videoid: "dQw4w9WgXcQ", index: 1, hasprev: true, hasnext: false }, true)
    check("state msgs", msgs.Count(), 3)
    check("state nowplaying", msgs[0].name, "nowPlaying")
    check("state time", msgs[0].args["currentTime"], "12.5")
    check("state loaded", msgs[0].args["loadedTime"], "300")
    check("state hasnext", msgs[1].args["hasNext"], "false")
    check("state change", msgs[2].args["state"], "1")
    stopped = CastStateMessages({ code: -1, time: 0, dur: 0, videoid: "" }, true)
    check("stopped msgs", stopped.Count(), 3)
    check("stopped empty", stopped[0].args.Count(), 0)
    check("stopped state", stopped[2].args["state"], "-1")
    check("stopped not full", CastStateMessages({ code: -1, videoid: "" }, false).Count(), 0)
    merged = CastMergeMessages([{ name: "onStateChange", args: { "state": "3" } }, { name: "nowPlaying", args: {} }, { name: "onStateChange", args: { "state": "1" } }])
    check("merge count", merged.Count(), 2)
    check("merge order", merged[0].name, "nowPlaying")
    check("merge last", merged[1].args["state"], "1")
    check("origin none", CastAllowedOrigin(""), true)
    check("origin app", CastAllowedOrigin("package:com.google.android.youtube"), true)
    check("origin yt", CastAllowedOrigin("https://www.youtube.com"), true)
    check("origin evil", CastAllowedOrigin("http://evil.example"), false)
    check("origin null", CastAllowedOrigin("null"), false)
    check("host ok", CastAllowedHost("192.168.1.5:9087", "192.168.1.5"), true)
    check("host rebind", CastAllowedHost("evil.example:9087", "192.168.1.5"), false)
    check("host missing", CastAllowedHost("", "192.168.1.5"), true)
    check("private 192", CastIsPrivateIp("192.168.0.9"), true)
    check("private 172", CastIsPrivateIp("172.20.1.1"), true)
    check("public", CastIsPrivateIp("8.8.8.8"), false)
    check("private bad", CastIsPrivateIp("10.0.0"), false)
    head = CastHeadOnly(CastHttpResponse("200 OK", [], "cuerpo"))
    check("head no body", head.Right(4), crlf + crlf)
    check("head keeps length", head.Instr("Content-Length: 6") > 0, true)
    form = CastOutgoingForm([{ name: "onStateChange", args: { "state": "2" } }], 5)
    check("out count", form.Instr("count=1&ofs=5&req0__sc=onStateChange") = 0, true)
    check("out arg", form.Instr("req0_state=2") > 0, true)
    check("num int", CastNum(12), "12")
    check("num float", CastNum(3.05), "3.05")
    check("num zero frac", CastNum(7.0), "7")
    check("num big", CastNum(3599.999), "3599.999")
    check("num neg", CastNum(-2.5), "0")
    check("code", CastStateCode("paused"), 2)
    check("code none", CastStateCode("stopped"), -1)
    check("pair code", CastFormatCode("123456789012"), "123 456 789 012")
    check("is id", CastIsVideoId("dQw4w9WgXcQ"), true)
    check("is id bad", CastIsVideoId("dQw4w9WgXc"), false)
    bp = CastBindPairs({ name: "YT Clean", device: "d1", token: "t1" }, "rpc")
    check("bind rid", CastForm(bp).Instr("RID=rpc") > 0, true)
    check("bind token", CastForm(bp).Instr("loungeIdToken=t1") > 0, true)
    check("random id", CastRandomId().Len(), 12)
    check("no code pending", StoreCodePending(), false)
    StoreSetCodeIssued()
    check("code pending", StoreCodePending(), true)
    StoreSetCastPaired(true)
    check("paired clears pending", StoreCodePending(), false)
    StoreResetCast()
    check("reset unpairs", StoreCastIdentity().paired, false)
    check("clock", UClock(332), "5:32")
    check("clock h", UClock(3723), "1:02:03")
    check("clock 0", UClock(5), "0:05")

    ' ===== 0.3.0: filtros, tipos de resultado y listas =====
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

    ' --- Base64 (RFC 4648)
    check("b64 empty", UBase64([]), "")
    check("b64 f", UBase64([102]), "Zg==")
    check("b64 fo", UBase64([102, 111]), "Zm8=")
    check("b64 foo", UBase64([102, 111, 111]), "Zm9v")
    check("b64 foob", UBase64([102, 111, 111, 98]), "Zm9vYg==")
    check("b64 fooba", UBase64([102, 111, 111, 98, 97]), "Zm9vYmE=")
    check("b64 foobar", UBase64([102, 111, 111, 98, 97, 114]), "Zm9vYmFy")
    check("b64 high", UBase64([255, 254, 253]), "//79")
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
    lives = [{ kind: "video", live: true, when: "" }, { kind: "video", live: false, when: "Emitido hace 2 días" }, { kind: "video", when: "" }]
    check("filter live only live", YtFilterResults(lives, { type: "live" }).Count(), 1)
    check("filter all videos", YtFilterResults(items, invalid).Count(), 3)


    ' --- Sugerencias reales (tests/live-samples, capturadas en CI)
    sug = YtParseSuggest(ReadAsciiFile("pkg:/tests/live-samples/sugerencias_firefox.txt"), "pan")
    check("sug ff count", sug.Count() >= 5, true)
    check("sug ff first", sug[0], "pan casero")
    check("sug ff max 8", sug.Count() <= 8, true)
    ' Formato del cliente «youtube»: cada sugerencia es una lista [texto, tipo].
    sug = YtParseSuggest("[" + Chr(34) + "p" + Chr(34) + ",[[" + Chr(34) + "uno" + Chr(34) + ",0],[" + Chr(34) + "dos" + Chr(34) + ",0]]]", "p")
    check("sug nested", sug.Count(), 2)
    check("sug nested text", sug[1], "dos")
    check("sug garbage", YtParseSuggest("<html>error</html>", "x").Count(), 0)
    check("sug skips query", YtParseSuggest("[" + Chr(34) + "pan" + Chr(34) + ",[" + Chr(34) + "Pan" + Chr(34) + "," + Chr(34) + "pan dulce" + Chr(34) + "]]", "pan").Count(), 1)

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

' Deja el registro como en una instalación nueva.
sub wipe()
    section = CreateObject("roRegistrySection", "ytclean")
    for each key in section.GetKeyList()
        section.Delete(key)
    end for
    section.Flush()
end sub
