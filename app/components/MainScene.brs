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
    m.queue = invalid
    m.waitingCode = false
    m.replacing = false
    m.castErrorShown = false

    ' Estado compartido con los hilos Task.
    m.dash = CreateObject("roSGNode", "DashServerTask")
    m.global.addFields({ visitordata: "", dashserver: m.dash, lastdiag: {} })
    m.dash.control = "run"

    StoreInitSettings()
    m.home = pushView("HomeView", invalid)
    setupCast()
    if StoreNeedsHistoryPrompt() then showHistoryPrompt()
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
    if name = "PlayerView" then view.observeField("caststate", "onPlayerState")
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
    if view.subtype() = "PlayerView"
        view.unobserveField("caststate")
        ' Si se cambia de vídeo no se avisa de «nada en reproducción» entre medias.
        if not m.replacing then forwardState({ code: -1, time: 0, dur: 0, videoid: "" })
    end if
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
        ' Un vídeo elegido en la tele deja atrás la cola enviada desde el celular.
        m.queue = invalid
        if topIs("SearchView") then popView()
        play(action.item)
    else if act = "channel"
        if topIs("SearchView") then popView()
        pushView("ChannelView", { channel: { id: action.id, name: action.name } })
    else if act = "playlist"
        if topIs("SearchView") then popView()
        pushView("ChannelView", { playlist: { id: action.id, name: action.name } })
    else if act = "filter"
        showFilter(action.name, action.filters)
    else if act = "setfilter"
        m.home.filter = { name: action.name, value: action.value }
    else if act = "options"
        showOptions(action.item)
    else if act = "close"
        popView()
    else if act = "search"
        pushView("SearchView", invalid)
    else if act = "fullkeyboard"
        showKeyboard(UStr(action.text))
    else if act = "finished"
        onFinished()
    else if act = "castsetting"
        applyCastSetting()
    else if act = "paircode"
        showPairing()
    else if act = "showcode"
        showCode(action)
    else if act = "castplay"
        castPlay(action.index, action.start)
    else if act = "unlink"
        showConfirm("¿Desvincular los celulares?", "Los celulares vinculados con código dejarán de ver esta tele. Podrás volver a vincularlos con un código nuevo.", "Desvincular", { act: "dounlink" })
    else if act = "dounlink"
        m.lounge.reset = true
        toast("Celulares desvinculados.")
    else if act = "clearhistory"
        showConfirm("¿Borrar el historial?", "Se borrarán de esta Roku los vídeos vistos y las búsquedas recientes. Los guardados y las suscripciones se conservan.", "Borrar historial", { act: "doclearhistory" })
    else if act = "doclearhistory"
        StoreClearHistory()
        refreshViews()
        toast("Historial borrado")
    else if act = "toast"
        toast(action.text)
    else if act = "confirmclear"
        showConfirmClear()
    else if act = "about"
        showAbout()
    else if act = "diag"
        showDiagnostics()
    else if act = "query"
        if topIs("SearchView") then popView()
        m.home.query = action.text
    else if act = "changed"
        refreshViews()
        if action.text <> "" then toast(action.text)
    end if
end sub

' Reproduce un vídeo. Sin «start», sigue donde se dejó (si está en el historial).
sub play(item as object)
    entry = {}
    entry.Append(item)
    if entry.start = invalid
        entry.start = StoreResumePosition(UStr(entry.id))
        if entry.start > 0 then toast("Continuando desde " + UClock(entry.start))
    end if
    if topIs("PlayerView")
        m.replacing = true
        popView()
        m.replacing = false
    end if
    pushView("PlayerView", { item: entry })
end sub

sub onDeepLink()
    link = m.top.deeplink
    if link = invalid or link.id = invalid then return
    id = UVideoIdFromInput(UStr(link.id))
    if id = invalid then return
    afterDialog({ act: "play", item: { id: id, title: "", channel: "", channelid: "", dur: "", start: UInt(link.t) } })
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

' Ejecuta la acción ya, o en cuanto se cierre el diálogo abierto (para que el
' foco no vuelva a una pantalla oculta).
sub afterDialog(action as object)
    if m.dialog <> invalid
        m.pending = action
        closeDialog()
    else
        perform(action)
    end if
end sub

sub onDialogClosed()
    m.dialog = invalid
    action = m.pending
    m.pending = invalid
    if action <> invalid then perform(action)
end sub

