' Filtros de búsqueda de YouTube y parámetros de la petición.
'
' YouTube recibe los filtros en el campo "params" de /youtubei/v1/search: un
' mensaje protobuf pequeño en Base64. Estructura (la misma que usan yt-dlp y
' NewPipe):
'   1: orden          0 relevancia · 3 número de vistas
'                     (2 = fecha de subida: YouTube lo dejó de aplicar en 2025,
'                     como comprueba tests/live/contrato.mjs. «Más recientes»
'                     (valor 9, propio de la app) no se envía: la app ordena por
'                     fecha los resultados más relevantes; ver YtSearch)
'   2: filtros {
'        1: fecha     1 última hora · 2 hoy · 3 semana · 4 mes · 5 año
'        2: tipo      1 vídeo · 2 canal · 3 lista de reproducción
'        3: duración  1 menos de 4 min · 2 más de 20 min · 3 de 4 a 20 min
'        8: en directo (1)
'      }
' Todos los valores son menores que 128, así que cada varint ocupa un byte.

' Filtros por defecto: relevancia, cualquier fecha, solo vídeos, cualquier duración.
function SearchDefaultFilters() as object
    return { sort: 0, date: 0, type: "video", dur: 0 }
end function

' Opciones de cada filtro, en el orden en que se muestran: { value, label, short }.
' short es el texto del botón; label, el del diálogo.
function SearchFilterOptions(name as string) as object
    if name = "sort"
        return [
            { value: 0, label: "Relevancia", short: "Relevancia" }
            { value: 3, label: "Más vistos primero", short: "Más vistos" }
            { value: 9, label: "Más recientes primero", short: "Más recientes" }
        ]
    else if name = "date"
        return [
            { value: 0, label: "Cualquier fecha", short: "Cualquiera" }
            { value: 1, label: "Última hora", short: "Última hora" }
            { value: 2, label: "Hoy", short: "Hoy" }
            { value: 3, label: "Esta semana", short: "Esta semana" }
            { value: 4, label: "Este mes", short: "Este mes" }
            { value: 5, label: "Este año", short: "Este año" }
        ]
    else if name = "type"
        return [
            { value: "video", label: "Vídeos", short: "Vídeos" }
            { value: "live", label: "En directo", short: "En directo" }
            { value: "channel", label: "Canales", short: "Canales" }
            { value: "playlist", label: "Listas de reproducción", short: "Listas" }
        ]
    else if name = "dur"
        return [
            { value: 0, label: "Cualquier duración", short: "Cualquiera" }
            { value: 1, label: "Menos de 4 minutos", short: "< 4 min" }
            { value: 3, label: "De 4 a 20 minutos", short: "4-20 min" }
            { value: 2, label: "Más de 20 minutos", short: "> 20 min" }
        ]
    end if
    return []
end function

' Título de cada filtro en los botones.
function SearchFilterTitle(name as string) as string
    titles = { sort: "Ordenar", date: "Fecha", type: "Tipo", dur: "Duración" }
    if titles[name] <> invalid then return titles[name]
    return name
end function

' Copia de los filtros con valores válidos (lo desconocido vuelve al valor por defecto).
function SearchNormalizeFilters(filters as dynamic) as object
    out = SearchDefaultFilters()
    if not UIsAA(filters) then return out
    for each name in ["sort", "date", "type", "dur"]
        value = filters[name]
        for each option in SearchFilterOptions(name)
            ' Comparar un número con un texto es un error en BrightScript: antes, mismo tipo.
            if USameKind(value, option.value)
                if value = option.value then out[name] = option.value
            end if
        end for
    end for
    ' Canales y listas no admiten fecha, duración ni orden en YouTube.
    if out.type = "channel" or out.type = "playlist"
        out.date = 0
        out.dur = 0
        out.sort = 0
    end if
    return out
end function

' Texto del valor actual de un filtro.
function SearchFilterLabel(filters as object, name as string) as string
    value = SearchNormalizeFilters(filters)[name]
    for each option in SearchFilterOptions(name)
        if USameKind(value, option.value)
            if option.value = value then return option.label
        end if
    end for
    return ""
end function

' Texto del botón de un filtro: «Prioridad: Relevancia».
function SearchChipText(filters as object, name as string) as string
    value = SearchNormalizeFilters(filters)[name]
    for each option in SearchFilterOptions(name)
        if USameKind(value, option.value)
            if option.value = value then return SearchFilterTitle(name) + ": " + option.short
        end if
    end for
    return SearchFilterTitle(name)
end function

' true si se piden los más recientes primero (orden propio de la app, no de YouTube).
function SearchSortsByAge(filters as dynamic) as boolean
    return SearchNormalizeFilters(filters).sort = 9
end function

' true si el texto es un enlace o un ID de vídeo (no se manda a las sugerencias).
function SearchLooksLikeLink(text as string) as boolean
    lower = LCase(text)
    if lower.Instr("youtu") >= 0 or lower.Instr("http") >= 0 or lower.Instr("/") >= 0 then return true
    return UVideoIdFromInput(text) <> invalid
end function

' Ordena del más reciente al más antiguo; lo que no tiene fecha legible va al final.
function SearchSortByAge(items as object) as object
    known = []
    unknown = []
    for each item in items
        age = SearchAgeSeconds(item.when)
        if age >= 0
            item.agekey = age
            known.Push(item)
        else
            unknown.Push(item)
        end if
    end for
    known.SortBy("agekey")
    for each item in known
        item.Delete("agekey")
    end for
    known.Append(unknown)
    return known
