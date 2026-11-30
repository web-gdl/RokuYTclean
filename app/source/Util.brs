' Utilidades comunes: lectura tolerante de JSON, textos y fechas.

function UIsStr(value as dynamic) as boolean
    if value = invalid then return false
    return GetInterface(value, "ifString") <> invalid
end function

' true solo si el valor es el booleano true (admite invalid y otros tipos).
function UTrue(value as dynamic) as boolean
    if value = invalid then return false
    if GetInterface(value, "ifBoolean") = invalid then return false
    return value
end function

function UIsBool(value as dynamic) as boolean
    if value = invalid then return false
    return GetInterface(value, "ifBoolean") <> invalid
end function

function UIsAA(value as dynamic) as boolean
    return type(value) = "roAssociativeArray"
end function

function UIsArray(value as dynamic) as boolean
    return type(value) = "roArray"
end function

' Texto de cualquier valor simple; "" si no lo es.
function UStr(value as dynamic) as string
    if value = invalid then return ""
    if UIsStr(value) then return value
    if GetInterface(value, "ifToStr") <> invalid then return value.ToStr()
    return ""
end function

function UInt(value as dynamic) as integer
    if value = invalid then return 0
    if UIsStr(value) then return value.ToInt()
    if GetInterface(value, "ifInt") <> invalid then return value
    if GetInterface(value, "ifFloat") <> invalid or GetInterface(value, "ifDouble") <> invalid then return Int(value)
    if GetInterface(value, "ifLongInt") <> invalid then return value
    return 0
end function

' Recorre un JSON por una ruta de claves (todas como texto; "0" indexa una lista).
' Devuelve invalid si falta cualquier paso.
function UDig(node as dynamic, path as object) as dynamic
    cur = node
    for each key in path
        if UIsAA(cur)
            cur = cur[key]
        else if UIsArray(cur)
            index = key.ToInt()
            if index < 0 or index >= cur.Count() then return invalid
            cur = cur[index]
        else
            return invalid
        end if
        if cur = invalid then return invalid
    end for
    return cur
end function

' Primer valor con esa clave en cualquier nivel (o invalid).
function UFind(node as dynamic, key as string) as dynamic
    if UIsAA(node)
        if node.DoesExist(key) then return node[key]
        for each name in node
            child = node[name]
            if UIsAA(child) or UIsArray(child)
                found = UFind(child, key)
                if found <> invalid then return found
            end if
        end for
    else if UIsArray(node)
        for each child in node
            if UIsAA(child) or UIsArray(child)
                found = UFind(child, key)
                if found <> invalid then return found
            end if
        end for
    end if
    return invalid
end function

function UXmlEscape(text as string) as string
    out = text.Replace("&", "&amp;")
    out = out.Replace("<", "&lt;")
    out = out.Replace(">", "&gt;")
    out = out.Replace(Chr(34), "&quot;")
    return out
end function

function UXmlUnescape(text as string) as string
    out = text.Replace("&lt;", "<")
    out = out.Replace("&gt;", ">")
    out = out.Replace("&quot;", Chr(34))
    out = out.Replace("&#39;", "'")
    out = out.Replace("&apos;", "'")
    out = out.Replace("&amp;", "&")
    return out
end function

function UTruncate(text as string, max as integer) as string
    if text.Len() <= max then return text
    return text.Left(max - 1) + "..."
end function

' "hace 3 días" a partir de una fecha ISO 8601 (la de los RSS de YouTube).
function UAgo(iso as string, nowSeconds as integer) as string
    date = CreateObject("roDateTime")
    date.FromISO8601String(iso)
    diff = nowSeconds - date.AsSeconds()
    if diff < 0 then diff = 0
    return UAgoText(diff)
end function

function UAgoText(seconds as integer) as string
    if seconds < 3600 then return UPlural(Int(seconds / 60), "minuto", "minutos")
    if seconds < 86400 then return UPlural(Int(seconds / 3600), "hora", "horas")
    if seconds < 7 * 86400 then return UPlural(Int(seconds / 86400), "día", "días")
    if seconds < 30 * 86400 then return UPlural(Int(seconds / (7 * 86400)), "semana", "semanas")
    if seconds < 365 * 86400 then return UPlural(Int(seconds / (30 * 86400)), "mes", "meses")
    return UPlural(Int(seconds / (365 * 86400)), "año", "años")
