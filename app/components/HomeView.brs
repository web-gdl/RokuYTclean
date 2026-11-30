' Pantalla principal: menú a la izquierda y, a la derecha, la sección elegida.
' Al abrir la app se muestra «Inicio» con los vídeos vistos recientemente.

function sections() as object
    return ["Inicio", "Buscar", "Suscripciones", "Guardados", "Ajustes"]
end function

' Filtros en el orden de los botones.
function filterNames() as object
    return ["sort", "date", "type", "dur"]
end function

sub init()
    m.menu = m.top.findNode("menu")
    m.hint = m.top.findNode("hint")
    m.searchPanel = m.top.findNode("searchPanel")
    m.barFrame = m.top.findNode("barFrame")
    m.barText = m.top.findNode("barText")
    m.chips = m.top.findNode("chips")
    m.caption = m.top.findNode("caption")
    m.recentGrid = m.top.findNode("recentGrid")
    m.searchGrid = m.top.findNode("searchGrid")
    m.subsGrid = m.top.findNode("subsGrid")
    m.savedGrid = m.top.findNode("savedGrid")
    m.settingsPanel = m.top.findNode("settingsPanel")
    m.settings = m.top.findNode("settings")
    m.settingsNote = m.top.findNode("settingsNote")

    content = CreateObject("roSGNode", "ContentNode")
    for each name in sections()
        entry = content.createChild("ContentNode")
        entry.title = name
    end for
    m.menu.content = content

    m.section = ""
    m.area = "menu"
    m.query = ""
    m.subsLoaded = 0
    m.subsDirty = true
    m.settingKeys = []
    m.filters = SearchDefaultFilters()
    m.chipIndex = 0
    m.gridFocusPending = false

    buildChips()
    m.recentGrid.showheading = false
    m.searchGrid.showheading = false
    m.searchGrid.emptytext = "Pulsa OK en la barra para buscar un vídeo."
    m.searchGrid.feed = { kind: "none" }
    m.subsGrid.heading = "Suscripciones"
    m.savedGrid.heading = "Guardados"

    for each grid in [m.recentGrid, m.searchGrid, m.subsGrid, m.savedGrid]
        grid.observeField("action", "onGridAction")
    end for
    m.searchGrid.observeField("count", "onSearchCount")
    m.menu.observeField("itemFocused", "onMenuFocused")
    m.menu.observeField("itemSelected", "onMenuSelected")
    m.settings.observeField("itemSelected", "onSettingSelected")

    showSection("Inicio")
    ' Con historial, la app abre directamente sobre el último vídeo visto; si no,
    ' sobre la barra de búsqueda.
    if m.recentGrid.count > 0 then m.area = "grid" else m.area = "bar"
end sub

sub onGridAction(event as object)
    m.top.action = event.getData()
end sub

sub onActive()
    if not m.top.active then return
    ' Al volver del reproductor, «Vistos recientemente» se pone al día.
    if m.section = "Inicio" then loadRecent()
    grid = currentGrid()
    if m.area = "grid" and grid <> invalid and grid.count > 0
        focusGrid()
    else if m.area = "settings"
        m.settings.setFocus(true)
        updateHint()
    else if m.area = "bar" and hasBar()
        focusBar()
    else if m.area = "chips" and m.section = "Buscar" and m.query <> ""
        ' Los resultados pudieron llegar mientras la vista estaba tapada.
        if m.gridFocusPending and m.searchGrid.count > 0 then focusGrid() else focusChips(m.chipIndex)
    else
        focusMenu()
    end if
end sub

' Inicio y Buscar tienen barra de búsqueda arriba.
function hasBar() as boolean
    return m.section = "Inicio" or m.section = "Buscar"
end function

function currentGrid() as dynamic
    if m.section = "Inicio" then return m.recentGrid
    if m.section = "Buscar" then return m.searchGrid
    if m.section = "Suscripciones" then return m.subsGrid
    if m.section = "Guardados" then return m.savedGrid
    return invalid
end function

sub onMenuFocused()
    showSection(sections()[m.menu.itemFocused])
end sub

