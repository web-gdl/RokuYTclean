sub init()
    m.thumb = m.top.findNode("thumb")
    m.badge = m.top.findNode("badge")
    m.badgeText = m.top.findNode("badgeText")
    m.title = m.top.findNode("title")
    m.meta = m.top.findNode("meta")
    m.track = m.top.findNode("track")
    m.progress = m.top.findNode("progress")
end sub

sub onContent()
    content = m.top.itemContent
    if content = invalid then return
    item = content.item
    if item = invalid then return

    m.title.text = content.title
    if item.kind = "channel"
        ' Foto de perfil cuadrada: centrada sin recortar; el canal es el propio título.
        m.thumb.loadDisplayMode = "scaleToFit"
        m.thumb.width = 169
        m.thumb.translation = [65, 0]
        if item.meta <> invalid then m.meta.text = item.meta else m.meta.text = ""
    else
        m.thumb.loadDisplayMode = "scaleToZoom"
        m.thumb.width = 300
        m.thumb.translation = [0, 0]
        parts = []
        for each part in [item.channel, item.meta]
            if part <> invalid and part <> "" then parts.Push(part)
        end for
        m.meta.text = parts.Join(" · ")
    end if
    m.thumb.uri = content.hdposterurl

    ' Barra de lo ya visto (solo en «Vistos recientemente»).
    seen = false
    if item.pos <> invalid and item.len <> invalid
        if item.pos > 0 and item.len > 0
            fraction = item.pos / item.len
            if fraction > 1 then fraction = 1
            m.progress.width = Int(300 * fraction)
            seen = m.progress.width >= 3
        end if
    end if
    m.track.visible = seen
    m.progress.visible = seen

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