sub showKeyboard(text as string)
    dialog = CreateObject("roSGNode", "StandardKeyboardDialog")
    dialog.title = "Buscar en YouTube"
    dialog.message = ["Escribe lo que quieres ver, o el enlace o ID de un vídeo."]
    dialog.buttons = ["Buscar", "Cancelar"]
    if text = "" then text = m.lastQuery
    dialog.text = text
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
                StoreAddSearch(text)
                m.pending = { act: "query", text: text }
            end if
        end if
    end if
    closeDialog()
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
        resume = StoreResumePosition(UStr(item.id))
        if resume > 0
            labels[0] = "Seguir viendo (desde " + UClock(resume) + ")"
            labels.Push("Ver desde el principio")
            m.optionActs.Push("fromstart")
        end if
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
    labels.Push("Cancelar")
    m.optionActs.Push("cancel")

    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = UTruncate(UStr(item.title), 80)
    details = UJoin([UStr(item.channel), UStr(item.dur), UStr(item.meta)])
    if kind = "channel" or kind = "playlist" then details = UStr(item.meta)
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
    else if act = "fromstart"
        entry = {}
        entry.Append(item)
        entry.start = 0
        m.pending = { act: "play", item: entry }
    else if act = "channel"
        m.pending = { act: "channel", id: item.channelid, name: UStr(item.channel) }
    else if act = "playlist"
        m.pending = { act: "playlist", id: item.id, name: UStr(item.title) }
    else if act = "save"
        outcome = StoreToggleSaved(item)
        text = "Quitado de guardados"
        if outcome = "on" then text = "Guardado"
        if outcome = "full" then text = "No queda espacio: quita algún vídeo de Guardados."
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

sub showConfirmClear()
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "¿Borrar todos los datos?"
    dialog.message = ["Se borrarán de esta Roku el historial de vídeos y de búsquedas, los vídeos guardados y los canales que sigues, y se desvincularán los celulares. No se puede deshacer."]
    dialog.buttons = ["Cancelar", "Borrar todo"]
    openDialog(dialog, "onClearButton")
end sub

sub onClearButton()
    if m.dialog = invalid then return
    if m.dialog.buttonSelected = 1
        StoreClearAll()
        m.lounge.reset = true
        m.pending = { act: "changed", text: "Datos borrados" }
    end if
    closeDialog()
end sub

sub showAbout()
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "YT Clean para Roku " + CfgVersion()
    dialog.message = [
        "Vídeos de YouTube sin anuncios y sin cuenta, con el reproductor de la Roku."
        "La tele habla directamente con YouTube; no hay ningún servidor de YT Clean. Historial, búsquedas y guardados se quedan en la tele. Detalles en el README del proyecto (privacidad)."
        "Proyecto personal, sin afiliación con YouTube ni con Google."
    ]
    dialog.buttons = ["Cerrar"]
    openDialog(dialog, "onAboutButton")
end sub

sub showDiagnostics()
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "Diagnóstico"
    info = m.global.lastdiag
    lines = [castSummary()]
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

' --- Envío desde el celular (DIAL + Lounge) ------------------------------------

function castDeviceName() as string
    info = CreateObject("roDeviceInfo")
    name = ""
    if FindMemberFunction(info, "GetFriendlyName") <> invalid then name = UStr(info.GetFriendlyName())
    if name = "" then name = UStr(info.GetModelDisplayName())
    if name = "" then name = "Roku"
    return "YT Clean (" + UTruncate(name, 30) + ")"
end function

sub setupCast()
    identity = StoreCastIdentity()
    m.castName = castDeviceName()
    m.lounge = CreateObject("roSGNode", "LoungeTask")
    m.lounge.devicename = m.castName
    m.lounge.deviceid = identity.device
    m.lounge.observeField("command", "onCastCommand")
    m.lounge.observeField("coderesult", "onCodeResult")
    m.lounge.observeField("status", "onLoungeStatus")
    m.lounge.control = "run"
    ' El servidor DIAL arranca una vez y se activa o desactiva según Ajustes.
    m.dial = CreateObject("roSGNode", "DialTask")
    m.dial.lounge = m.lounge
    m.dial.devicename = m.castName
    m.dial.deviceid = identity.device
    m.dial.enabled = StoreSettings().cast
    m.dial.observeField("event", "onDialEvent")
    m.dial.control = "run"
    m.lastCastState = invalid
    applyCastSetting()
end sub

