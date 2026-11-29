' Datos locales en el registro de la Roku (sección "ytclean"). Nada sale de la tele.
' Todas las claves de los objetos van en minúsculas a propósito.
'
' El registro de una app Roku admite 16 KB en total. StoreWrite comprueba que la
' suma de todas las claves no pase de CfgLimits().bytes: el historial y las
' búsquedas recientes se recortan (lo más antiguo primero) y el resto de datos no
' se escribe si no cabe (la función devuelve false y la app lo avisa).

' --- Acceso al registro (lo único que cambia en las pruebas fuera de la Roku) ---

function StoreRawRead(key as string) as string
    section = CreateObject("roRegistrySection", "ytclean")
    raw = section.Read(key)
    if UIsStr(raw) then return raw
    return ""
end function

function StoreRawWrite(key as string, text as string) as boolean
    section = CreateObject("roRegistrySection", "ytclean")
    ok = section.Write(key, text)
    section.Flush()
    return ok
end function

sub StoreRawDelete(keys as object)
    section = CreateObject("roRegistrySection", "ytclean")
    for each key in keys
        section.Delete(key)
    end for
    section.Flush()
end sub

' --- Lectura y escritura con límite de tamaño -------------------------------

function StoreKeys() as object
    return ["settings", "saved", "subs", "history", "searches", "notice"]
end function

function StoreRead(key as string, fallback as dynamic) as dynamic
    raw = StoreRawRead(key)
    if raw <> ""
        value = ParseJson(raw)
        if value <> invalid then return value
    end if
    return fallback
end function

' Bytes que ocupan en el registro todas las claves salvo `except`.
function StoreUsedBytes(except as string) as integer
    total = 0
    for each key in StoreKeys()
        if key <> except then total = total + key.Len() + UByteLen(StoreRawRead(key))
    end for
    return total
end function

function StoreWrite(key as string, value as dynamic) as boolean
    text = FormatJson(value)
    room = CfgLimits().bytes - StoreUsedBytes(key) - key.Len()
    if UByteLen(text) > room
        if (key = "history" or key = "searches") and UIsArray(value)
            ' Historial y búsquedas son prescindibles: se recortan (lo más antiguo primero).
            while value.Count() > 0 and UByteLen(text) > room
                value.Pop()
                text = FormatJson(value)
            end while
        else
            ' Lo importante (guardados, canales, ajustes) hace sitio quitando
            ' búsquedas y después historial antiguos.
            for each spare in ["searches", "history"]
                while UByteLen(text) > room and StoreShrink(spare)
                    room = CfgLimits().bytes - StoreUsedBytes(key) - key.Len()
                end while
            end for
            if UByteLen(text) > room then return false
        end if
    end if
    return StoreRawWrite(key, text)
end function

' Quita el elemento más antiguo de una lista prescindible. false si ya estaba vacía.
function StoreShrink(key as string) as boolean
    list = StoreRead(key, [])
    if not UIsArray(list) or list.Count() = 0 then return false
    list.Pop()
    return StoreRawWrite(key, FormatJson(list))
end function

function StoreSettings() as object
    settings = { quality: 720, sponsor: true, shorts: false, history: true, suggest: true, region: "" }
    saved = StoreRead("settings", invalid)
    if type(saved) = "roAssociativeArray"
        for each key in ["sponsor", "shorts", "history", "suggest"]
            if saved[key] <> invalid and GetInterface(saved[key], "ifBoolean") <> invalid then settings[key] = saved[key]
        end for
        if UIsStr(saved["region"]) then settings.region = saved["region"]
        if UInt(saved["quality"]) >= 144 then settings.quality = UInt(saved["quality"])
    end if
    return settings
end function

function StoreSaveSettings(settings as object) as boolean
    return StoreWrite("settings", settings)
end function

' Versión mínima de un vídeo para guardarlo (la miniatura se deduce del ID).
function StoreCompact(item as object) as object
    return {
        id: UStr(item.id)
        title: UTruncate(UStr(item.title), 70)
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

' Guarda o quita un vídeo. Devuelve "on" (guardado), "off" (quitado), "full"
' (límite de vídeos) o "nospace" (no queda espacio en el registro).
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
    if not StoreWrite("saved", list) then return "nospace"
    return "on"
end function

function StoreSubs() as object
    return StoreRead("subs", [])
end function

function StoreIsSubscribed(channelId as string) as boolean
    return StoreIndexOf(StoreSubs(), channelId) >= 0
end function

' Sigue o deja de seguir un canal. Devuelve "on", "off", "full" (límite de canales)
' o "nospace" (no queda espacio en el registro).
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
    if not StoreWrite("subs", list) then return "nospace"
    return "on"
end function

sub StoreAddHistory(item as object)
    if not StoreSettings().history then return
    list = StoreRead("history", [])
    index = StoreIndexOf(list, item.id)
    if index >= 0 then list.Delete(index)
    list.Unshift(StoreCompact(item))
    max = CfgLimits().history
    while list.Count() > max
        list.Pop()
    end while
    StoreWrite("history", list)
end sub

' --- Búsquedas recientes ------------------------------------------------------
' Se guardan con el historial (el mismo ajuste las activa y las desactiva).

function StoreSearches() as object
    list = StoreRead("searches", [])
    out = []
    if UIsArray(list)
        for each entry in list
            if UIsStr(entry) and entry <> "" then out.Push(entry)
        end for
    end if
    return out
end function

' Texto de búsqueda tal como se guarda: sin espacios sobrantes y como mucho 100 caracteres.
function StoreCleanSearch(text as string) as string
    clean = CreateObject("roRegex", "\s+", "").ReplaceAll(text.Trim(), " ")
    if clean.Len() > 100 then clean = clean.Left(100).Trim()
    return clean
end function

sub StoreAddSearch(text as string)
    if not StoreSettings().history then return
    clean = StoreCleanSearch(text)
    if clean = "" then return
    list = StoreSearches()
    for i = list.Count() - 1 to 0 step -1
        if LCase(list[i]) = LCase(clean) then list.Delete(i)
    end for
    list.Unshift(clean)
    while list.Count() > CfgLimits().searches
        list.Pop()
    end while
    StoreWrite("searches", list)
end sub

sub StoreRemoveSearch(text as string)
    list = StoreSearches()
    for i = list.Count() - 1 to 0 step -1
        if LCase(list[i]) = LCase(text) then list.Delete(i)
    end for
    StoreWrite("searches", list)
end sub

function StoreIsInHistory(id as string) as boolean
    return StoreIndexOf(StoreRead("history", []), id) >= 0
end function

sub StoreRemoveHistory(id as string)
    list = StoreRead("history", [])
    index = StoreIndexOf(list, id)
    if index >= 0
        list.Delete(index)
        StoreWrite("history", list)
    end if
end sub

' Historial visible: vacío si el ajuste está desactivado (lo guardado se conserva
' hasta que se borre, pero no se muestra).
function StoreVisibleHistory() as object
    if not StoreSettings().history then return []
    return StoreRead("history", [])
end function

function StoreVisibleSearches() as object
    if not StoreSettings().history then return []
    return StoreSearches()
end function

sub StoreClearHistory()
    StoreRawDelete(["history", "searches"])
end sub

sub StoreClearAll()
    StoreRawDelete(["saved", "subs", "history", "searches"])
end sub
