sub init()
    m.grid = m.top.findNode("grid")
    m.state = m.top.findNode("state")
    m.grid.observeField("action", "onGridAction")
end sub

sub onGridAction(event as object)
    m.top.action = event.getData()
end sub

sub onActive()
    if m.top.active then m.grid.active = true
end sub

sub onChannel()
    channel = m.top.channel
    name = UStr(channel.name)
    if name = "" then name = "Canal"
    m.grid.heading = name
    m.grid.emptytext = "Este canal no tiene vídeos."
    m.grid.feed = { kind: "channel", id: UStr(channel.id), name: name }
    onRefresh()
end sub

sub onRefresh()
    channel = m.top.channel
    if channel = invalid then return
    if StoreIsSubscribed(UStr(channel.id))
        m.state.text = "Sigues este canal.  *: más acciones"
    else
        m.state.text = "*: más acciones (suscribirse, guardar...)"
    end if
end sub
