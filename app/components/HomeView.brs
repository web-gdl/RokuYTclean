' Secciones del menú, en orden.
function sections() as object
    return ["Buscar", "Suscripciones", "Guardados", "Historial", "Ajustes"]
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
    m.searchGrid = m.top.findNode("searchGrid")
    m.subsGrid = m.top.findNode("subsGrid")
    m.localGrid = m.top.findNode("localGrid")
    m.settingsPanel = m.top.findNode("settingsPanel")
    m.settings = m.top.findNode("settings")
    m.settingsNote = m.top.findNode("settingsNote")

    content = CreateObject("roSGNode", "ContentNode")
    for each name in sections()
        entry = content.createChild("ContentNode")
        entry.title = name
    end for
    m.menu.content = content

    m.section = -1
    ' Zona con el foco: menu, bar, chips, grid o settings.
    m.area = "menu"
    m.query = ""
    m.filters = SearchDefaultFilters()
    m.chipIndex = 0
    m.recentSnapshot = invalid
    m.gridFocusPending = false
    m.subsLoaded = 0
    m.subsDirty = true

    buildChips()
    m.searchGrid.showheading = false
    m.subsGrid.heading = "Suscripciones"

    for each grid in [m.searchGrid, m.subsGrid, m.localGrid]
        grid.observeField("action", "onGridAction")
    end for
    m.searchGrid.observeField("count", "onSearchCount")
    m.menu.observeField("itemFocused", "onMenuFocused")
    m.menu.observeField("itemSelected", "onMenuSelected")
    m.settings.observeField("itemSelected", "onSettingSelected")

    showSection(0)
    showRecent()
end sub

sub onGridAction(event as object)
    m.top.action = event.getData()
end sub

sub onActive()
    if not m.top.active then return
    ' Al volver (por ejemplo, del reproductor) el historial puede haber cambiado.
    if m.section = 0 and m.query = "" then showRecent()
    if m.area = "grid" and currentGrid() <> invalid and currentGrid().count > 0
        currentGrid().active = true
    else if m.area = "settings"
        m.settings.setFocus(true)
    else if m.area = "bar" and m.section = 0
        focusBar()
    else if m.area = "chips" and m.section = 0 and m.query <> ""
        focusChips(m.chipIndex)
    else
        focusMenu()
    end if
end sub

function currentGrid() as dynamic
    if m.section = 0 then return m.searchGrid
    if m.section = 1 then return m.subsGrid
    if m.section = 2 or m.section = 3 then return m.localGrid
    return invalid
end function

sub onMenuFocused()
    showSection(m.menu.itemFocused)
end sub

sub showSection(index as integer)
    if index = m.section then return
    m.section = index
    m.searchPanel.visible = (index = 0)
    m.searchGrid.visible = (index = 0)
    m.subsGrid.visible = (index = 1)
    m.localGrid.visible = (index = 2 or index = 3)
    m.settingsPanel.visible = (index = 4)

    if index = 0
        if m.query = "" then showRecent()
    else if index = 1
        loadSubscriptions(false)
    else if index = 2
        m.localGrid.heading = "Guardados"
        m.localGrid.emptytext = "Aún no has guardado ningún vídeo. Pulsa * sobre un vídeo y elige «Guardar»."
        m.localGrid.feed = { kind: "saved" }
    else if index = 3
        m.localGrid.heading = "Historial"
        if StoreSettings().history
            m.localGrid.emptytext = "Todavía no has visto ningún vídeo."
        else
            m.localGrid.emptytext = "El historial está desactivado: no se guarda ni se muestra. Puedes activarlo en Ajustes."
        end if
        m.localGrid.feed = { kind: "history" }
    else if index = 4
        renderSettings(0)
    end if
end sub

' --- Buscar: historial, barra y filtros --------------------------------------

