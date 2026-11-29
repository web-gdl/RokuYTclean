' Pantalla principal: menú a la izquierda y, a la derecha, la sección elegida.
' Al abrir la app se muestra «Inicio» con los vídeos vistos recientemente.

function sections() as object
    return ["Inicio", "Buscar", "Suscripciones", "Guardados", "Ajustes"]
end function

sub init()
    m.menu = m.top.findNode("menu")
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

    m.recentGrid.heading = "Vistos recientemente"
    m.searchGrid.heading = "Buscar"
    m.searchGrid.emptytext = "Pulsa OK para buscar un vídeo."
    m.searchGrid.feed = { kind: "none" }
    m.subsGrid.heading = "Suscripciones"
    m.savedGrid.heading = "Guardados"

    for each grid in [m.recentGrid, m.searchGrid, m.subsGrid, m.savedGrid]
        grid.observeField("action", "onGridAction")
    end for
    m.menu.observeField("itemFocused", "onMenuFocused")
    m.menu.observeField("itemSelected", "onMenuSelected")
    m.settings.observeField("itemSelected", "onSettingSelected")

    showSection("Inicio")
    ' Con historial, la app abre directamente sobre el último vídeo visto.
    if m.recentGrid.count > 0 then m.area = "grid"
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
        grid.active = true
    else if m.area = "settings"
        m.settings.setFocus(true)
    else
        m.area = "menu"
        m.menu.setFocus(true)
    end if
end sub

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
        m.recentGrid.emptytext = "Aquí aparecerán los últimos vídeos que veas. Baja hasta «Buscar» y pulsa OK para empezar."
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
        m.top.action = { act: "search" }
    else
        enterPanel()
    end if
end sub

sub enterPanel()
    if m.section = "Ajustes"
        m.area = "settings"
        m.settings.setFocus(true)
        return
    end if
    grid = currentGrid()
    if grid <> invalid and grid.count > 0
        m.area = "grid"
        grid.active = true
    else if m.section = "Buscar" or m.section = "Inicio"
        m.top.action = { act: "search" }
    end if
end sub

sub focusMenu()
    m.area = "menu"
    m.menu.setFocus(true)
end sub

sub onQuery()
    m.query = m.top.query
    if m.query = "" then return
    m.menu.jumpToItem = 1
    showSection("Buscar")
    m.searchGrid.heading = "Resultados de «" + UTruncate(m.query, 40) + "»"
    m.searchGrid.emptytext = "No se encontró ningún vídeo."
    m.searchGrid.feed = { kind: "search", query: m.query }
    m.area = "grid"
    if m.top.active then m.searchGrid.active = true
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
        if grid = invalid or (grid.count = 0 and m.section <> "Suscripciones") then focusMenu()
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
    else
        if key = "left" or key = "back"
            focusMenu()
            return true
        end if
    end if
    return false
end function