sub showSection(name as string)
    if name = m.section then return
    m.section = name
    m.recentGrid.visible = (name = "Inicio")
    m.searchGrid.visible = (name = "Buscar")
    m.searchPanel.visible = (name = "Inicio" or name = "Buscar")
    renderBar()
    m.subsGrid.visible = (name = "Suscripciones")
    m.savedGrid.visible = (name = "Guardados")
    m.settingsPanel.visible = (name = "Ajustes")

    if name = "Inicio"
        loadRecent()
    else if name = "Suscripciones"
        loadSubscriptions(false)
    else if name = "Guardados"
        m.savedGrid.emptytext = "Aún no has guardado ningún vídeo. Pulsa * sobre un vídeo y elige «Guardar»."
        m.savedGrid.feed = { kind: "saved" }
    else if name = "Ajustes"
        renderSettings(0)
    end if
end sub

sub loadRecent()
    if StoreSettings().history
        m.recentGrid.emptytext = "Aquí aparecerán los últimos vídeos que veas. Sube hasta el cuadro de búsqueda y pulsa OK para empezar."
        m.recentGrid.feed = { kind: "history" }
    else
        m.recentGrid.emptytext = "El historial está desactivado. Puedes activarlo en Ajustes."
        m.recentGrid.feed = { kind: "none" }
    end if
end sub

' Las novedades se piden al entrar y después, como mucho, cada 10 minutos.
sub loadSubscriptions(force as boolean)
    now = CreateObject("roDateTime").AsSeconds()
    if not force and not m.subsDirty and now - m.subsLoaded < 600 then return
    m.subsLoaded = now
    m.subsDirty = false
    if StoreSubs().Count() = 0
        m.subsGrid.emptytext = "No sigues ningún canal. Pulsa * sobre un vídeo y elige «Suscribirse»."
        m.subsGrid.feed = { kind: "none" }
    else
        m.subsGrid.emptytext = "Los canales que sigues no tienen vídeos recientes."
        m.subsGrid.feed = { kind: "subs" }
    end if
end sub

sub onMenuSelected()
    if sections()[m.menu.itemSelected] = "Buscar"
        openSearch()
    else
        enterPanel()
    end if
end sub

sub openSearch()
    m.top.action = { act: "search" }
end sub

sub enterPanel()
    if m.section = "Ajustes"
        m.area = "settings"
        m.settings.setFocus(true)
        updateHint()
        return
    end if
    if hasBar()
        focusBar()
        return
    end if
    grid = currentGrid()
    if grid <> invalid and grid.count > 0 then focusGrid()
end sub

' --- Barra de búsqueda y filtros ---------------------------------------------

sub renderBar()
    if m.section = "Buscar" and m.query <> ""
        m.barText.text = m.query
        m.barText.color = "0xF2F2F4FF"
    else
        m.barText.text = "Buscar en YouTube o escribir un enlace"
        m.barText.color = "0x8A8D96FF"
    end if
    m.chips.visible = (m.section = "Buscar" and m.query <> "")
    m.caption.visible = (m.section = "Inicio" and StoreSettings().history)
    renderChips()
end sub

sub buildChips()
    names = filterNames()
    for i = 0 to names.Count() - 1
        chip = m.chips.createChild("Group")
        chip.translation = [i * 236, 0]
        background = chip.createChild("Rectangle")
        background.width = 218
        background.height = 40
        label = chip.createChild("Label")
        label.width = 202
        label.height = 40
        label.translation = [8, 0]
        label.horizAlign = "center"
        label.vertAlign = "center"
        label.font = "font:SmallestSystemFont"
    end for
end sub

sub renderChips()
    names = filterNames()
    for i = 0 to names.Count() - 1
        chip = m.chips.getChild(i)
        background = chip.getChild(0)
        label = chip.getChild(1)
        name = names[i]
        label.text = SearchChipText(m.filters, name)
        if m.area = "chips" and m.chipIndex = i
            background.color = "0x2B5FD9FF"
            label.color = "0xFFFFFFFF"
        else if not SearchFilterApplies(m.filters, name)
            background.color = "0x1C1D21FF"
            label.color = "0x5E616AFF"
        else if not SearchFilterIsDefault(m.filters, name)
            ' Filtro activo: se distingue sin necesidad de foco.
            background.color = "0x24365FFF"
            label.color = "0xFFFFFFFF"
        else
            background.color = "0x24262CFF"
            label.color = "0xD6D8DEFF"
        end if
    end for
end sub

' Pista del menú lateral según dónde está el foco.
sub updateHint()
    if m.area = "bar"
        m.hint.text = "OK: buscar"
    else if m.area = "chips"
        m.hint.text = "OK: cambiar el filtro"
    else if m.area = "settings"
        m.hint.text = "OK: cambiar"
    else
        m.hint.text = "OK: reproducir o abrir" + Chr(10) + "*: más acciones"
    end if
end sub

