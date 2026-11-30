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
    m.top.channelid = UStr(channel.id)
    onRefresh()
end sub

sub onPlaylist()
    playlist = m.top.playlist
    name = UStr(playlist.name)
    if name = "" then name = "Lista de reproducción"
    m.grid.heading = name
    m.grid.emptytext = "Esta lista no tiene vídeos que se puedan ver."
    m.grid.feed = { kind: "playlist", id: UStr(playlist.id), name: name }
    m.state.text = "Lista de reproducción · OK: reproducir · *: más acciones"
end sub

sub onRefresh()
    channel = m.top.channel
    ' Un campo assocarray sin asignar vale {} (no invalid): en una lista no hay canal.
    if channel = invalid or UStr(channel.id) = "" then return
    if StoreIsSubscribed(UStr(channel.id))
        m.state.text = "Sigues este canal.  *: más acciones"
    else
        m.state.text = "*: más acciones (suscribirse, guardar...)"
    end if
end sub
