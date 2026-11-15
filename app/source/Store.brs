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

function StoreWrite(key as string, value as dynamic) as boolean
    section = CreateObject("roRegistrySection", "ytclean")
    ok = section.Write(key, FormatJson(value))
    section.Flush()
    return ok
end function

function StoreSettings() as object
    settings = { quality: 720, sponsor: true, shorts: false, history: false, region: "" }
    saved = StoreRead("settings", invalid)
    if type(saved) = "roAssociativeArray"
        for each key in ["sponsor", "shorts", "history"]
            if saved[key] <> invalid and GetInterface(saved[key], "ifBoolean") <> invalid then settings[key] = saved[key]
        end for
        if UIsStr(saved["region"]) then settings.region = saved["region"]
        if UInt(saved["quality"]) >= 144 then settings.quality = UInt(saved["quality"])
    end if
    return settings
end function

sub StoreSaveSettings(settings as object)
    StoreWrite("settings", settings)
end sub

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

' Guarda o quita un vídeo. Devuelve true si ha quedado guardado.
function StoreToggleSaved(item as object) as boolean
    list = StoreRead("saved", [])
    index = StoreIndexOf(list, item.id)
    if index >= 0
        list.Delete(index)
        StoreWrite("saved", list)
        return false
    end if
    list.Unshift(StoreCompact(item))
    max = CfgLimits().saved
    while list.Count() > max
        list.Pop()
    end while
    StoreWrite("saved", list)
    return true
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
    index = StoreIndexOf(list, item.id)
    if index >= 0 then list.Delete(index)
    list.Unshift(StoreCompact(item))
    max = CfgLimits().history
    while list.Count() > max
        list.Pop()
    end while
    StoreWrite("history", list)
end sub

sub StoreClearAll()
    section = CreateObject("roRegistrySection", "ytclean")
    for each key in ["saved", "subs", "history"]
        section.Delete(key)
    end for
    section.Flush()
end sub
