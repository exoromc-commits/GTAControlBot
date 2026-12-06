                }
                else if (op == 1) await SendHeartbeat(ws);
                else if (op == 7 || op == 9)
                {
                    Log("Discord solicito reconexion/invalid session.");
                    return;
                }
                else if (op == 0)
                {
                    string evt = root.GetProperty("t").GetString() ?? "";
                    if (evt == "READY") Log("CONECTADO como GTA Control. Escuchando canal " + _channelId);
                    if (evt == "MESSAGE_CREATE") ProcessMessage(root.GetProperty("d"));
                }
            }
        }
        finally
        {
            heartbeatCts.Cancel();
            if (heartbeat != null)
            {
                try { await heartbeat; }
                catch (OperationCanceledException) { }
                catch { }
            }
        }
    }

    private static async Task SendIdentify(ClientWebSocket ws)
    {
        // GUILDS (1) + GUILD_MESSAGES (512) + MESSAGE_CONTENT (32768)
        var payload = JsonSerializer.Serialize(new
        {
            op = 2,
            d = new
            {
                token = _token,
                intents = 33281,
                properties = new { os = "windows", browser = "GTAControl", device = "GTAControl" }
            }
        });
        await Send(ws, payload);
        Log("IDENTIFY enviado; esperando READY.");
    }

    private static async Task Heartbeat(ClientWebSocket ws, int interval, CancellationToken ct)
    {
        while (!ct.IsCancellationRequested && ws.State == WebSocketState.Open)
        {
            await Task.Delay(interval, ct);
            if (!ct.IsCancellationRequested) await SendHeartbeat(ws);
        }
    }

    private static Task SendHeartbeat(ClientWebSocket ws)
        => Send(ws, JsonSerializer.Serialize(new { op = 1, d = _sequence }));

    private static Task Send(ClientWebSocket ws, string s)
        => ws.SendAsync(new ArraySegment<byte>(Encoding.UTF8.GetBytes(s)), WebSocketMessageType.Text, true, Stop.Token);

    private static void ProcessMessage(JsonElement d)
    {
        string channel = d.TryGetProperty("channel_id", out var ch) ? ch.GetString() ?? "" : "";
        if (channel != _channelId) return;

        if (d.TryGetProperty("author", out var author) &&
            author.TryGetProperty("bot", out var bot) && bot.ValueKind == JsonValueKind.True)
            return;

        string content = d.TryGetProperty("content", out var c) ? c.GetString() ?? "" : "";
        content = content.Trim();
        if (content.Length == 0) return;

        // !cod acepta solamente numeros y se envia al AHK sin abrir el chat del juego.
        var codeMatch = Regex.Match(content, @"^!cod\s+([0-9]+)$", RegexOptions.IgnoreCase);
        if (codeMatch.Success)
        {
            string code = codeMatch.Groups[1].Value;
            if (code.Length > _maxLength)
            {
                Log("Comando !cod ignorado: supera la longitud maxima.");
                return;
            }
            WriteInboxCommand("!cod " + code, "Codigo recibido y enviado a HKB: " + code);
            return;
        }

        // Comando de chat configurable, normalmente !hablar.
        var m = Regex.Match(content, "^" + Regex.Escape(_command) + @"\s+(.+)$",
            RegexOptions.IgnoreCase | RegexOptions.Singleline);
        if (!m.Success) return;

        string text = Regex.Replace(m.Groups[1].Value, @"[\r\n\t]+", " ");
        text = Regex.Replace(text, @"\s{2,}", " ").Trim();
        text = new string(text.Where(ch => !char.IsControl(ch)).ToArray());
        if (text.Length > _maxLength) text = text[.._maxLength].Trim();
        if (text.Length == 0) return;

        WriteInboxCommand(_command + " " + text, "Comando recibido y enviado a HKB: " + text);
    }

    private static void WriteInboxCommand(string command, string logMessage)
    {
        try
        {
            File.AppendAllText(_inbox, command + Environment.NewLine, new UTF8Encoding(false));
            Log(logMessage);
        }
        catch (Exception ex)
        {
            Log("No se pudo escribir la cola: " + ex.Message);
        }
    }

    private static void Log(string message)
    {
        try
        {
            File.AppendAllText(_log,
                $"{DateTime.Now:yyyy-MM-dd HH:mm:ss} | {message}{Environment.NewLine}",
                Encoding.UTF8);
        }
        catch { }
    }
}
