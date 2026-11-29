sub init()
    m.thumb = m.top.findNode("thumb")
    m.badge = m.top.findNode("badge")
    m.badgeText = m.top.findNode("badgeText")
    m.title = m.top.findNode("title")
    m.meta = m.top.findNode("meta")
end sub

sub onContent()
    content = m.top.itemContent
    if content = invalid then return
    item = content.item
    if item = invalid then return

    m.title.text = content.title
    m.meta.text = item.meta
    if item.kind = "channel"
        ' Foto de perfil cuadrada: centrada sin recortar.
        m.thumb.loadDisplayMode = "scaleToFit"
        m.thumb.width = 169
        m.thumb.translation = [65, 0]
    else
        m.thumb.loadDisplayMode = "scaleToZoom"
        m.thumb.width = 300
        m.thumb.translation = [0, 0]
    end if
    m.thumb.uri = content.hdposterurl

    text = item.dur
    color = "0x000000D0"
    if item.live = true
        text = "EN DIRECTO"
        color = "0xC62828FF"
    else if item.kind = "channel"
        text = "CANAL"
        color = "0x2B5FD9FF"
    else if item.kind = "playlist"
        text = "LISTA"
        if item.count <> invalid and item.count <> "" then text = "LISTA · " + item.count
        color = "0x2B5FD9FF"
    end if
    if text = invalid or text = ""
        m.badge.visible = false
        m.badgeText.visible = false
        return
    end if
    m.badgeText.text = text
    width = m.badgeText.boundingRect().width + 14
    m.badge.color = color
    m.badge.width = width
    m.badge.translation = [300 - width - 6, 169 - 26 - 6]
    m.badgeText.translation = [300 - width - 6 + 7, 169 - 26 - 6]
    m.badge.visible = true
    m.badgeText.visible = true
end sub
