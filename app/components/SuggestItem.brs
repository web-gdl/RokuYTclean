sub init()
    m.icon = m.top.findNode("icon")
    m.text = m.top.findNode("text")
end sub

sub onContent()
    content = m.top.itemContent
    if content = invalid then return
    m.text.text = content.title
    kind = content.shortdescriptionline1
    if kind = "recent"
        m.icon.uri = "pkg:/images/ic_recent.png"
    else if kind = "suggest"
        m.icon.uri = "pkg:/images/ic_suggest.png"
    else
        m.icon.uri = "pkg:/images/ic_search.png"
    end if
    if kind = "submit" or kind = "video" then m.text.font = "font:SmallBoldSystemFont" else m.text.font = "font:SmallSystemFont"
end sub
