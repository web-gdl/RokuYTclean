sub init()
    m.top.backgroundUri = ""
    m.top.backgroundColor = "0x111214FF"

    m.views = m.top.findNode("views")
    m.toast = m.top.findNode("toast")
    m.toastText = m.top.findNode("toastText")
    m.toastTimer = m.top.findNode("toastTimer")
    m.toastTimer.observeField("fire", "onToastTimer")

    m.stack = []
    m.pending = invalid
    m.optionItem = invalid
    m.optionActs = []
    m.lastQuery = ""

    ' Estado compartido con los hilos Task.
    m.dash = CreateObject("roSGNode", "DashServerTask")
    m.global.addFields({ visitordata: "", dashserver: m.dash, lastdiag: {} })
    m.dash.control = "run"

    m.home = pushView("HomeView", invalid)
end sub

' --- Pila de pantallas ------------------------------------------------------

function pushView(name as string, fields as dynamic) as object
    if m.stack.Count() > 0
        previous = m.stack.Peek()
        previous.active = false
        previous.visible = false
    end if
    view = CreateObject("roSGNode", name)
    m.views.appendChild(view)
    view.observeField("action", "onAction")
    if fields <> invalid then view.setFields(fields)
    m.stack.Push(view)
    view.active = true
    return view
end function

function popView() as boolean
    if m.stack.Count() <= 1 then return false
    view = m.stack.Pop()
    view.active = false
    view.unobserveField("action")
    m.views.removeChild(view)
    previous = m.stack.Peek()
    previous.visible = true
    previous.active = true
    return true
end function

function topIs(name as string) as boolean
    if m.stack.Count() = 0 then return false
    return m.stack.Peek().subtype() = name
end function

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "back" then return popView()
    return false
end function

' --- Acciones de las pantallas ----------------------------------------------

sub onAction(event as object)
    perform(event.getData())
end sub

sub perform(action as dynamic)
    if action = invalid then return
    act = action.act
    if act = "play"
        play(action.item)
    else if act = "channel"
        pushView("ChannelView", { channel: { id: action.id, name: action.name } })
    else if act = "options"
        showOptions(action.item)
    else if act = "close"
        popView()
    else if act = "search"
        showKeyboard()
    else if act = "toast"
        toast(action.text)
    else if act = "confirmclear"
        showConfirmClear()
    else if act = "about"
        showAbout()
    else if act = "diag"
        showDiagnostics()
    else if act = "query"
        m.home.query = action.text
    else if act = "changed"
        refreshViews()
        toast(action.text)
    end if
end sub

sub play(item as object)
    if topIs("PlayerView") then popView()
    pushView("PlayerView", { item: item })
end sub

sub onDeepLink()
    link = m.top.deeplink
    if link = invalid or link.id = invalid then return
    id = UVideoIdFromInput(link.id)
    if id = invalid then id = link.id
    closeDialog()
    play({ id: id, title: "", channel: "", channelid: "", dur: "" })
end sub

sub refreshViews()
    for each view in m.stack
        if view.hasField("refresh") then view.refresh = true
    end for
end sub

' --- Avisos -----------------------------------------------------------------

sub toast(text as string)
    m.toastText.text = text
    m.toast.visible = true
    m.toastTimer.control = "stop"
    m.toastTimer.control = "start"
end sub

sub onToastTimer()
    m.toast.visible = false
end sub

' --- Diálogos ---------------------------------------------------------------
' La acción elegida se ejecuta cuando el diálogo ya se ha cerrado, para que el
' foco vuelva primero a la pantalla y después vaya a donde toque.

sub openDialog(dialog as object, handler as string)
    m.pending = invalid
    m.dialog = dialog
    dialog.observeField("buttonSelected", handler)
    dialog.observeField("wasClosed", "onDialogClosed")
    m.top.dialog = dialog
end sub

sub closeDialog()
    if m.dialog <> invalid then m.dialog.close = true
end sub

sub onDialogClosed()
    m.dialog = invalid
    action = m.pending
    m.pending = invalid
    if action <> invalid then perform(action)
end sub

sub showKeyboard()
    dialog = CreateObject("roSGNode", "StandardKeyboardDialog")
    dialog.title = "Buscar en YouTube"
    dialog.message = ["Escribe lo que quieres ver, o el enlace o ID de un vídeo."]
    dialog.buttons = ["Buscar", "Cancelar"]
    dialog.text = m.lastQuery
    openDialog(dialog, "onKeyboardButton")
end sub

