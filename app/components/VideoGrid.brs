sub init()
    m.heading = m.top.findNode("heading")
    m.grid = m.top.findNode("grid")
    m.status = m.top.findNode("status")
    m.reqid = 0
    m.cont = ""
    m.loading = false
    m.task = invalid
    m.autoLoads = 0
    m.seen = {}
    m.grid.observeField("itemSelected", "onItemSelected")
    m.grid.observeField("itemFocused", "onItemFocused")
end sub

sub onHeading()
    m.heading.text = m.top.heading
end sub

sub onShowHeading()
    m.heading.visible = m.top.showheading
    if m.top.showheading
        m.grid.translation = [0, 64]
        m.status.translation = [0, 220]
    else
        m.grid.translation = [0, 0]
        m.status.translation = [0, 150]
    end if
end sub

sub onActive()
    if m.top.active then m.grid.setFocus(true)
end sub

sub onFeed()
    feed = m.top.feed
    m.reqid = m.reqid + 1
    m.cont = ""
    m.loading = false
    m.seen = {}
    m.seen.SetModeCaseSensitive()
    m.autoLoads = 0
    m.grid.content = CreateObject("roSGNode", "ContentNode")
    m.top.count = 0

    kind = feed.kind
    if kind = "saved" or kind = "history"
        if kind = "history" then appendItems(StoreVisibleHistory()) else appendItems(StoreRead(kind, []))
        if m.top.count = 0 then m.status.text = m.top.emptytext else m.status.text = ""
    else if kind = "search" or kind = "channel" or kind = "playlist" or kind = "subs"
        loadPage("")
    else
        m.status.text = m.top.emptytext
    end if
end sub

sub loadPage(cont as string)
    m.loading = true
    if m.top.count = 0 then m.status.text = "Cargando..."
    request = {}
    request.Append(m.top.feed)
    request.op = m.top.feed.kind
    request.cont = cont
    request.reqid = m.reqid
    m.task = CreateObject("roSGNode", "ApiTask")
    m.task.observeField("result", "onResult")
    m.task.request = request
    m.task.control = "run"
end sub

sub onResult(event as object)
    result = event.getData()
    if result = invalid or result.reqid <> m.reqid then return
    m.loading = false
    m.cont = ""
    if result.cont <> invalid then m.cont = result.cont
    before = m.top.count
    if result.items <> invalid then appendItems(result.items)
    ' Si los filtros dejaron la página casi vacía (o no añadió nada), se pide la
    ' siguiente sin esperar a que se mueva el foco; como mucho 4 veces seguidas.
    if result.error = invalid or result.error = ""
        if m.cont <> "" and (m.top.count < 6 or m.top.count = before) and m.autoLoads < 4
            m.autoLoads = m.autoLoads + 1
            loadPage(m.cont)
            return
        end if
    end if
    m.autoLoads = 0
    message = ""
    if result.error <> invalid then message = result.error
    if m.top.count > 0
        m.status.text = ""
        if message <> "" then m.top.action = { act: "toast", text: message }
    else if message <> ""
        m.status.text = message
    else
        m.status.text = m.top.emptytext
    end if
end sub

sub appendItems(items as object)
    content = m.grid.content
    for each item in items
        if item.id <> invalid and not m.seen.DoesExist(item.id)
            m.seen[item.id] = true
            kind = UStr(item.kind)
            if kind = "" then kind = "video"
            entry = {
                id: item.id
                kind: kind
                title: UStr(item.title)
                channel: UStr(item.channel)
                channelid: UStr(item.channelid)
                dur: UStr(item.dur)
                live: UTrue(item.live)
                count: UStr(item.count)
                meta: UJoin([UStr(item.channel), UStr(item.views), UStr(item.when)])
            }
            ' En un canal, el canal es el propio título: se muestran sus datos.
            if kind = "channel" then entry.meta = UStr(item.views)
            node = content.createChild("ContentNode")
            node.title = entry.title
            if UStr(item.thumb) <> "" then node.hdposterurl = UStr(item.thumb) else node.hdposterurl = UThumb(entry.id)
            node.addFields({ item: entry })
        end if
    end for
    m.top.count = content.getChildCount()
end sub

function focusedItem() as dynamic
    content = m.grid.content
    if content = invalid then return invalid
    node = content.getChild(m.grid.itemFocused)
    if node = invalid then return invalid
    return node.item
end function

sub onItemSelected()
    node = m.grid.content.getChild(m.grid.itemSelected)
    if node <> invalid then openItem(node.item)
end sub

' Un vídeo se reproduce; un canal o una lista se abren.
sub openItem(item as object)
    if item.kind = "channel"
        m.top.action = { act: "channel", id: item.id, name: item.title }
    else if item.kind = "playlist"
        m.top.action = { act: "playlist", id: item.id, name: item.title }
    else
        m.top.action = { act: "play", item: item }
    end if
end sub

' Al acercarse al final se pide la página siguiente.
sub onItemFocused()
    if m.loading or m.cont = "" then return
    if m.grid.itemFocused >= m.top.count - 6 then loadPage(m.cont)
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "options"
        item = focusedItem()
        if item <> invalid then m.top.action = { act: "options", item: item }
        return true
    else if key = "play"
        item = focusedItem()
        if item <> invalid then openItem(item)
        return true
    end if
    return false
end function
