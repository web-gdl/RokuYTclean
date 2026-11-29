' Pantalla de búsqueda. Las búsquedas recientes se guardan solo en la tele; las
' sugerencias se piden a YouTube mientras se escribe (desactivables en Ajustes).

sub init()
    m.keyboard = m.top.findNode("keyboard")
    m.list = m.top.findNode("list")
    m.listTitle = m.top.findNode("listTitle")
    m.hint = m.top.findNode("hint")
    m.debounce = m.top.findNode("debounce")

    m.rows = []
    m.suggestions = []
    m.suggestFor = ""
    m.pendingFor = ""
    m.reqid = 0
    m.task = invalid
    m.inList = false

    ' La lista se coloca a la derecha del teclado, mida lo que mida en este modelo.
    width = m.keyboard.boundingRect().width
    if width < 200 or width > 700 then width = 420
    x = 80 + width + 48
    m.listTitle.translation = [x, 108]
    m.list.translation = [x, 148]
    m.listTitle.width = 1200 - x
    m.list.itemSize = [1200 - x, 46]

    m.keyboard.observeField("text", "onText")
    m.debounce.observeField("fire", "onDebounce")
    m.list.observeField("itemSelected", "onSelected")
    m.list.observeField("itemFocused", "onFocused")
    render()
end sub

sub onActive()
    if not m.top.active then return
    if m.inList and m.rows.Count() > 0
        m.list.setFocus(true)
    else
        m.inList = false
        m.keyboard.setFocus(true)
    end if
    updateHint()
end sub

function query() as string
    return UStr(m.keyboard.text).Trim()
end function

sub onText()
    render()
    m.debounce.control = "stop"
    if query() <> "" and StoreSettings().suggest then m.debounce.control = "start"
end sub

sub onDebounce()
    text = query()
    if text = "" or text = m.suggestFor then return
    ' Enlaces e ID de vídeo no se envían como sugerencia.
    if text.Instr("/") >= 0 or text.Instr(".") >= 0 or text.Instr(":") >= 0 then return
    if UVideoIdFromInput(text) <> invalid then return
    m.reqid = m.reqid + 1
    m.task = CreateObject("roSGNode", "ApiTask")
    m.task.observeField("result", "onSuggest")
    m.task.request = { op: "suggest", query: text, reqid: m.reqid }
    m.task.control = "run"
    m.pendingFor = text
end sub

sub onSuggest(event as object)
    result = event.getData()
    if result = invalid or result.reqid <> m.reqid then return
    if result.suggestions <> invalid then m.suggestions = result.suggestions
    m.suggestFor = m.pendingFor
    render()
end sub

' Filas de la lista según lo escrito.
sub render()
    text = query()
    key = LCase(text)
    rows = []
    seen = {}
    if text <> ""
        rows.Push({ kind: "search", text: text, label: "Buscar  «" + UTruncate(text, 40) + "»" })
        seen[key] = true
    end if
    recentCount = 0
    for each recent in StoreSearches()
        lower = LCase(recent)
        matches = (text = "") or (lower.Left(key.Len()) = key)
        if matches and not seen.DoesExist(lower) and recentCount < 6
            seen[lower] = true
            label = recent
            if text <> "" then label = "Reciente:  " + recent
            rows.Push({ kind: "recent", text: recent, label: label })
            recentCount = recentCount + 1
        end if
    end for
    suggestCount = 0
    if text <> "" and StoreSettings().suggest
        for each suggestion in m.suggestions
            lower = LCase(suggestion)
            if not seen.DoesExist(lower) and rows.Count() < 9
                seen[lower] = true
                rows.Push({ kind: "suggest", text: suggestion, label: suggestion })
                suggestCount = suggestCount + 1
            end if
        end for
    end if
    rows.Push({ kind: "keyboard", text: "", label: "Teclado completo (enlaces o ID de vídeo)" })

    if text = ""
        if recentCount > 0 then m.listTitle.text = "Búsquedas recientes" else m.listTitle.text = "Escribe con el teclado de la izquierda"
    else if suggestCount > 0
        m.listTitle.text = "Sugerencias"
    else
        m.listTitle.text = "Buscar"
    end if

    focused = m.list.itemFocused
    content = CreateObject("roSGNode", "ContentNode")
    for each row in rows
        entry = content.createChild("ContentNode")
        entry.title = row.label
    end for
    m.rows = rows
    m.list.content = content
    if focused >= 0 and focused < rows.Count() then m.list.jumpToItem = focused
    updateHint()
end sub

sub onFocused()
    updateHint()
end sub

sub updateHint()
    text = "Reproducir/Pausa: buscar    Derecha: ir a la lista    Atrás: volver"
    if m.inList
        text = "OK: elegir    Izquierda: teclado    Atrás: volver"
        index = m.list.itemFocused
        if index >= 0 and index < m.rows.Count()
            if m.rows[index].kind = "recent" then text = text + "    *: quitar de recientes"
        end if
    end if
    m.hint.text = text
end sub

sub onSelected()
    index = m.list.itemSelected
    if index < 0 or index >= m.rows.Count() then return
    row = m.rows[index]
    if row.kind = "keyboard"
        m.top.action = { act: "fullkeyboard", text: query() }
    else
        submit(row.text)
    end if
end sub

sub submit(text as string)
    value = text.Trim()
    if value = "" then return
    id = UVideoIdFromInput(value)
    if id <> invalid
        m.top.action = { act: "play", item: { id: id, title: "", channel: "", channelid: "", dur: "" } }
        return
    end if
    StoreAddSearch(value)
    m.top.action = { act: "query", text: value }
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "play"
        if query() <> ""
            submit(query())
            return true
        end if
        return false
    end if
    if m.inList
        if key = "left"
            m.inList = false
            m.keyboard.setFocus(true)
            updateHint()
            return true
        else if key = "options"
            index = m.list.itemFocused
            if index >= 0 and index < m.rows.Count()
                if m.rows[index].kind = "recent"
                    StoreDeleteSearch(m.rows[index].text)
                    render()
                    if m.rows.Count() <= 1 then m.list.jumpToItem = 0
                end if
            end if
            return true
        end if
    else if key = "right" or key = "fastforward"
        if m.rows.Count() > 0
            m.inList = true
            m.list.setFocus(true)
            updateHint()
            return true
        end if
    end if
    return false
end function
