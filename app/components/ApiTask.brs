sub init()
    m.top.functionName = "execute"
end sub

sub execute()
    request = m.top.request
    op = UStr(request.op)
    visitor = UStr(m.global.visitordata)
    result = { items: [], cont: "", error: "" }

    if op = "search"
        result = YtSearch(UStr(request.query), UStr(request.cont), visitor)
        if UStr(result.visitor) <> "" and visitor = "" then m.global.visitordata = result.visitor
    else if op = "channel"
        result = YtChannel(UStr(request.id), UStr(request.name), UStr(request.cont), visitor)
    else if op = "subs"
        result = YtSubscriptions(StoreSubs())
    else if op = "player"
        result = YtPlayer(UStr(request.id), UInt(request.clientindex), visitor)
    else if op = "sponsor"
        result = { segments: YtSponsorSegments(UStr(request.id)) }
    end if

    result.reqid = UInt(request.reqid)
    result.op = op
    m.top.result = result
end sub
