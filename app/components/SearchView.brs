' Pantalla de búsqueda con búsquedas recientes y sugerencias mientras se escribe.
' Las sugerencias se piden a YouTube 0,35 s después de la última tecla (no en
' cada pulsación) y se pueden desactivar en Ajustes.

sub init()
    m.keyboard = m.top.findNode("keyboard")
    m.list = m.top.findNode("list")
    m.listTitle = m.top.findNode("listTitle")
    m.empty = m.top.findNode("empty")
    m.footer = m.top.findNode("footer")
    m.debounce = m.top.findNode("debounce")

    m.area = "keyboard"
    m.rows = []
    m.recents = StoreSearches()
    m.suggestions = []
    m.suggestFor = ""
    m.reqid = 0
    m.task = invalid
    m.suggestOn = StoreSettings().suggest

    m.keyboard.observeField("text", "onText")
    m.list.observeField("itemSelected", "onPick")
    m.list.observeField("itemFocused", "onListFocus")
    m.debounce.observeField("fire", "requestSuggestions")
    render()
end sub

sub onActive()
    if not m.top.active then return
    if m.area = "list" and m.rows.Count() > 0
        m.list.setFocus(true)
    else
        m.area = "keyboard"
        m.keyboard.setFocus(true)
    end if
    updateFooter()
end sub

sub onInitial()
    m.keyboard.text = m.top.initial
end sub

function currentText() as string
    return UStr(m.keyboard.text)
end function

sub onText()
    text = currentText().Trim()
    ' Las sugerencias de otro texto ya no valen (salvo mientras se sigue escribiendo la misma palabra).
    if m.suggestFor = "" or LCase(text).Left(m.suggestFor.Len()) <> LCase(m.suggestFor) then m.suggestions = []
    render()
    m.debounce.control = "stop"
    if m.suggestOn and text <> "" then m.debounce.control = "start"
end sub

sub requestSuggestions()
    text = currentText().Trim()
    if text = "" then return
    m.reqid = m.reqid + 1
    if m.task <> invalid then m.task.unobserveField("result")
    m.task = CreateObject("roSGNode", "ApiTask")
    m.task.observeField("result", "onSuggestions")
    m.task.request = { op: "suggest", text: text, reqid: m.reqid }
    m.task.control = "run"
end sub

sub onSuggestions(event as object)
    result = event.getData()
    if result = invalid or result.reqid <> m.reqid then return
    ' Si mientras tanto se escribió otra cosa, se descartan.
    if UStr(result.text) <> currentText().Trim() then return
    m.suggestions = []
    if UIsArray(result.suggestions) then m.suggestions = result.suggestions
    m.suggestFor = UStr(result.text)
    ' No se mueve la lista si el usuario está recorriéndola.
    if m.area <> "list" then render()
end sub

sub render()
    text = currentText().Trim()
    m.rows = []
    if text <> "" then m.rows.Push({ text: "Buscar «" + UTruncate(text, 34) + "»", kind: "submit", value: text })
    for each row in SearchRows(m.recents, m.suggestions, text, 8)
        m.rows.Push({ text: row.text, kind: row.kind, value: row.text })
    end for
    content = CreateObject("roSGNode", "ContentNode")
    for each row in m.rows
        node = content.createChild("ContentNode")
        node.title = row.text
        node.shortdescriptionline1 = row.kind
    end for
    m.list.content = content
    if text = ""
        m.listTitle.text = "Búsquedas recientes"
        if m.recents.Count() = 0
            m.empty.text = "Aquí aparecerán tus búsquedas. Se guardan solo en esta Roku."
            if not StoreSettings().history then m.empty.text = "El historial está desactivado: las búsquedas no se guardan."
        else
            m.empty.text = ""
        end if
    else
        m.listTitle.text = "Sugerencias"
        m.empty.text = ""
    end if
    m.empty.visible = (m.rows.Count() = 0)
    if m.area = "list" and m.rows.Count() = 0 then focusKeyboard()
    updateFooter()
end sub

sub updateFooter()
    if m.area = "list"
        text = "OK: buscar · *: quitar de recientes · Izquierda: volver al teclado"
        row = focusedRow()
        if row = invalid or row.kind <> "recent" then text = "OK: buscar · Izquierda: volver al teclado"
        m.footer.text = text
    else
        m.footer.text = "Reproducir/Pausa: buscar · Derecha: recientes y sugerencias · Atrás: salir"
    end if
end sub

function focusedRow() as dynamic
    index = m.list.itemFocused
    if index < 0 or index >= m.rows.Count() then return invalid
    return m.rows[index]
end function

sub onListFocus()
    updateFooter()
end sub

sub onPick()
    index = m.list.itemSelected
    if index >= 0 and index < m.rows.Count() then submit(m.rows[index].value)
end sub

sub submit(text as string)
    clean = text.Trim()
    if clean = "" then return
    id = UVideoIdFromInput(clean)
    if id <> invalid
        m.top.action = { act: "play", item: { id: id, title: "", channel: "", channelid: "", dur: "" } }
        return
    end if
    StoreAddSearch(clean)
    m.top.action = { act: "submitsearch", text: StoreCleanSearch(clean) }
end sub

sub focusKeyboard()
    m.area = "keyboard"
    m.keyboard.setFocus(true)
    updateFooter()
end sub

sub focusList()
    if m.rows.Count() = 0 then return
    m.area = "list"
    m.list.setFocus(true)
    updateFooter()
end sub

sub removeFocusedRecent()
    row = focusedRow()
    if row = invalid or row.kind <> "recent" then return
    StoreRemoveSearch(row.value)
    m.recents = StoreSearches()
    render()
    m.top.action = { act: "toast", text: "Quitada de las búsquedas recientes" }
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "play"
        submit(currentText())
        return true
    end if
    if m.area = "keyboard"
        if key = "right"
            focusList()
            return true
        end if
    else
        if key = "left"
            focusKeyboard()
            return true
        else if key = "options"
            removeFocusedRecent()
            return true
        end if
    end if
    return false
end function
