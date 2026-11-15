' Secciones del menú, en orden.
function sections() as object
    return ["Buscar", "Suscripciones", "Guardados", "Historial", "Ajustes"]
end function

sub init()
    m.menu = m.top.findNode("menu")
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
    m.area = "menu"
    m.query = ""
    m.subsLoaded = 0
    m.subsDirty = true

    m.searchGrid.heading = "Buscar"
    m.searchGrid.emptytext = "Pulsa OK para buscar un vídeo o pegar un enlace de YouTube."
    m.searchGrid.feed = { kind: "none" }
    m.subsGrid.heading = "Suscripciones"

    for each grid in [m.searchGrid, m.subsGrid, m.localGrid]
        grid.observeField("action", "onGridAction")
    end for
    m.menu.observeField("itemFocused", "onMenuFocused")
    m.menu.observeField("itemSelected", "onMenuSelected")
    m.settings.observeField("itemSelected", "onSettingSelected")

    showSection(0)
end sub

sub onGridAction(event as object)
    m.top.action = event.getData()
end sub

sub onActive()
    if not m.top.active then return
    if m.area = "grid" and currentGrid() <> invalid and currentGrid().count > 0
        currentGrid().active = true
    else if m.area = "settings"
        m.settings.setFocus(true)
    else
        m.area = "menu"
        m.menu.setFocus(true)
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
    m.searchGrid.visible = (index = 0)
    m.subsGrid.visible = (index = 1)
    m.localGrid.visible = (index = 2 or index = 3)
    m.settingsPanel.visible = (index = 4)

    if index = 1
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
            m.localGrid.emptytext = "El historial está desactivado. Puedes activarlo en Ajustes."
        end if
        m.localGrid.feed = { kind: "history" }
    else if index = 4
        renderSettings(0)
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
    index = m.menu.itemSelected
    if index = 0
        m.top.action = { act: "search" }
    else
        enterPanel()
    end if
end sub

sub enterPanel()
    if m.section = 4
        m.area = "settings"
        m.settings.setFocus(true)
        return
    end if
    grid = currentGrid()
    if grid <> invalid and grid.count > 0
        m.area = "grid"
        grid.active = true
    else if m.section = 0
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
    m.menu.jumpToItem = 0
    showSection(0)
    m.searchGrid.heading = "Resultados de «" + UTruncate(m.query, 40) + "»"
    m.searchGrid.emptytext = "No se encontró ningún vídeo."
    m.searchGrid.feed = { kind: "search", query: m.query }
    m.area = "grid"
    m.searchGrid.active = true
end sub

sub onRefresh()
    m.subsDirty = true
    if m.section = 2
        m.localGrid.feed = { kind: "saved" }
    else if m.section = 3
        m.localGrid.feed = { kind: "history" }
    else if m.section = 1
        loadSubscriptions(true)
    end if
    ' Si la lista se quedó vacía, el foco vuelve al menú.
    if m.top.active and m.area = "grid"
        grid = currentGrid()
        if grid = invalid or (grid.count = 0 and m.section <> 1) then focusMenu()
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
        "Historial:  " + onOff(settings.history)
        "País o región del contenido:  " + region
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
    m.settingsNote.text = "Todo se guarda solo en esta Roku: hasta " + limits.saved.ToStr() + " vídeos guardados, " + limits.subs.ToStr() + " canales y " + limits.history.ToStr() + " vídeos de historial. Sin cuenta, sin anuncios y sin rastreo."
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
        options = regions()
        position = 0
        for i = 0 to options.Count() - 1
            if options[i] = settings.region then position = i
        end for
        settings.region = options[(position + 1) mod options.Count()]
    else if index = 5
        m.top.action = { act: "confirmclear" }
        return
    else if index = 6
        m.top.action = { act: "diag" }
        return
    else if index = 7
        m.top.action = { act: "about" }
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
