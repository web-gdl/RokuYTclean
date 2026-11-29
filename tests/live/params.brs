' Imprime, en JSON, los parámetros de búsqueda que genera la app para cada caso
' de la prueba de contrato (tests/live/contrato.mjs). Así la prueba real usa
' exactamente el código de app/source/Search.brs.
sub main()
    cases = {
        "base": {}
        "sort_date": { sort: 2 }
        "sort_views": { sort: 3 }
        "date_hour": { date: 1 }
        "date_today": { date: 2 }
        "date_week": { date: 3 }
        "date_month": { date: 4 }
        "date_year": { date: 5 }
        "dur_short": { dur: 1 }
        "dur_medium": { dur: 3 }
        "dur_long": { dur: 2 }
        "live": { type: "live" }
        "channel": { type: "channel" }
        "playlist": { type: "playlist" }
        "combo": { sort: 2, date: 4, dur: 3 }
    }
    out = {}
    for each name in cases
        out[name] = SearchParams(cases[name])
    end for
    print "PARAMS " + FormatJson(out)
end sub