' Activa o desactiva la recepción según Ajustes.
sub applyCastSetting()
    enabled = StoreSettings().cast
    m.dial.enabled = enabled
    if enabled
        ' Con un celular vinculado por código, la sesión se abre desde el principio.
        if StoreCastIdentity().paired or StoreCodePending() then m.lounge.wanted = true
    else
        m.lounge.wanted = false
    end if
end sub

sub onLoungeStatus()
    if m.lounge.status = "error" and not m.castErrorShown
        m.castErrorShown = true
        toast("Sin conexión con YouTube para recibir del celular; se sigue intentando.")
    else if m.lounge.status = "ready"
        m.castErrorShown = false
    end if
end sub

function castSummary() as string
    if not StoreSettings().cast then return "Recibir vídeos del celular: desactivado."
    names = { idle: "en espera", joining: "conectando con YouTube", ready: "conectada", error: "sin conexión con YouTube" }
    session = names[UStr(m.lounge.status)]
    if session = invalid then session = UStr(m.lounge.status)
    text = "Recibir del celular: sesión " + session
    if m.dial <> invalid and m.dial.enabled
        dialNames = { idle: "detenido", ready: "escuchando", nossdp: "escuchando, pero sin búsqueda SSDP", noport: "sin puerto libre" }
        dial = dialNames[UStr(m.dial.status)]
        if dial = invalid then dial = UStr(m.dial.status)
        text = text + "; DIAL " + dial
        if m.dial.port > 0 then text = text + " en " + UStr(m.dial.address) + ":" + m.dial.port.ToStr()
    end if
    if StoreCastIdentity().paired then text = text + "; hay celulares vinculados con código"
    return text + "."
end function

sub onDialEvent(event as object)
    data = event.getData()
    if data = invalid then return
    if data.type = "pairing"
        toast("Conectando con el celular...")
    else if data.type = "play"
        ' Vídeo enviado con «Enviar a Roku» desde la app YT Clean de Android.
        afterDialog({ act: "play", item: { id: data.id, title: "", channel: "", channelid: "", dur: "", start: UInt(data.t) } })
    else if data.type = "failed"
        toast("No se pudo conectar con el celular. Vuelve a intentarlo.")
    else if data.type = "stop"
        if topIs("PlayerView") then popView()
    end if
end sub

function topPlayer() as dynamic
    if topIs("PlayerView") then return m.stack.Peek()
    return invalid
end function

function currentVideoId() as string
    player = topPlayer()
    if player = invalid then return ""
    item = player.item
    if item = invalid then return ""
    return UStr(item.id)
end function

sub onCastCommand(event as object)
    command = event.getData()
    if command = invalid then return
    kind = UStr(command.type)
    if kind = "connected"
        name = UStr(command.name)
        if name = "" then name = "un celular"
        toast("Conectado: " + name)
    else if kind = "playlist"
        if command.ids = invalid or command.ids.Count() = 0
            m.queue = invalid
            resendState()
            return
        end if
        index = command.index
        if UStr(command.videoid) = ""
            ' Cambio de la cola sin vídeo nuevo: se conserva el que se está viendo.
            current = currentVideoId()
            index = -1
            for i = 0 to command.ids.Count() - 1
                if command.ids[i] = current
                    index = i
                    exit for
                end if
            end for
            if index < 0 and m.queue <> invalid then index = m.queue.index
            if index >= command.ids.Count() then index = command.ids.Count() - 1
        end if
        if index < 0 then index = 0
        listid = UStr(command.listid)
        if listid = "" and m.queue <> invalid then listid = m.queue.listid
        m.queue = { ids: command.ids, index: index, listid: listid }
        if UStr(command.videoid) <> ""
            player = topPlayer()
            if currentVideoId() = command.videoid and player <> invalid
                ' Es el vídeo que ya se ve: solo se ajusta la posición.
                player.remote = { type: "seek", time: command.time }
                resendState()
            else
                castPlay(index, command.time)
            end if
        else
            resendState()
        end if
    else if kind = "next"
        castMove(1)
    else if kind = "previous"
        castMove(-1)
    else if kind = "stop"
        if topIs("PlayerView") then popView()
    else if kind = "play" or kind = "pause" or kind = "seek" or kind = "speed"
        player = topPlayer()
        if player <> invalid
            player.remote = command
        else if kind = "play" and m.queue <> invalid
            castPlay(m.queue.index, 0)
        end if
    end if
end sub

