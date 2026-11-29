' Identidades con las que la app habla con YouTube (API InnerTube).
'
' Si YouTube cambia y la búsqueda o la reproducción dejan de funcionar, casi
' siempre basta con actualizar estas versiones. La referencia es la tabla
' INNERTUBE_CLIENTS de yt-dlp (yt_dlp/extractor/youtube/_base.py).
' Valores tomados de yt-dlp el 14-nov-2026.

' Cliente para buscar y para listar los vídeos de un canal.
function CfgWebClient() as object
    return {
        name: "WEB"
        id: "1"
        version: "2.20260708.00.00"
        ua: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/147.0.0.0 Safari/537.36"
        extra: {}
    }
end function

' Clientes para pedir los flujos de vídeo, por orden de preferencia. Se usan
' los que entregan direcciones directas sin ejecutar el JavaScript del
' reproductor (una Roku no puede). Cada fuente se comprueba antes de
' reproducirla; si un cliente no da ninguna que funcione se prueba el siguiente.
function CfgPlayerClients() as object
    return [
        {
            name: "VISIONOS"
            id: "101"
            version: "1.02"
            ua: "Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15"
            extra: {
                "deviceMake": "Apple"
                "deviceModel": "RealityDevice17,1"
                "osName": "visionOS"
                "osVersion": "26.5.23O471"
            }
        }
        {
            name: "IOS"
            id: "5"
            version: "21.26.4"
            ua: "com.google.ios.youtube/21.26.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)"
            extra: {
                "deviceMake": "Apple"
                "deviceModel": "iPhone16,2"
                "osName": "iPhone"
                "osVersion": "18.3.2.22D82"
            }
        }
        {
            name: "ANDROID_VR"
            id: "28"
            version: "1.65.10"
            ua: "com.google.android.apps.youtube.vr.oculus/1.65.10 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip"
            extra: {
                "deviceMake": "Oculus"
                "deviceModel": "Quest 3"
                "androidSdkVersion": 32
                "osName": "Android"
                "osVersion": "12L"
            }
        }
        {
            name: "ANDROID"
            id: "3"
            version: "21.26.364"
            ua: "com.google.android.youtube/21.26.364 (Linux; U; Android 11) gzip"
            extra: {
                "androidSdkVersion": 30
                "osName": "Android"
                "osVersion": "11"
            }
        }
    ]
end function

' Categorías de SponsorBlock que se saltan (las mismas que en la app Android).
function CfgSponsorCategories() as object
    return ["sponsor", "selfpromo", "interaction", "music_offtopic"]
end function

function CfgSponsorLabel(category as string) as string
    labels = {
        sponsor: "patrocinio"
        selfpromo: "autopromoción"
        interaction: "recordatorio de suscripción"
        music_offtopic: "parte sin música"
    }
    if labels[category] <> invalid then return labels[category]
    return category
end function

' Límites de lo que se guarda. El registro de una app Roku admite 16 KB en total;
' `bytes` deja margen para lo que la Roku añade por cada clave.
function CfgLimits() as object
    return { saved: 40, subs: 40, history: 15, searches: 20, bytes: 15500 }
end function

function CfgVersion() as string
    return "0.1.1"
end function
