sub init()
    m.top.functionName = "serve"
end sub

sub serve()
    port = CreateObject("roMessagePort")
    listener = invalid
    chosen = 0
    for candidate = 8087 to 8096
        socket = CreateObject("roStreamSocket")
        address = CreateObject("roSocketAddress")
        address.SetAddress("127.0.0.1:" + candidate.ToStr())
        socket.SetAddress(address)
        socket.SetMessagePort(port)
        socket.NotifyReadable(true)
        socket.Listen(4)
        if socket.eOK()
            listener = socket
            chosen = candidate
            exit for
        end if
        socket.Close()
    end for
    if listener = invalid then return
    m.top.port = chosen

    connections = {}
    crlf = Chr(13) + Chr(10)
    while true
        msg = wait(0, port)
        if type(msg) = "roSocketEvent"
            id = msg.GetSocketID()
            if id = listener.GetID()
                if listener.IsReadable()
                    connection = listener.Accept()
                    if connection <> invalid
                        connection.SetMessagePort(port)
                        connection.NotifyReadable(true)
                        connections[connection.GetID().ToStr()] = { socket: connection, text: "" }
                    end if
                end if
            else
                key = id.ToStr()
                entry = connections[key]
                if entry <> invalid
                    buffer = CreateObject("roByteArray")
                    buffer[2047] = 0
                    received = entry.socket.Receive(buffer, 0, 2048)
                    finished = received <= 0
                    if received > 0
                        chunk = CreateObject("roByteArray")
                        for i = 0 to received - 1
                            chunk.Push(buffer[i])
                        end for
                        entry.text = entry.text + chunk.ToAsciiString()
                        if entry.text.Instr(crlf + crlf) >= 0
                            ServeManifest(entry.socket, entry.text)
                            finished = true
                        else if entry.text.Len() > 8192
                            finished = true
                        end if
                    end if
                    if finished
                        entry.socket.Close()
                        connections.Delete(key)
                    end if
                end if
            end if
        end if
    end while
end sub

sub ServeManifest(socket as object, requestText as string)
    crlf = Chr(13) + Chr(10)
    manifest = m.top.manifest
    body = CreateObject("roByteArray")
    status = "200 OK"
    isHead = requestText.Left(5) = "HEAD "
    if manifest = "" or (requestText.Left(4) <> "GET " and not isHead)
        status = "404 Not Found"
    else
        body.FromAsciiString(manifest)
    end if
    head = "HTTP/1.1 " + status + crlf
    head = head + "Content-Type: application/dash+xml" + crlf
    head = head + "Content-Length: " + body.Count().ToStr() + crlf
    head = head + "Cache-Control: no-store" + crlf
    head = head + "Connection: close" + crlf + crlf
    packet = CreateObject("roByteArray")
    packet.FromAsciiString(head)
    ' A HEAD se responde con las cabeceras (y la longitud real), sin cuerpo.
    if not isHead then packet.Append(body)
    sent = 0
    attempts = 0
    while sent < packet.Count() and attempts < 200
        count = socket.Send(packet, sent, packet.Count() - sent)
        if count > 0
            sent = sent + count
        else
            sleep(10)
        end if
        attempts = attempts + 1
    end while
end sub
