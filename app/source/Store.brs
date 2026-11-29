' Datos locales en el registro de la Roku (sección "ytclean"). Nada sale de la tele.
' Todas las claves de los objetos van en minúsculas a propósito.

function StoreRead(key as string, fallback as dynamic) as dynamic
    section = CreateObject("roRegistrySection", "ytclean")
    raw = section.Read(key)
    if UIsStr(raw) and raw <> ""
        value = ParseJson(raw)
        if value <> invalid then return value
    end if
    return fallback
end function

' El registro de una app tiene 16 KB. Si una escritura no cabe, se hace sitio
' recortando el historial a 5 vídeos y se reintenta una vez.
function StoreWrite(key as string, value as dynamic) as boolean
    section = CreateObject("roRegistrySection", "ytclean")
    ok = section.Write(key, FormatJson(value))
    if not ok and key = "history" and UIsArray(value) and value.Count() > 5
        ' El propio historial no cabe: se guarda solo lo más reciente.
        while value.Count() > 5
            value.Pop()
        end while
        ok = section.Write(key, FormatJson(value))
    else if not ok and key <> "history"
        history = StoreRead("history", [])
        if UIsArray(history) and history.Count() > 5
            while history.Count() > 5
                history.Pop()
            end while
            section.Write("history", FormatJson(history))
            ok = section.Write(key, FormatJson(value))
        end if
    end if
    section.Flush()
    return ok
end function

' Versión del formato de los ajustes. Al pasar de una versión anterior se
' aplican los cambios de valores por defecto que lo requieran.
function StoreSettingsVersion() as integer
    return 2
end function

function StoreSettings() as object
    settings = {
        quality: 720
        sponsor: true
        shorts: false
        history: true
        searches: true
        suggest: true
        cast: true
        region: ""
        v: StoreSettingsVersion()
    }
    saved = StoreRead("settings", invalid)
    if type(saved) = "roAssociativeArray"
        ' Hasta 0.1.x el historial venía desactivado: sin respuesta a la pregunta
        ' de 0.2 se respeta ese valor (ver StoreNeedsHistoryPrompt).
        if UInt(saved["v"]) < 2 then settings.history = false
        for each key in ["sponsor", "shorts", "history", "searches", "suggest", "cast"]
            if UIsBool(saved[key]) then settings[key] = saved[key]
        end for
        if UIsStr(saved["region"]) then settings.region = saved["region"]
        if UInt(saved["quality"]) >= 144 then settings.quality = UInt(saved["quality"])
    else if StoreIsUpgrade()
        settings.history = false
    end if
    return settings
end function

' Primer arranque de 0.2 o posterior en una instalación nueva: se guardan los
' ajustes (con su versión) antes de que exista ningún otro dato, para que el
' historial que se cree después no se confunda con una actualización.
sub StoreInitSettings()
    section = CreateObject("roRegistrySection", "ytclean")
    if section.Exists("settings") or StoreIsUpgrade() then return
    StoreSaveSettings(StoreSettings())
end sub

' true si ya había datos de una versión anterior (no es una instalación nueva).
function StoreIsUpgrade() as boolean
    section = CreateObject("roRegistrySection", "ytclean")
    return section.Exists("saved") or section.Exists("subs") or section.Exists("history")
end function

' Al actualizar desde 0.1.x (historial desactivado por defecto) se pregunta una
' vez si se quiere activar, en vez de activarlo sin avisar.
function StoreNeedsHistoryPrompt() as boolean
    saved = StoreRead("settings", invalid)
    if UIsAA(saved)
        if UInt(saved["v"]) >= 2 then return false
        return not UTrue(saved["history"])
    end if
    return StoreIsUpgrade()
end function

sub StoreSaveSettings(settings as object)
    settings.v = StoreSettingsVersion()
    StoreWrite("settings", settings)
end sub

' Versión mínima de un vídeo para guardarlo (la miniatura se deduce del ID).
function StoreCompact(item as object) as object
    return {
        id: UStr(item.id)
        title: UTruncate(UStr(item.title), 60)
        channel: UTruncate(UStr(item.channel), 30)
        channelid: UStr(item.channelid)
        dur: UStr(item.dur)
    }
end function

function StoreIndexOf(list as object, id as string) as integer
    for i = 0 to list.Count() - 1
        if list[i].id = id then return i
    end for
    return -1
end function

function StoreIsSaved(id as string) as boolean
    return StoreIndexOf(StoreRead("saved", []), id) >= 0
end function

' Guarda o quita un vídeo. Devuelve "on", "off" o "full" (sin espacio).
function StoreToggleSaved(item as object) as string
    list = StoreRead("saved", [])
    index = StoreIndexOf(list, item.id)
    if index >= 0
        list.Delete(index)
        StoreWrite("saved", list)
        return "off"
    end if
    if list.Count() >= CfgLimits().saved then return "full"
    list.Unshift(StoreCompact(item))
    if not StoreWrite("saved", list) then return "full"
    return "on"
end function

function StoreSubs() as object
    return StoreRead("subs", [])
end function

function StoreIsSubscribed(channelId as string) as boolean
    return StoreIndexOf(StoreSubs(), channelId) >= 0
end function

' Sigue o deja de seguir un canal. Devuelve "on", "off" o "full" (límite alcanzado).
function StoreToggleSub(channelId as string, name as string) as string
    list = StoreSubs()
    index = StoreIndexOf(list, channelId)
    if index >= 0
        list.Delete(index)
        StoreWrite("subs", list)
        return "off"
    end if
    if list.Count() >= CfgLimits().subs then return "full"
    list.Push({ id: channelId, name: UTruncate(name, 30) })
    StoreWrite("subs", list)
    return "on"
