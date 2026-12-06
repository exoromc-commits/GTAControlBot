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

        // Comando directo configurable: acepta texto libre y no abre el chat del juego.
        var directMatch = Regex.Match(content,
            "^" + Regex.Escape(_codCommand) + @"\s+(.+)$",
            RegexOptions.IgnoreCase | RegexOptions.Singleline);
        if (directMatch.Success)
        {
            string directText = CleanMessageText(directMatch.Groups[1].Value);
            if (directText.Length == 0) return;
            if (directText.Length > _codMaxLength)
                directText = directText[.._codMaxLength].TrimEnd();
            if (directText.Length == 0) return;

            WriteInboxCommand(_codCommand + " " + directText,
                "Comando directo recibido y enviado a HKB: " + directText);
            return;
        }

        // Comando de chat configurable: conserva el comportamiento de !hablar.
        var chatMatch = Regex.Match(content,
            "^" + Regex.Escape(_command) + @"\s+(.+)$",
            RegexOptions.IgnoreCase | RegexOptions.Singleline);
        if (!chatMatch.Success) return;

        string text = CleanMessageText(chatMatch.Groups[1].Value);
        if (text.Length == 0) return;
        if (text.Length > _maxLength) text = text[.._maxLength].TrimEnd();
        if (text.Length == 0) return;

        WriteInboxCommand(_command + " " + text,
            "Comando de chat recibido y enviado a HKB: " + text);
    }

    private static string CleanMessageText(string value)
    {
        value = Regex.Replace(value ?? "", @"[\r\n\t]+", " ");
        value = Regex.Replace(value, @"\s{2,}", " ").Trim();
        return new string(value.Where(ch => !char.IsControl(ch)).ToArray()).Trim();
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