end function

function UPlural(count as integer, one as string, many as string) as string
    if count <= 1 then return "hace 1 " + one
    return "hace " + count.ToStr() + " " + many
end function

' Une las partes no vacías con " · ".
function UJoin(parts as object) as string
    out = ""
    for each part in parts
        if part <> invalid and part <> ""
            if out <> "" then out = out + " · "
            out = out + part
        end if
    end for
    return out
end function

' ID de vídeo si el texto es un enlace de YouTube o un ID suelto; si no, invalid.
function UVideoIdFromInput(text as string) as dynamic
    value = text.Trim()
    patterns = [
        "[?&]v=([A-Za-z0-9_-]{11})"
        "youtu\.be/([A-Za-z0-9_-]{11})"
        "/(?:shorts|embed|live|v)/([A-Za-z0-9_-]{11})"
    ]
    for each pattern in patterns
        match = CreateObject("roRegex", pattern, "").Match(value)
        if match.Count() > 1 then return match[1]
    end for
    ' Un ID suelto: 11 caracteres válidos con algún dígito, guion o mayúscula
    ' intercalada (para no confundirlo con una palabra de 11 letras).
    if CreateObject("roRegex", "^[A-Za-z0-9_-]{11}$", "").IsMatch(value)
        if CreateObject("roRegex", "[0-9_-]|[a-z][A-Z]", "").IsMatch(value) then return value
    end if
    return invalid
end function

function UThumb(videoId as string) as string
    return "https://i.ytimg.com/vi/" + videoId + "/mqdefault.jpg"
end function

' 332 -> "5:32"; 3723 -> "1:02:03".
function UClock(seconds as integer) as string
    if seconds < 0 then seconds = 0
    hours = Int(seconds / 3600)
    minutes = Int((seconds - hours * 3600) / 60)
    rest = seconds - hours * 3600 - minutes * 60
    tail = rest.ToStr()
    if rest < 10 then tail = "0" + tail
    if hours > 0
        middle = minutes.ToStr()
        if minutes < 10 then middle = "0" + middle
        return hours.ToStr() + ":" + middle + ":" + tail
    end if
    return minutes.ToStr() + ":" + tail
end function

function UIsNumber(value as dynamic) as boolean
    if value = invalid then return false
    return GetInterface(value, "ifInt") <> invalid or GetInterface(value, "ifFloat") <> invalid or GetInterface(value, "ifDouble") <> invalid or GetInterface(value, "ifLongInt") <> invalid
end function

' true si se pueden comparar con "=" sin error: los dos textos, los dos números o los dos booleanos.
function USameKind(a as dynamic, b as dynamic) as boolean
    if a = invalid or b = invalid then return false
    if UIsStr(a) and UIsStr(b) then return true
    if UIsNumber(a) and UIsNumber(b) then return true
    if GetInterface(a, "ifBoolean") <> invalid and GetInterface(b, "ifBoolean") <> invalid then return true
    return false
end function

' Base64 estándar de una lista de bytes (enteros 0-255).
function UBase64(bytes as object) as string
    alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    out = ""
    count = bytes.Count()
    i = 0
    while i < count
        b0 = bytes[i]
        b1 = 0
        b2 = 0
        if i + 1 < count then b1 = bytes[i + 1]
        if i + 2 < count then b2 = bytes[i + 2]
        out = out + alphabet.Mid(b0 >> 2, 1)
        out = out + alphabet.Mid(((b0 and 3) << 4) or (b1 >> 4), 1)
        if i + 1 < count
            out = out + alphabet.Mid(((b1 and 15) << 2) or (b2 >> 6), 1)
        else
            out = out + "="
        end if
        if i + 2 < count
            out = out + alphabet.Mid(b2 and 63, 1)
        else
            out = out + "="
        end if
        i = i + 3
    end while
    return out
end function