sub focusBar()
    m.area = "bar"
    m.gridFocusPending = false
    m.barFrame.color = "0x2B5FD9FF"
    ' El foco va a un nodo de la barra (no a la vista, que es antecesora de la
    ' cuadrícula): las teclas suben igualmente a onKeyEvent.
    m.barFrame.setFocus(true)
    renderChips()
    updateHint()
end sub

sub focusChips(index as integer)
    m.area = "chips"
    m.barFrame.color = "0x2A2C33FF"
    m.chipIndex = index
    m.chips.setFocus(true)
    renderChips()
    updateHint()
end sub

sub focusGrid()
    grid = currentGrid()
    if grid = invalid or grid.count = 0 then return
    m.area = "grid"
    m.gridFocusPending = false
    m.barFrame.color = "0x2A2C33FF"
    grid.active = true
    renderChips()
    updateHint()
end sub

sub focusMenu()
    m.area = "menu"
    m.gridFocusPending = false
    m.barFrame.color = "0x2A2C33FF"
    m.menu.setFocus(true)
    renderChips()
    updateHint()
end sub

' Tras una búsqueda el foco espera en los filtros; al llegar resultados pasa a ellos.
sub onSearchCount()
    if m.gridFocusPending and m.top.active and m.area = "chips" and m.searchGrid.count > 0 then focusGrid()
end sub

' Filtro elegido en el diálogo de la escena. Se guarda tal cual (al volver de
' «Canales» a «Vídeos» se recuperan la fecha y la duración); se normaliza al pedir.
sub onFilter()
    change = m.top.filter
    if change = invalid or change.name = invalid then return
    m.filters[change.name] = change.value
    m.gridFocusPending = false
    if m.query <> "" then loadResults()
    focusChips(m.chipIndex)
end sub

sub openFilter(index as integer)
    ' Con el diálogo abierto, la llegada de resultados no debe mover el foco.
    m.gridFocusPending = false
    name = filterNames()[index]
    if not SearchFilterApplies(m.filters, name)
        m.top.action = { act: "toast", text: "Los canales y las listas solo se pueden filtrar por tipo." }
        return
    end if
    m.top.action = { act: "filter", name: name, filters: m.filters }
end sub

sub loadResults()
    summary = SearchFiltersSummary(m.filters)
    if summary = ""
        m.searchGrid.emptytext = "No se encontró ningún resultado."
    else
        m.searchGrid.emptytext = "No se encontró ningún resultado con estos filtros (" + summary + "). Prueba a cambiarlos."
    end if
    m.searchGrid.feed = { kind: "search", query: m.query, filters: SearchNormalizeFilters(m.filters) }
    renderBar()
end sub

sub onQuery()
    query = m.top.query
    if query = "" then return
    m.query = query
    m.menu.jumpToItem = 1
    showSection("Buscar")
    loadResults()
    ' Mientras cargan, el foco espera en los filtros y pasa a los resultados en
    ' cuanto llegan (onSearchCount).
    focusChips(m.chipIndex)
    m.gridFocusPending = true
    if not m.top.active then m.area = "chips"
end sub

sub onRefresh()
    m.subsDirty = true
    if m.section = "Guardados"
        m.savedGrid.feed = { kind: "saved" }
    else if m.section = "Inicio"
        loadRecent()
    else if m.section = "Suscripciones"
        loadSubscriptions(true)
    else if m.section = "Ajustes"
        renderSettings(m.settings.itemFocused)
    end if
    ' Si la lista se quedó vacía, el foco vuelve al menú.
    if m.top.active and m.area = "grid"
        grid = currentGrid()
        if grid = invalid or (grid.count = 0 and m.section <> "Suscripciones")
            if hasBar() then focusBar() else focusMenu()
        end if
    end if
end sub

' --- Ajustes ----------------------------------------------------------------

function regions() as object
    return ["", "MX", "ES", "AR", "CO", "CL", "PE", "VE", "EC", "US"]
end function

function onOff(value as boolean) as string
    if value then return "Activado"
    return "Desactivado"
end function