sub castPlay(index as integer, start as integer)
    if m.queue = invalid then return
    if index < 0 or index >= m.queue.ids.Count() then return
    if m.dialog <> invalid
        afterDialog({ act: "castplay", index: index, start: start })
        return
    end if
    m.queue.index = index
    if topIs("SearchView") then popView()
    play({ id: m.queue.ids[index], title: "", channel: "", channelid: "", dur: "", start: start })
end sub

sub castMove(delta as integer)
    if m.queue = invalid then return
    castPlay(m.queue.index + delta, 0)
end sub

' Al terminar un vídeo de la cola enviada desde el celular, sigue el siguiente.
sub onFinished()
    if m.queue <> invalid
        if currentVideoId() = m.queue.ids[m.queue.index] and m.queue.index < m.queue.ids.Count() - 1
            castMove(1)
            return
        end if
    end if
    popView()
end sub

sub onPlayerState(event as object)
    state = event.getData()
    if state <> invalid then forwardState(state)
end sub

sub resendState()
    if m.lastCastState <> invalid
        forwardState(m.lastCastState)
    else
        forwardState({ code: -1, time: 0, dur: 0, videoid: "" })
    end if
end sub

' Añade al estado del reproductor los datos de la cola y lo pasa a la sesión.
sub forwardState(state as object)
    m.lastCastState = state
    if m.lounge = invalid then return
    out = {}
    out.Append(state)
    out.index = 0
    out.listid = ""
    out.hasprev = false
    out.hasnext = false
    if m.queue <> invalid and UStr(state.videoid) <> ""
        index = m.queue.index
        if index >= 0 and index < m.queue.ids.Count()
            if m.queue.ids[index] = state.videoid
                out.index = index
                out.listid = m.queue.listid
                out.hasprev = index > 0
                out.hasnext = index < m.queue.ids.Count() - 1
            end if
        end if
    end if
    m.lounge.outgoing = out
end sub

sub showPairing()
    if not StoreSettings().cast
        toast("Activa primero «Recibir vídeos del celular».")
        return
    end if
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "Vincular con código de TV"
    dialog.message = ["Pidiendo el código a YouTube..."]
    dialog.buttons = ["Cancelar"]
    openDialog(dialog, "onPairingButton")
    m.waitingCode = true
    m.lounge.coderequest = true
end sub

sub onPairingButton()
    m.waitingCode = false
    closeDialog()
end sub

sub onCodeResult(event as object)
    if not m.waitingCode then return
    m.waitingCode = false
    result = event.getData()
    if result = invalid then return
    m.pending = { act: "showcode", code: UStr(result.code), error: UStr(result.error) }
    closeDialog()
end sub

sub showCode(action as object)
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    if action.code <> ""
        dialog.title = "Código de TV:  " + action.code
        dialog.message = [
            "En la app de YouTube del celular: Configuración > Ver en la TV > Vincular con código de TV (o «Ingresar código de TV»), y escribe este código."
            "Después, el botón de transmitir del celular mostrará " + m.castName + " siempre que esta app esté abierta en la tele."
        ]
    else
        dialog.title = "No se pudo generar el código"
        dialog.message = [action.error, "Revisa la conexión a Internet de la Roku e inténtalo de nuevo."]
    end if
    dialog.buttons = ["Listo"]
    openDialog(dialog, "onAboutButton")
end sub

' --- Historial al actualizar desde 0.1.x ---------------------------------------

sub showHistoryPrompt()
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "Novedad: «Vistos recientemente»"
    dialog.message = [
        "YT Clean puede abrir mostrando los últimos vídeos que viste y seguir cada uno donde lo dejaste."
        "Para eso guarda el historial, solo en esta tele. Puedes borrarlo o desactivarlo cuando quieras en Ajustes."
    ]
    dialog.buttons = ["Activar el historial", "Ahora no"]
    openDialog(dialog, "onHistoryPromptButton")
end sub

sub onHistoryPromptButton()
    if m.dialog = invalid then return
    settings = StoreSettings()
    settings.history = (m.dialog.buttonSelected = 0)
    StoreSaveSettings(settings)
    m.pending = { act: "changed", text: "" }
    closeDialog()
end sub

' Confirmación genérica: si se acepta, se ejecuta «action».
sub showConfirm(title as string, message as string, accept as string, action as object)
    m.confirmAction = action
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = title
    dialog.message = [message]
    dialog.buttons = ["Cancelar", accept]
    openDialog(dialog, "onConfirmButton")
end sub

sub onConfirmButton()
    if m.dialog = invalid then return
    if m.dialog.buttonSelected = 1 then m.pending = m.confirmAction
    closeDialog()
end sub