end function

' false si el filtro no se aplica con el tipo elegido (canales y listas solo admiten el tipo).
function SearchFilterApplies(filters as object, name as string) as boolean
    if name = "type" then return true
    f = SearchNormalizeFilters(filters)
    return not (f.type = "channel" or f.type = "playlist")
end function

' true si el filtro está en su valor por defecto.
function SearchFilterIsDefault(filters as object, name as string) as boolean
    value = SearchNormalizeFilters(filters)[name]
    fallback = SearchDefaultFilters()[name]
    return USameKind(value, fallback) and value = fallback
end function

' Bytes del mensaje protobuf de los filtros.
function SearchParamBytes(filters as dynamic) as object
    f = SearchNormalizeFilters(filters)
    bytes = []
    if f.sort = 3 then bytes.Append([8, 3])
    inner = []
    if f.date > 0 then inner.Append([8, f.date])
    typeCode = 1
    if f.type = "channel" then typeCode = 2
    if f.type = "playlist" then typeCode = 3
    inner.Append([16, typeCode])
    if f.dur > 0 then inner.Append([24, f.dur])
    if f.type = "live" then inner.Append([64, 1])
    bytes.Append([18, inner.Count()])
    bytes.Append(inner)
    return bytes
end function

' Valor del campo "params" (Base64, con "=" escapado como en la web de YouTube).
function SearchParams(filters as dynamic) as string
    return UBase64(SearchParamBytes(filters)).Replace("=", "%3D")
end function

' Resumen corto de los filtros que no están por defecto ("" si ninguno).
function SearchFiltersSummary(filters as dynamic) as string
    f = SearchNormalizeFilters(filters)
    parts = []
    for each name in ["type", "sort", "date", "dur"]
        if not SearchFilterIsDefault(f, name) then parts.Push(SearchFilterLabel(f, name))
    end for
    return UJoin(parts)
end function

' --- Lista de la pantalla de búsqueda ---------------------------------------

' Filas que se muestran junto al teclado: { text, kind: "recent" | "suggest" }.
' Sin texto: las búsquedas recientes. Con texto: primero las recientes que
' empiezan por él (y después las que lo contienen), hasta 3, y luego las
' sugerencias de YouTube sin repetir. Como mucho `max` filas.
function SearchRows(recents as object, suggestions as object, text as string, max as integer) as object
    rows = []
    seen = {}
    query = LCase(text.Trim())
    if query = ""
        for each entry in recents
            if rows.Count() < max and not seen.DoesExist(LCase(entry))
                seen[LCase(entry)] = true
                rows.Push({ text: entry, kind: "recent" })
            end if
        end for
        return rows
    end if
    matches = []
    for each entry in recents
        if LCase(entry).Left(query.Len()) = query then matches.Push(entry)
    end for
    for each entry in recents
        lower = LCase(entry)
        if lower.Left(query.Len()) <> query and lower.Instr(query) >= 0 then matches.Push(entry)
    end for
    for each entry in matches
        if rows.Count() < 3 and rows.Count() < max and not seen.DoesExist(LCase(entry))
            seen[LCase(entry)] = true
            rows.Push({ text: entry, kind: "recent" })
        end if
    end for
    for each entry in suggestions
        if UIsStr(entry) and rows.Count() < max and not seen.DoesExist(LCase(entry))
            seen[LCase(entry)] = true
            rows.Push({ text: entry, kind: "suggest" })
        end if
    end for
    return rows
end function

' --- Fecha de los resultados ------------------------------------------------

' Antigüedad aproximada en segundos de un texto de YouTube como «hace 3 horas»,
' «Emitido hace 2 días» o «3 hours ago». -1 si no se reconoce.
function SearchAgeSeconds(text as dynamic) as integer
    if not UIsStr(text) or text = "" then return -1
    lower = LCase(text)
    units = [
        { words: ["segundo", "second"], secs: 1 }
        { words: ["minuto", "minute"], secs: 60 }
        { words: ["hora", "hour"], secs: 3600 }
        { words: ["día", "dia", "day"], secs: 86400 }
        { words: ["semana", "week"], secs: 604800 }
        { words: ["mes", "month"], secs: 2592000 }
        { words: ["año", "ano", "year"], secs: 31536000 }
    ]
    match = CreateObject("roRegex", "([0-9]+)\s*([^\s0-9]+)", "").Match(lower)
    if match.Count() < 3 then return -1
    amount = match[1].ToInt()
    word = match[2]
    for each unit in units
        for each name in unit.words
            if word.Left(name.Len()) = name then return amount * unit.secs
        end for
    end for
    return -1
end function

' true si el resultado está dentro del filtro de fecha elegido. YouTube cuela a
' veces vídeos de fuera del rango (sobre todo en «Última hora»). Lo que no tiene
' fecha legible (directos, otro idioma) se conserva.
function SearchKeepByDate(item as object, dateFilter as integer) as boolean
    if dateFilter <= 0 then return true
    limits = { "1": 3600, "2": 86400, "3": 604800, "4": 2678400, "5": 31622400 }
    limit = limits[dateFilter.ToStr()]
    if limit = invalid then return true
    age = SearchAgeSeconds(item.when)
    if age < 0 then return true
    return age <= limit
end function