sub renderSettings(focusIndex as integer)
    settings = StoreSettings()
    region = "Automático"
    if settings.region <> "" then region = settings.region
    shorts = "Ocultos"
    if settings.shorts then shorts = "Visibles"
    suggest = "Desactivadas"
    if settings.suggest then suggest = "Activadas"
    rows = [
        ["quality", "Calidad máxima:  " + settings.quality.ToStr() + "p"]
        ["sponsor", "SponsorBlock (saltar patrocinios):  " + onOff(settings.sponsor)]
        ["shorts", "Shorts:  " + shorts]
        ["history", "Historial de vídeos:  " + onOff(settings.history)]
        ["searches", "Historial de búsquedas:  " + onOff(settings.searches)]
        ["suggest", "Sugerencias al escribir:  " + suggest]
        ["cast", "Recibir vídeos del celular:  " + onOff(settings.cast)]
        ["pair", "Vincular un celular con código de TV"]
        ["unlink", "Desvincular los celulares"]
        ["region", "País o región del contenido:  " + region]
        ["clearhistory", "Borrar el historial de vídeos y búsquedas"]
        ["clear", "Borrar todo (también guardados, suscripciones y vínculos)"]
        ["diag", "Diagnóstico de reproducción y envío"]
        ["about", "Acerca de YT Clean"]
    ]
    m.settingKeys = []
    content = CreateObject("roSGNode", "ContentNode")
    for each row in rows
        m.settingKeys.Push(row[0])
        entry = content.createChild("ContentNode")
        entry.title = row[1]
    end for
    m.settings.content = content
    if focusIndex < 0 or focusIndex >= rows.Count() then focusIndex = 0
    m.settings.jumpToItem = focusIndex
    m.settingsNote.text = "Historial, búsquedas, guardados y suscripciones se quedan en esta Roku. Sin cuenta y sin anuncios."
end sub

sub onSettingSelected()
    index = m.settings.itemSelected
    if index < 0 or index >= m.settingKeys.Count() then return
    key = m.settingKeys[index]
    settings = StoreSettings()
    if key = "quality"
        options = [360, 480, 720, 1080]
        position = 0
        for i = 0 to options.Count() - 1
            if options[i] = settings.quality then position = i
        end for
        settings.quality = options[(position + 1) mod options.Count()]
    else if key = "sponsor"
        settings.sponsor = not settings.sponsor
    else if key = "shorts"
        settings.shorts = not settings.shorts
        m.subsDirty = true
    else if key = "history"
        settings.history = not settings.history
        if not settings.history then m.top.action = { act: "toast", text: "Ya no se guarda lo que ves. Para quitar lo ya guardado: «Borrar el historial»." }
    else if key = "searches"
        settings.searches = not settings.searches
    else if key = "suggest"
        settings.suggest = not settings.suggest
    else if key = "cast"
        settings.cast = not settings.cast
        StoreSaveSettings(settings)
        renderSettings(index)
        m.top.action = { act: "castsetting" }
        return
    else if key = "region"
        options = regions()
        position = 0
        for i = 0 to options.Count() - 1
            if options[i] = settings.region then position = i
        end for
        settings.region = options[(position + 1) mod options.Count()]
    else
        acts = { pair: "paircode", unlink: "unlink", clearhistory: "clearhistory", clear: "confirmclear", diag: "diag", about: "about" }
        m.top.action = { act: acts[key] }
        return
    end if
    StoreSaveSettings(settings)
    renderSettings(index)
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.area = "menu"
        if key = "right"
            enterPanel()
            return true
        end if
        return false
    end if

    if m.area = "bar"
        if key = "OK"
            openSearch()
            return true
        else if key = "down"
            if m.section = "Buscar" and m.query <> "" then focusChips(m.chipIndex) else focusGrid()
            return true
        else if key = "left" or key = "back"
            focusMenu()
            return true
        end if
        return key = "up" or key = "right"
    end if

    if m.area = "chips"
        ' El usuario ya está en los filtros: no se le quita el foco al llegar resultados.
        m.gridFocusPending = false
        if key = "left"
            if m.chipIndex > 0 then focusChips(m.chipIndex - 1) else focusMenu()
            return true
        else if key = "right"
            if m.chipIndex < filterNames().Count() - 1 then focusChips(m.chipIndex + 1)
            return true
        else if key = "OK"
            openFilter(m.chipIndex)
            return true
        else if key = "up"
            focusBar()
            return true
        else if key = "down"
            focusGrid()
            return true
        else if key = "back"
            focusMenu()
            return true
        end if
        return false
    end if

    ' Cuadrícula: Arriba desde la primera fila sube a los filtros o a la barra.
    if key = "up" and m.area = "grid" and hasBar()
        if m.section = "Buscar" and m.query <> "" then focusChips(m.chipIndex) else focusBar()
        return true
    end if
    if key = "left" or key = "back"
        focusMenu()
        return true
    end if
    return false
end function