end function

sub StoreAddHistory(item as object)
    if not StoreSettings().history then return
    list = StoreRead("history", [])
    entry = StoreCompact(item)
    index = StoreIndexOf(list, entry.id)
    if index >= 0
        ' Se conserva lo ya visto, para poder seguir donde se dejó.
        previous = list[index]
        entry.pos = UInt(previous.pos)
        entry.len = UInt(previous.len)
        if entry.title = "" then entry.title = UStr(previous.title)
        if entry.channel = "" then entry.channel = UStr(previous.channel)
        if entry.channelid = "" then entry.channelid = UStr(previous.channelid)
        if entry.dur = "" then entry.dur = UStr(previous.dur)
        list.Delete(index)
    end if
    list.Unshift(entry)
    max = CfgLimits().history
    while list.Count() > max
        list.Pop()
    end while
    StoreWrite("history", list)
end sub

' Guarda por dónde va un vídeo del historial (segundos vistos y duración).
' Cerca del final se pone a cero: el vídeo se considera terminado.
sub StoreSetProgress(id as string, position as integer, length as integer)
    if not StoreSettings().history then return
    list = StoreRead("history", [])
    index = StoreIndexOf(list, id)
    if index < 0 then return
    if length > 0 and position >= length - 20 then position = 0
    if position < 0 then position = 0
    entry = list[index]
    if UInt(entry.pos) = position and UInt(entry.len) = length then return
    entry.pos = position
    if length > 0 then entry.len = length
    list[index] = entry
    StoreWrite("history", list)
end sub

' Segundo desde el que seguir un vídeo, o 0 si no hay nada que reanudar.
function StoreResumePosition(id as string) as integer
    if not StoreSettings().history then return 0
    list = StoreRead("history", [])
    index = StoreIndexOf(list, id)
    if index < 0 then return 0
    position = UInt(list[index].pos)
    if position < 15 then return 0
    return position
end function

' --- Búsquedas recientes ----------------------------------------------------

function StoreSearches() as object
    if not StoreSettings().searches then return []
    list = StoreRead("searches", [])
    out = []
    for each text in list
        if UIsStr(text) and text <> "" then out.Push(text)
    end for
    return out
end function

sub StoreAddSearch(text as string)
    if not StoreSettings().searches then return
    value = UTruncate(text.Trim(), 60)
    if value = "" then return
    list = StoreRead("searches", [])
    out = [value]
    key = LCase(value)
    for each previous in list
        if UIsStr(previous) and LCase(previous) <> key and out.Count() < CfgLimits().searches then out.Push(previous)
    end for
    StoreWrite("searches", out)
end sub

sub StoreDeleteSearch(text as string)
    list = StoreRead("searches", [])
    out = []
    for each previous in list
        if UIsStr(previous) and previous <> text then out.Push(previous)
    end for
    StoreWrite("searches", out)
end sub

' --- Envío desde el celular -------------------------------------------------

' Identidad de esta tele para el envío desde el celular. El ID de dispositivo
' es aleatorio y no identifica a la Roku; la pantalla («screen») la asigna
' YouTube y se conserva para que los celulares vinculados con código sigan
' reconociendo la tele.
function StoreCastIdentity() as object
    data = StoreRead("cast", invalid)
    if not UIsAA(data) then data = {}
    changed = false
    if not UIsStr(data.device) or data.device.Len() < 16
        data.device = CreateObject("roDeviceInfo").GetRandomUUID()
        changed = true
    end if
    if not UIsStr(data.screen) then data.screen = ""
    if not UIsBool(data.paired) then data.paired = false
    if changed then StoreWrite("cast", data)
    return data
end function

sub StoreSetCastScreen(screenId as string)
    data = StoreCastIdentity()
    if data.screen = screenId then return
    data.screen = screenId
    StoreWrite("cast", data)
end sub

sub StoreSetCastPaired(paired as boolean)
    data = StoreCastIdentity()
    data.paired = paired
    data.codeat = 0
    StoreWrite("cast", data)
end sub

' Se generó un código de TV: durante una hora, el celular que se conecte queda
' vinculado (aunque la app se cierre entre medias).
sub StoreSetCodeIssued()
    data = StoreCastIdentity()
    data.codeat = CreateObject("roDateTime").AsSeconds()
    StoreWrite("cast", data)
end sub

function StoreCodePending() as boolean
    data = StoreCastIdentity()
    at = UInt(data.codeat)
    if at <= 0 then return false
    return CreateObject("roDateTime").AsSeconds() - at < 3600
end function

' Olvida la pantalla y los celulares vinculados (se generará una nueva).
sub StoreResetCast()
    data = StoreCastIdentity()
    data.screen = ""
    data.paired = false
    data.codeat = 0
    StoreWrite("cast", data)
end sub

' Borra solo el historial de vídeos y de búsquedas.
sub StoreClearHistory()
    section = CreateObject("roRegistrySection", "ytclean")
    section.Delete("history")
    section.Delete("searches")
    section.Flush()
end sub

sub StoreClearAll()
    section = CreateObject("roRegistrySection", "ytclean")
    for each key in ["saved", "subs", "history", "searches", "cast"]
        section.Delete(key)
    end for
    section.Flush()
end sub
