using System.Net.WebSockets;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Net.Http.Headers;

internal static class Program
{
    private static string _token = "", _channelId = "", _command = "!hablar", _codCommand = "!cod", _inbox = "", _log = "", _uploads = "";
    private static readonly HttpClient Http = new();
    private static int _maxLength = 120, _codMaxLength = 120;
    private static long? _sequence;
    private static readonly CancellationTokenSource Stop = new();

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
            _uploads = Path.GetFullPath(opts["uploads"]);
            Directory.CreateDirectory(Path.GetDirectoryName(_inbox)!);
            Directory.CreateDirectory(Path.GetDirectoryName(_log)!);
            Directory.CreateDirectory(Path.GetDirectoryName(_uploads)!);

            if (string.IsNullOrWhiteSpace(_token) || !ulong.TryParse(_channelId, out _))
                throw new InvalidOperationException("Falta el token o la ID del canal no es valida.");

            Log("GTA Control iniciado. Conectando con Discord Gateway...");
            _ = Task.Run(() => UploadQueueLoop(Stop.Token));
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

        foreach (var k in new[] { "config", "inbox", "log", "uploads" })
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

    private static async Task UploadQueueLoop(CancellationToken ct)
    {
        while (!ct.IsCancellationRequested)
        {
            try
            {
                if (File.Exists(_uploads))
                {
                    string processing = _uploads + ".processing";
                    try { File.Move(_uploads, processing, true); }
                    catch (IOException) { processing = ""; }
                    if (processing.Length > 0 && File.Exists(processing))
                    {
                        var lines = await File.ReadAllLinesAsync(processing, ct);
                        foreach (string raw in lines)
                        {
                            string path = raw.Trim().Trim('"');
                            if (path.Length == 0) continue;
                            if (!File.Exists(path))
                            {
                                Log("Captura no encontrada: " + path);
                                continue;
                            }
                            bool sent = await UploadImage(path, ct);
                            if (sent)
                            {
                                try { File.Delete(path); Log("Captura enviada y archivo temporal eliminado: " + Path.GetFileName(path)); }
                                catch (Exception ex) { Log("La captura se envio, pero no se pudo borrar: " + ex.Message); }
                            }
                            else
                            {
                                // Reencolar si Discord no acepto la imagen; no perderla.
                                await File.AppendAllTextAsync(_uploads, path + Environment.NewLine, new UTF8Encoding(false), ct);
                            }
                        }
                        try { File.Delete(processing); } catch { }
                    }
                }
            }
            catch (OperationCanceledException) when (ct.IsCancellationRequested) { break; }
            catch (Exception ex) { Log("Error procesando cola de capturas: " + ex.Message); }
            try { await Task.Delay(1500, ct); }
            catch (OperationCanceledException) { break; }
        }
    }

    private static async Task<bool> UploadImage(string path, CancellationToken ct)
    {
        try
        {
            using var form = new MultipartFormDataContent();
            using var file = File.OpenRead(path);
            using var stream = new StreamContent(file);
            stream.Headers.ContentType = new MediaTypeHeaderValue("image/png");
            form.Add(stream, "files[0]", Path.GetFileName(path));
            form.Add(new StringContent(JsonSerializer.Serialize(new { content = "Captura automatica de SA-MP" }), Encoding.UTF8, "application/json"), "payload_json");
            using var request = new HttpRequestMessage(HttpMethod.Post,
                $"https://discord.com/api/v10/channels/{_channelId}/messages")
            {
                Content = form
            };
            request.Headers.Authorization = new AuthenticationHeaderValue("Bot", _token);
            using var response = await Http.SendAsync(request, ct);
            if (response.IsSuccessStatusCode) return true;
            string body = await response.Content.ReadAsStringAsync(ct);
            Log($"Discord rechazo la captura ({(int)response.StatusCode}): {body}");
            return false;
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            Log("No se pudo subir la captura: " + ex.Message);
            return false;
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