sub onKeyboardButton()
    if m.dialog = invalid then return
    if m.dialog.buttonSelected = 0
        text = m.dialog.text.Trim()
        if text <> ""
            id = UVideoIdFromInput(text)
            if id <> invalid
                m.pending = { act: "play", item: { id: id, title: "", channel: "", channelid: "", dur: "" } }
            else
                m.lastQuery = text
                m.pending = { act: "query", text: text }
            end if
        end if
    end if
    closeDialog()
end sub

sub showOptions(item as object)
    m.optionItem = item
    labels = ["Reproducir"]
    m.optionActs = ["play"]
    if StoreIsSaved(item.id)
        labels.Push("Quitar de guardados")
    else
        labels.Push("Guardar")
    end if
    m.optionActs.Push("save")
    if UStr(item.channelid) <> ""
        name = UStr(item.channel)
        if name = "" then name = "el canal"
        if not topIs("ChannelView")
            labels.Push("Ir a " + UTruncate(name, 28))
            m.optionActs.Push("channel")
        end if
        if StoreIsSubscribed(item.channelid)
            labels.Push("Dejar de seguir a " + UTruncate(name, 22))
        else
            labels.Push("Suscribirse a " + UTruncate(name, 26))
        end if
        m.optionActs.Push("sub")
    end if
    labels.Push("Cancelar")
    m.optionActs.Push("cancel")

    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = UTruncate(UStr(item.title), 80)
    details = UJoin([UStr(item.channel), UStr(item.dur), UStr(item.meta)])
    if details <> "" then dialog.message = [details]
    dialog.buttons = labels
    openDialog(dialog, "onOptionButton")
end sub

sub onOptionButton()
    if m.dialog = invalid then return
    index = m.dialog.buttonSelected
    item = m.optionItem
    act = "cancel"
    if index >= 0 and index < m.optionActs.Count() then act = m.optionActs[index]
    if act = "play"
        m.pending = { act: "play", item: item }
    else if act = "channel"
        m.pending = { act: "channel", id: item.channelid, name: UStr(item.channel) }
    else if act = "save"
        outcome = StoreToggleSaved(item)
        text = "Quitado de guardados"
        if outcome = "on" then text = "Guardado"
        if outcome = "full" then text = "No caben más vídeos guardados. Quita alguno para guardar otro."
        m.pending = { act: "changed", text: text }
    else if act = "sub"
        outcome = StoreToggleSub(item.channelid, UStr(item.channel))
        text = "Ya no sigues a " + UStr(item.channel)
        if outcome = "on" then text = "Ahora sigues a " + UStr(item.channel)
        if outcome = "full" then text = "Has llegado al máximo de " + CfgLimits().subs.ToStr() + " canales."
        m.pending = { act: "changed", text: text }
    end if
    closeDialog()
end sub

sub showConfirmClear()
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "¿Borrar todos los datos?"
    dialog.message = ["Se borrarán los vídeos guardados, los canales que sigues y el historial de esta Roku. No se puede deshacer."]
    dialog.buttons = ["Cancelar", "Borrar todo"]
    openDialog(dialog, "onClearButton")
end sub

sub onClearButton()
    if m.dialog = invalid then return
    if m.dialog.buttonSelected = 1
        StoreClearAll()
        m.pending = { act: "changed", text: "Datos borrados" }
    end if
    closeDialog()
end sub

sub showAbout()
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "YT Clean para Roku " + CfgVersion()
    dialog.message = [
        "Vídeos de YouTube sin anuncios, sin cuenta y sin rastreo, con el reproductor de la Roku."
        "La tele habla directamente con YouTube; no hay ningún servidor de YT Clean. Con SponsorBlock activado, sponsor.ajay.app recibe solo 4 caracteres del hash del ID del vídeo."
        "Proyecto personal, sin afiliación con YouTube ni con Google."
    ]
    dialog.buttons = ["Cerrar"]
    openDialog(dialog, "onAboutButton")
end sub

sub showDiagnostics()
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "Diagnóstico de la última reproducción"
    info = m.global.lastdiag
    lines = []
    if info <> invalid and info.lines <> invalid and info.lines.Count() > 0
        lines.Push("Vídeo " + UStr(info.video) + " · YT Clean " + CfgVersion())
        lines.Append(info.lines)
    else
        lines.Push("Todavía no se ha intentado reproducir ningún vídeo desde que se abrió la app.")
    end if
    dialog.message = lines
    dialog.buttons = ["Cerrar"]
    openDialog(dialog, "onAboutButton")
end sub

sub onAboutButton()
    closeDialog()
end sub
