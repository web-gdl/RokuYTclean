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

    ' Estado compartido con los hilos Task.
    m.dash = CreateObject("roSGNode", "DashServerTask")
    m.global.addFields({ visitordata: "", dashserver: m.dash, lastdiag: {} })
    m.dash.control = "run"

    m.home = pushView("HomeView", invalid)
    showNoticeOnce()
end sub

' Aviso único al estrenar 0.2.0: el historial pasa a estar activado (antes no).
sub showNoticeOnce()
    if StoreRawRead("notice") <> "" then return
    StoreWrite("notice", "0.2.0")
    if not StoreSettings().history then return
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "Novedad: vistos recientemente"
    dialog.message = [
        "YT Clean ahora recuerda en esta Roku los vídeos que ves y lo que buscas, para mostrártelo al abrir la app y al buscar."
        "No sale de la tele. Puedes desactivarlo o borrarlo en Ajustes."
    ]
    dialog.buttons = ["Entendido", "Desactivar historial"]
    openDialog(dialog, "onNoticeButton")
end sub

sub onNoticeButton()
    if m.dialog = invalid then return
    if m.dialog.buttonSelected = 1
        settings = StoreSettings()
        settings.history = false
        StoreSaveSettings(settings)
        m.pending = { act: "changed", text: "Historial desactivado" }
    end if
    closeDialog()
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
        if topIs("SearchView") then popView()
        pushView("ChannelView", { channel: { id: action.id, name: action.name } })
    else if act = "playlist"
        if topIs("SearchView") then popView()
        pushView("ChannelView", { playlist: { id: action.id, name: action.name } })
    else if act = "options"
        showOptions(action.item)
    else if act = "close"
        popView()
    else if act = "search"
        ' Se abre vacío: así se ven las búsquedas recientes (la última es la primera).
        if not topIs("SearchView") then pushView("SearchView", { filtersnote: UStr(action.filtersnote) })
    else if act = "submitsearch"
        if topIs("SearchView") then popView()
        m.home.query = action.text
    else if act = "filter"
        showFilter(action.name, action.filters)
    else if act = "setfilter"
        m.home.filter = { name: action.name, value: action.value }
    else if act = "toast"
        toast(action.text)
    else if act = "confirmclear"
        showConfirmClear()
    else if act = "confirmclearhistory"
        showConfirmClearHistory()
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
    if topIs("SearchView") then popView()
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

sub showOptions(item as object)
    m.optionItem = item
    kind = UStr(item.kind)
    labels = []
    m.optionActs = []
    if kind = "channel"
        labels.Push("Abrir el canal")
        m.optionActs.Push("channel")
    else if kind = "playlist"
        labels.Push("Abrir la lista")
        m.optionActs.Push("playlist")
    else
        labels.Push("Reproducir")
        m.optionActs.Push("play")
        if StoreIsSaved(item.id)
            labels.Push("Quitar de guardados")
        else
            labels.Push("Guardar")
        end if
        m.optionActs.Push("save")
    end if
    if UStr(item.channelid) <> ""
        name = UStr(item.channel)
        if name = "" then name = "el canal"
        ' En la pantalla de ese mismo canal no tiene sentido «Ir a»; en una lista, sí.
        sameChannel = false
        if topIs("ChannelView") then sameChannel = (m.stack.Peek().channelid = item.channelid)
        if kind <> "channel" and not sameChannel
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
    if (kind = "video" or kind = "") and StoreIsInHistory(item.id)
        labels.Push("Quitar del historial")
        m.optionActs.Push("unhistory")
    end if
    labels.Push("Cancelar")
    m.optionActs.Push("cancel")

    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = UTruncate(UStr(item.title), 80)
    details = UJoin([UStr(item.channel), UStr(item.dur), UStr(item.meta)])
    if kind <> "video" and kind <> "" then details = UStr(item.meta)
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
    else if act = "playlist"
        m.pending = { act: "playlist", id: item.id, name: UStr(item.title) }
    else if act = "save"
        outcome = StoreToggleSaved(item)
        text = "Quitado de guardados"
        if outcome = "on" then text = "Guardado"
        if outcome = "full" then text = "Has llegado al máximo de " + CfgLimits().saved.ToStr() + " vídeos guardados. Quita alguno para guardar otro."
        if outcome = "nospace" then text = "No queda espacio en la Roku para guardarlo. Quita algún guardado o canal."
        m.pending = { act: "changed", text: text }
    else if act = "unhistory"
        StoreRemoveHistory(item.id)
        m.pending = { act: "changed", text: "Quitado del historial" }
    else if act = "sub"
        outcome = StoreToggleSub(item.channelid, UStr(item.channel))
        text = "Ya no sigues a " + UStr(item.channel)
        if outcome = "on" then text = "Ahora sigues a " + UStr(item.channel)
        if outcome = "full" then text = "Has llegado al máximo de " + CfgLimits().subs.ToStr() + " canales."
        if outcome = "nospace" then text = "No queda espacio en la Roku para seguir otro canal. Quita algún guardado o canal."
        m.pending = { act: "changed", text: text }
    end if
    closeDialog()
end sub

' Opciones de un filtro de búsqueda. La elegida se marca con «(actual)».
sub showFilter(name as string, filters as object)
    m.filterName = name
    m.filterValues = []
    labels = []
    current = SearchNormalizeFilters(filters)[name]
    for each option in SearchFilterOptions(name)
        label = option.label
        if USameKind(option.value, current)
            if option.value = current then label = label + "  (actual)"
        end if
        labels.Push(label)
        m.filterValues.Push(option.value)
    end for
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = SearchFilterTitle(name)
    if name = "sort"
        dialog.message = ["YouTube ya no ordena por fecha: «Más recientes» ordena aquí por fecha los 60 resultados más relevantes. Para ver solo lo nuevo, combínalo con el filtro Fecha."]
    else if name = "type"
        dialog.message = ["Los canales y las listas solo se pueden filtrar por tipo."]
    end if
    dialog.buttons = labels
    openDialog(dialog, "onFilterButton")
end sub

sub onFilterButton()
    if m.dialog = invalid then return
    index = m.dialog.buttonSelected
    if index >= 0 and index < m.filterValues.Count()
        m.pending = { act: "setfilter", name: m.filterName, value: m.filterValues[index] }
    end if
    closeDialog()
end sub

sub showConfirmClearHistory()
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "¿Borrar el historial?"
    dialog.message = ["Se borrarán los vídeos vistos y las búsquedas recientes de esta Roku. Los guardados y los canales que sigues se conservan."]
    dialog.buttons = ["Cancelar", "Borrar historial"]
    openDialog(dialog, "onClearHistoryButton")
end sub

sub onClearHistoryButton()
    if m.dialog = invalid then return
    if m.dialog.buttonSelected = 1
        StoreClearHistory()
        m.pending = { act: "changed", text: "Historial borrado" }
    end if
    closeDialog()
end sub

sub showConfirmClear()
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "¿Borrar todos los datos?"
    dialog.message = ["Se borrarán los vídeos guardados, los canales que sigues, el historial y las búsquedas recientes de esta Roku. No se puede deshacer."]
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
        "La tele habla directamente con YouTube; no hay ningún servidor de YT Clean. Con SponsorBlock activado, sponsor.ajay.app recibe solo 4 caracteres del hash del ID del vídeo. Con las sugerencias activadas, YouTube recibe lo que escribes mientras escribes (sin cuenta ni cookies)."
        "El historial y las búsquedas recientes se guardan solo en esta Roku."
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
