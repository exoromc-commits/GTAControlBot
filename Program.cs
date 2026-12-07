using System.Net.WebSockets;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;

internal static class Program
{
    private static string _token = "", _channelId = "", _command = "!hablar", _codCommand = "!cod", _inbox = "", _log = "", _messages = "", _uploads = "";
    private static int _maxLength = 120, _codMaxLength = 120;
    private static long? _sequence;
    private static readonly CancellationTokenSource Stop = new();
    private static readonly HttpClient Http = new();

    private static async Task<int> Main(string[] args)
    {
        try
        {
            var opts = ParseArgs(args);
            var config = ReadIni(opts["config"]);
            _token = Get(config, "Token");
            _channelId = Get(config, "ChannelID");
            _command = NormalizeCommand(Get(config, "Command", "!hablar"), "!hablar");
            _codCommand = NormalizeCommand(Get(config, "CodCommand", "!cod"), "!cod");
            if (string.Equals(_command, _codCommand, StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("El comando de chat y el comando directo deben ser distintos.");

            int.TryParse(Get(config, "MaxLength", "120"), out _maxLength);
            _maxLength = Math.Clamp(_maxLength <= 0 ? 120 : _maxLength, 1, 500);
            int.TryParse(Get(config, "CodMaxLength", "120"), out _codMaxLength);
            _codMaxLength = Math.Clamp(_codMaxLength <= 0 ? 120 : _codMaxLength, 1, 500);
            _inbox = Path.GetFullPath(opts["inbox"]);
            _log = Path.GetFullPath(opts["log"]);
            _messages = Path.GetFullPath(opts["messages"]);
            _uploads = Path.GetFullPath(opts["uploads"]);
            Directory.CreateDirectory(Path.GetDirectoryName(_inbox)!);
            Directory.CreateDirectory(Path.GetDirectoryName(_log)!);
            Directory.CreateDirectory(Path.GetDirectoryName(_messages)!);
            Directory.CreateDirectory(Path.GetDirectoryName(_uploads)!);

            if (string.IsNullOrWhiteSpace(_token) || !ulong.TryParse(_channelId, out _))
                throw new InvalidOperationException("Falta el token o la ID del canal no es valida.");

            Http.DefaultRequestHeaders.Authorization = new System.Net.Http.Headers.AuthenticationHeaderValue("Bot", _token);
            Log("GTA Control iniciado. Conectando con Discord Gateway...");
            _ = ProcessOutgoingMessagesLoop();
            _ = ProcessUploadsLoop();
            await RunReconnectLoop();
            return 0;
        }
        catch (Exception ex)
        {
            Log("ERROR: " + ex);
            return 1;
        }
    }

    private static Dictionary<string, string> ParseArgs(string[] a)
    {
        var d = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        for (int i = 0; i < a.Length - 1; i++)
            if (a[i].StartsWith("--")) d[a[i][2..]] = a[++i];

        foreach (var k in new[] { "config", "inbox", "log", "messages", "uploads" })
            if (!d.ContainsKey(k)) throw new ArgumentException("Falta argumento --" + k);
        return d;
    }

    private static Dictionary<string, string> ReadIni(string path)
    {
        var d = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        bool inBot = false;
        foreach (var raw in File.ReadAllLines(path))
        {
            var s = raw.Trim();
            if (s.StartsWith("[") && s.EndsWith("]"))
            {
                inBot = s.Equals("[Bot]", StringComparison.OrdinalIgnoreCase);
                continue;
            }
            if (!inBot || s.Length == 0 || s.StartsWith(";") || s.StartsWith("#")) continue;
            int p = s.IndexOf('=');
            if (p > 0) d[s[..p].Trim()] = s[(p + 1)..].Trim();
        }
        return d;
    }

    private static string Get(Dictionary<string, string> d, string k, string fallback = "")
        => d.TryGetValue(k, out var v) ? v : fallback;

    private static string NormalizeCommand(string value, string fallback)
    {
        value = (value ?? "").Trim();
        if (value.Length == 0 || value.Any(char.IsWhiteSpace)) return fallback;
        return value;
    }

    private static async Task RunReconnectLoop()
    {
        while (!Stop.IsCancellationRequested)
        {
            try { await ConnectOnce(); }
            catch (Exception ex) { Log("Conexion interrumpida: " + ex.Message); }
            if (!Stop.IsCancellationRequested)
            {
                Log("Reintentando conexion en 5 segundos...");
                await Task.Delay(5000);
            }
        }
    }

    private static async Task ConnectOnce()
    {
        using var ws = new ClientWebSocket();
        ws.Options.KeepAliveInterval = TimeSpan.FromSeconds(20);
        await ws.ConnectAsync(new Uri("wss://gateway.discord.gg/?v=10&encoding=json"), Stop.Token);
        Log("Socket conectado; esperando HELLO...");

        using var heartbeatCts = new CancellationTokenSource();
        Task? heartbeat = null;
        var buffer = new byte[64 * 1024];

        try
        {
            while (ws.State == WebSocketState.Open && !Stop.IsCancellationRequested)
            {
                using var ms = new MemoryStream();
                WebSocketReceiveResult result;
                do
                {
                    result = await ws.ReceiveAsync(new ArraySegment<byte>(buffer), Stop.Token);
                    if (result.MessageType == WebSocketMessageType.Close) return;
                    ms.Write(buffer, 0, result.Count);
                } while (!result.EndOfMessage);

                using var doc = JsonDocument.Parse(ms.ToArray());
                var root = doc.RootElement;
                int op = root.GetProperty("op").GetInt32();

                if (root.TryGetProperty("s", out var seq) && seq.ValueKind == JsonValueKind.Number)
                    _sequence = seq.GetInt64();

                if (op == 10)
                {
                    int interval = root.GetProperty("d").GetProperty("heartbeat_interval").GetInt32();
                    await SendIdentify(ws);
                    heartbeat = Heartbeat(ws, interval, heartbeatCts.Token);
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

    // Consume la cola creada por AutoHotkey y publica cada texto en el canal configurado.
    private static async Task ProcessOutgoingMessagesLoop()
    {
        while (!Stop.IsCancellationRequested)
        {
            try
            {
                if (File.Exists(_messages))
                {
                    var lines = await File.ReadAllLinesAsync(_messages, Stop.Token);
                    var firstIndex = Array.FindIndex(lines, x => !string.IsNullOrWhiteSpace(x));
                    if (firstIndex >= 0)
                    {
                        string message = lines[firstIndex].Trim();
                        if (message.Length > 2000) message = message[..2000];
                        using var body = new StringContent(JsonSerializer.Serialize(new { content = message }), Encoding.UTF8, "application/json");
                        using var response = await Http.PostAsync($"https://discord.com/api/v10/channels/{_channelId}/messages", body, Stop.Token);
                        if (response.IsSuccessStatusCode)
                        {
                            var remaining = lines.Where((_, i) => i != firstIndex).ToArray();
                            string temp = _messages + ".tmp";
                            await File.WriteAllLinesAsync(temp, remaining, new UTF8Encoding(false), Stop.Token);
                            File.Move(temp, _messages, true);
                            Log("Mensaje automatico publicado en Discord: " + message);
                        }
                        else
                        {
                            string details = await response.Content.ReadAsStringAsync(Stop.Token);
                            Log($"No se pudo publicar mensaje automatico ({(int)response.StatusCode}): {details}");
                            await Task.Delay(5000, Stop.Token);
                        }
                    }
                }
            }
            catch (OperationCanceledException) { break; }
            catch (Exception ex) { Log("Error en cola de mensajes: " + ex.Message); }
            await Task.Delay(500, Stop.Token);
        }
    }

    // Sube el PNG recortado a Discord y SOLO lo borra cuando la API confirma el envio.
    private static async Task ProcessUploadsLoop()
    {
        while (!Stop.IsCancellationRequested)
        {
            try
            {
                if (File.Exists(_uploads))
                {
                    string[] lines = await File.ReadAllLinesAsync(_uploads, Stop.Token);
                    int firstIndex = Array.FindIndex(lines, x => !string.IsNullOrWhiteSpace(x));
                    if (firstIndex >= 0)
                    {
                        string filePath = lines[firstIndex].Trim().Trim('"');
                        if (!File.Exists(filePath))
                        {
                            // Si el archivo ya no existe, quitar la entrada obsoleta de la cola.
                            await RewriteQueueWithoutFirst(_uploads, lines, firstIndex);
                            Log("Archivo de captura inexistente; se retiro de la cola: " + filePath);
                        }
                        else
                        {
                            using var form = new MultipartFormDataContent();
                            using var fileStream = new FileStream(filePath, FileMode.Open, FileAccess.Read, FileShare.Read);
                            using var fileContent = new StreamContent(fileStream);
                            fileContent.Headers.ContentType = new System.Net.Http.Headers.MediaTypeHeaderValue("image/png");
                            form.Add(fileContent, "files[0]", Path.GetFileName(filePath));
                            form.Add(new StringContent(JsonSerializer.Serialize(new { content = "", attachments = new[] { new { id = 0, filename = Path.GetFileName(filePath) } } })), "payload_json");
                            using var response = await Http.PostAsync($"https://discord.com/api/v10/channels/{_channelId}/messages", form, Stop.Token);
                            if (response.IsSuccessStatusCode)
                            {
                                // Cerrar primero el stream para permitir borrar el archivo en Windows.
                                fileStream.Dispose();
                                File.Delete(filePath);
                                await RewriteQueueWithoutFirst(_uploads, lines, firstIndex);
                                Log("Captura enviada correctamente a Discord y archivo temporal eliminado: " + filePath);
                            }
                            else
                            {
                                string details = await response.Content.ReadAsStringAsync(Stop.Token);
                                Log($"No se pudo subir captura ({(int)response.StatusCode}): {details}. Se conservara el archivo para reintentar.");
                                await Task.Delay(5000, Stop.Token);
                            }
                        }
                    }
                }
            }
            catch (OperationCanceledException) { break; }
            catch (Exception ex) { Log("Error en cola de capturas: " + ex.Message); }
            await Task.Delay(500, Stop.Token);
        }
    }

    private static async Task RewriteQueueWithoutFirst(string queuePath, string[] lines, int firstIndex)
    {
        var remaining = lines.Where((_, i) => i != firstIndex).ToArray();
        string temp = queuePath + ".tmp";
        await File.WriteAllLinesAsync(temp, remaining, new UTF8Encoding(false), Stop.Token);
        File.Move(temp, queuePath, true);
    }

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

        var directMatch = Regex.Match(content,
            "^" + Regex.Escape(_codCommand) + @"\s+(.+)$",
            RegexOptions.IgnoreCase | RegexOptions.Singleline);
        if (directMatch.Success)
        {
            string directText = CleanMessageText(directMatch.Groups[1].Value);
            if (directText.Length == 0) return;
            if (directText.Length > _codMaxLength) directText = directText[.._codMaxLength].TrimEnd();
            if (directText.Length == 0) return;
            WriteInboxCommand(_codCommand + " " + directText, "Comando directo recibido y enviado a HKB: " + directText);
            return;
        }

        var chatMatch = Regex.Match(content,
            "^" + Regex.Escape(_command) + @"\s+(.+)$",
            RegexOptions.IgnoreCase | RegexOptions.Singleline);
        if (!chatMatch.Success) return;

        string text = CleanMessageText(chatMatch.Groups[1].Value);
        if (text.Length == 0) return;
        if (text.Length > _maxLength) text = text[.._maxLength].TrimEnd();
        if (text.Length == 0) return;
        WriteInboxCommand(_command + " " + text, "Comando de chat recibido y enviado a HKB: " + text);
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
        catch (Exception ex) { Log("No se pudo escribir la cola: " + ex.Message); }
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
