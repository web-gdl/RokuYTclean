' Manifiesto DASH generado en la propia Roku a partir de los formatos separados
' de vídeo y audio de YouTube (lo mismo que hace la app Android con ExoPlayer).
' Solo H.264 + AAC en MP4, que es lo que cualquier Roku decodifica.

function DashRange(range as dynamic) as string
    if not UIsAA(range) then return ""
    first = UStr(range["start"])
    last = UStr(range["end"])
    if first = "" or last = "" then return ""
    return first + "-" + last
end function

function DashCodecs(mime as string) as string
    match = CreateObject("roRegex", "codecs=" + Chr(34) + "([^" + Chr(34) + "]+)" + Chr(34), "").Match(mime)
    if match.Count() > 1 then return match[1]
    return ""
end function

' Devuelve { xml, urls }: el manifiesto y las direcciones que usa (audio y mejor
' vídeo) para poder comprobarlas. xml = "" si no hay formatos utilizables.
function DashBuild(formats as dynamic, maxHeight as integer, durationSeconds as integer) as object
    none = { xml: "", urls: [] }
    if not UIsArray(formats) then return none
    videos = {}
    heights = []
    audio = invalid
    audioScore = -1
    lowest = invalid
    for each format in formats
        usable = false
        if UIsAA(format)
            if UIsStr(format["url"]) and DashRange(format["initRange"]) <> "" and DashRange(format["indexRange"]) <> "" then usable = true
        end if
        if usable
            mime = UStr(format["mimeType"])
            codecs = DashCodecs(mime)
            if mime.Left(9) = "video/mp4" and codecs.Left(4) = "avc1"
                height = UInt(format["height"])
                if lowest = invalid or height < UInt(lowest["height"]) then lowest = format
                if height > 0 and height <= maxHeight
                    key = height.ToStr()
                    current = videos[key]
                    ' Con dos opciones de la misma altura se prefiere la de 30 fps.
                    if current = invalid
                        videos[key] = format
                        heights.Push(height)
                    else if UInt(format["fps"]) <= 30 and UInt(current["fps"]) > 30
                        videos[key] = format
                    end if
                end if
            else if mime.Left(9) = "audio/mp4" and codecs.Left(4) = "mp4a" and not UTrue(format["isDrc"])
                ' Pista original (no doblada) y, dentro de ella, la de más calidad.
                score = UInt(format["bitrate"])
                track = format["audioTrack"]
                if UIsAA(track)
                    if not UTrue(track["audioIsDefault"]) then score = score - 10000000
                end if
                if audio = invalid or score > audioScore
                    audio = format
                    audioScore = score
                end if
            end if
        end if
    end for
    if heights.Count() = 0 and lowest <> invalid
        videos[UInt(lowest["height"]).ToStr()] = lowest
        heights.Push(UInt(lowest["height"]))
    end if
    if heights.Count() = 0 or audio = invalid then return none
    heights.Sort()

    duration = durationSeconds
    if duration <= 0 then duration = Int(UInt(audio["approxDurationMs"]) / 1000)
    if duration <= 0 then return none

    q = Chr(34)
    nl = Chr(10)
    xml = "<?xml version=" + q + "1.0" + q + " encoding=" + q + "UTF-8" + q + "?>" + nl
    xml = xml + "<MPD xmlns=" + q + "urn:mpeg:dash:schema:mpd:2011" + q
    xml = xml + " profiles=" + q + "urn:mpeg:dash:profile:isoff-on-demand:2011" + q
    xml = xml + " type=" + q + "static" + q
    xml = xml + " mediaPresentationDuration=" + q + "PT" + duration.ToStr() + "S" + q
    xml = xml + " minBufferTime=" + q + "PT1.5S" + q + ">" + nl
    xml = xml + "<Period>" + nl

    xml = xml + "<AdaptationSet id=" + q + "0" + q + " mimeType=" + q + "audio/mp4" + q
    xml = xml + " startWithSAP=" + q + "1" + q + " subsegmentAlignment=" + q + "true" + q + ">" + nl
    xml = xml + "<Representation id=" + q + UStr(audio["itag"]) + q
    xml = xml + " codecs=" + q + DashCodecs(UStr(audio["mimeType"])) + q
    xml = xml + " bandwidth=" + q + UInt(audio["bitrate"]).ToStr() + q
    rate = UStr(audio["audioSampleRate"])
    if rate <> "" then xml = xml + " audioSamplingRate=" + q + rate + q
    xml = xml + ">" + nl
    channels = UInt(audio["audioChannels"])
    if channels <= 0 then channels = 2
    xml = xml + "<AudioChannelConfiguration schemeIdUri=" + q + "urn:mpeg:dash:23003:3:audio_channel_configuration:2011" + q
    xml = xml + " value=" + q + channels.ToStr() + q + "/>" + nl
    xml = xml + DashSegments(audio) + "</Representation>" + nl + "</AdaptationSet>" + nl

    xml = xml + "<AdaptationSet id=" + q + "1" + q + " mimeType=" + q + "video/mp4" + q
    xml = xml + " startWithSAP=" + q + "1" + q + " subsegmentAlignment=" + q + "true" + q + ">" + nl
    for each height in heights
        video = videos[height.ToStr()]
        xml = xml + "<Representation id=" + q + UStr(video["itag"]) + q
        xml = xml + " codecs=" + q + DashCodecs(UStr(video["mimeType"])) + q
        xml = xml + " width=" + q + UInt(video["width"]).ToStr() + q
        xml = xml + " height=" + q + UInt(video["height"]).ToStr() + q
        fps = UInt(video["fps"])
        if fps > 0 then xml = xml + " frameRate=" + q + fps.ToStr() + q
        xml = xml + " bandwidth=" + q + UInt(video["bitrate"]).ToStr() + q + ">" + nl
        xml = xml + DashSegments(video) + "</Representation>" + nl
    end for
    xml = xml + "</AdaptationSet>" + nl + "</Period>" + nl + "</MPD>" + nl
    best = videos[heights[heights.Count() - 1].ToStr()]
    return { xml: xml, urls: [audio["url"], best["url"]] }
end function

function DashSegments(format as object) as string
    q = Chr(34)
    nl = Chr(10)
    out = "<BaseURL>" + UXmlEscape(format["url"]) + "</BaseURL>" + nl
    out = out + "<SegmentBase indexRange=" + q + DashRange(format["indexRange"]) + q + ">"
    out = out + "<Initialization range=" + q + DashRange(format["initRange"]) + q + "/></SegmentBase>" + nl
    return out
end function