' Sin búsqueda: últimos vídeos vistos debajo de la barra.
sub showRecent()
    snapshot = StoreRawRead("history") + "|" + StoreSettings().history.ToStr()
    ' Solo se recarga si el historial cambió, para no perder la posición en la cuadrícula.
    if m.recentSnapshot <> invalid and m.query = "" and snapshot = m.recentSnapshot and m.searchGrid.feed <> invalid and m.searchGrid.feed.kind = "history" then return
    m.recentSnapshot = snapshot
    m.query = ""
    m.barText.text = "Buscar en YouTube o escribir un enlace"
    m.barText.color = "0x8A8D96FF"
    m.chips.visible = false
    m.caption.visible = true
    m.searchGrid.translation = [290, 148]
    if StoreSettings().history
        m.searchGrid.emptytext = "Aquí aparecerán los últimos vídeos que veas. Pulsa OK en la barra para buscar."
    else
        m.searchGrid.emptytext = "El historial está desactivado: no se guarda ni se muestra lo que ves. Puedes activarlo en Ajustes. Pulsa OK en la barra para buscar."
    end if
    m.searchGrid.feed = { kind: "history" }
end sub

sub showResults()
    m.barText.text = m.query
    m.barText.color = "0xF2F2F4FF"
    m.chips.visible = true
    m.caption.visible = false
    m.searchGrid.translation = [290, 162]
    summary = SearchFiltersSummary(m.filters)
    if summary = ""
        m.searchGrid.emptytext = "No se encontró ningún resultado."
    else
        m.searchGrid.emptytext = "No se encontró ningún resultado con estos filtros (" + summary + "). Prueba a cambiarlos."
    end if
    m.searchGrid.feed = { kind: "search", query: m.query, filters: SearchNormalizeFilters(m.filters) }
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
        focused = (m.area = "chips" and m.chipIndex = i)
        if focused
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
        m.hint.text = "OK: cambiar el filtro" + Chr(10) + "Atrás: ver el historial"
    else if m.area = "grid" and m.section = 0 and m.query <> ""
        m.hint.text = "OK: abrir" + Chr(10) + "*: más acciones" + Chr(10) + "Atrás: ver el historial"
    else if m.area = "settings"
        m.hint.text = "OK: cambiar"
    else
        m.hint.text = "OK: reproducir" + Chr(10) + "*: más acciones"
    end if
end sub

sub focusBar()
    m.area = "bar"
    m.gridFocusPending = false
    m.barFrame.color = "0x2B5FD9FF"
    m.top.setFocus(true)
    renderChips()
    updateHint()
end sub

sub focusChips(index as integer)
    m.area = "chips"
    m.barFrame.color = "0x2A2C33FF"
    m.chipIndex = index
    m.top.setFocus(true)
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

' Filtro elegido en el diálogo de la escena.
sub onFilter()
    change = m.top.filter
    if change = invalid or change.name = invalid then return
    ' Se guarda lo elegido tal cual (al volver de «Canales» a «Vídeos» se recuperan
    ' la fecha y la duración); se normaliza solo al pedir los resultados.
    m.filters[change.name] = change.value
    if m.query <> "" then showResults()
    focusChips(m.chipIndex)
end sub

sub openFilter(index as integer)
    name = filterNames()[index]
    if not SearchFilterApplies(m.filters, name)
        m.top.action = { act: "toast", text: "Los canales y las listas solo se pueden filtrar por tipo." }
        return
    end if
    m.top.action = { act: "filter", name: name, filters: m.filters }
end sub

sub openSearch()
    note = ""
    if m.query <> "" then note = SearchFiltersSummary(m.filters)
    m.top.action = { act: "search", filtersnote: note }
end sub

' --- Suscripciones ------------------------------------------------------------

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
    index = m.menu.itemSelected
    if index = 0
        openSearch()
    else
        enterPanel()
    end if
end sub

sub enterPanel()
    if m.section = 4
        m.area = "settings"
        m.settings.setFocus(true)
        updateHint()
        return
    end if
    if m.section = 0
        focusBar()
        return
    end if
    grid = currentGrid()
    if grid <> invalid and grid.count > 0 then focusGrid()
end sub


sub onQuery()
    query = m.top.query
    if query = "" then return
    m.query = query
    m.menu.jumpToItem = 0
    showSection(0)
    showResults()
    ' Mientras cargan, el foco espera en los filtros (siempre visibles) y pasa a
    ' los resultados en cuanto llegan (onSearchCount).
    focusChips(m.chipIndex)
    m.gridFocusPending = true
end sub

