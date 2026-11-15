' YT Clean para Roku: arranque de la app y enlaces directos (ECP).
'
' Enlace directo: POST http://IP-DE-LA-ROKU:8060/launch/dev?contentId=ID_DEL_VIDEO
' abre la app y reproduce ese vídeo. Con la app ya abierta, /input?contentId=ID.

sub Main(args as dynamic)
    screen = CreateObject("roSGScreen")
    port = CreateObject("roMessagePort")
    screen.SetMessagePort(port)

    input = CreateObject("roInput")
    input.SetMessagePort(port)

    scene = screen.CreateScene("MainScene")
    screen.Show()
    scene.signalBeacon("AppLaunchComplete")

    MainDeepLink(scene, args)

    while true
        msg = wait(0, port)
        kind = type(msg)
        if kind = "roSGScreenEvent"
            if msg.IsScreenClosed() then return
        else if kind = "roInputEvent"
            if msg.IsInput() then MainDeepLink(scene, msg.GetInfo())
        end if
    end while
end sub

sub MainDeepLink(scene as object, args as dynamic)
    if type(args) <> "roAssociativeArray" then return
    contentId = args["contentId"]
    if contentId = invalid then contentId = args["contentid"]
    if contentId = invalid then return
    text = contentId.ToStr().Trim()
    if text = "" then return
    scene.deeplink = { id: text }
end sub