sub onRefresh()
    m.subsDirty = true
    if m.section = 2
        m.localGrid.feed = { kind: "saved" }
    else if m.section = 3
        m.localGrid.feed = { kind: "history" }
    else if m.section = 1
        loadSubscriptions(true)
    else if m.section = 0 and m.query = ""
        m.recentSnapshot = invalid
        showRecent()
    end if
    ' Si la lista se quedó vacía, el foco vuelve a la barra o al menú.
    if m.top.active and m.area = "grid"
        grid = currentGrid()
        if grid = invalid or (grid.count = 0 and m.section <> 1)
            if m.section = 0 then focusBar() else focusMenu()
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
    rows = [
        "Calidad máxima:  " + settings.quality.ToStr() + "p"
        "SponsorBlock (saltar patrocinios):  " + onOff(settings.sponsor)
        "Shorts:  " + shorts
        "Historial de vídeos y búsquedas:  " + onOff(settings.history)
        "Sugerencias al escribir:  " + onOff(settings.suggest)
        "País o región del contenido:  " + region
        "Borrar historial y búsquedas recientes"
        "Borrar guardados, suscripciones e historial"
        "Diagnóstico de la última reproducción"
        "Acerca de YT Clean"
    ]
    content = CreateObject("roSGNode", "ContentNode")
    for each row in rows
        entry = content.createChild("ContentNode")
        entry.title = row
    end for
    m.settings.content = content
    m.settings.jumpToItem = focusIndex
    limits = CfgLimits()
    note = "Todo se guarda solo en esta Roku: hasta " + limits.saved.ToStr() + " vídeos guardados, " + limits.subs.ToStr() + " canales, " + limits.history.ToStr() + " vídeos de historial y " + limits.searches.ToStr() + " búsquedas. Sin cuenta, sin anuncios y sin rastreo."
    if settings.suggest then note = note + " Con las sugerencias activadas, YouTube recibe lo que escribes mientras escribes."
    m.settingsNote.text = note
end sub

sub onSettingSelected()
    index = m.settings.itemSelected
    settings = StoreSettings()
    if index = 0
        options = [360, 480, 720, 1080]
        position = 0
        for i = 0 to options.Count() - 1
            if options[i] = settings.quality then position = i
        end for
        settings.quality = options[(position + 1) mod options.Count()]
    else if index = 1
        settings.sponsor = not settings.sponsor
    else if index = 2
        settings.shorts = not settings.shorts
        m.subsDirty = true
    else if index = 3
        settings.history = not settings.history
    else if index = 4
        settings.suggest = not settings.suggest
    else if index = 5
        options = regions()
        position = 0
        for i = 0 to options.Count() - 1
            if options[i] = settings.region then position = i
        end for
        settings.region = options[(position + 1) mod options.Count()]
    else if index = 6
        m.top.action = { act: "confirmclearhistory" }
        return
    else if index = 7
        m.top.action = { act: "confirmclear" }
        return
    else if index = 8
        m.top.action = { act: "diag" }
        return
    else if index = 9
        m.top.action = { act: "about" }
        return
    end if
    if not StoreSaveSettings(settings)
        m.top.action = { act: "toast", text: "No se pudo guardar el ajuste: no queda espacio. Borra el historial o algún guardado." }
    end if
    m.recentSnapshot = invalid
    renderSettings(index)
end sub

' --- Teclas -----------------------------------------------------------------

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.area = "menu"
        if key = "right"
            enterPanel()
            return true
        end if
        return false
    end if

    ' En Buscar, Atrás desde los resultados vuelve al historial.
    if key = "back" and m.section = 0 and m.query <> ""
        showRecent()
        focusBar()
        return true
    end if

    if m.area = "bar"
        if key = "OK"
            openSearch()
            return true
        else if key = "down"
            if m.query <> "" then focusChips(m.chipIndex) else focusGrid()
            return true
        else if key = "left" or key = "back"
            focusMenu()
            return true
        end if
        return key = "up" or key = "right"
    end if

    if m.area = "chips"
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

    ' Cuadrícula o ajustes: lo que no consumen sube hasta aquí.
    if key = "up" and m.section = 0 and m.area = "grid"
        if m.query <> "" then focusChips(m.chipIndex) else focusBar()
        return true
    end if
    if key = "left" or key = "back"
        focusMenu()
        return true
    end if
    return false
end function
