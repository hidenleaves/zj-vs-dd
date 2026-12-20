// Local-only Godot Web viewer for Windows. Compile with PowerShell Add-Type.
// Serves only exported game files. /ws is reserved for the same-origin game server.
using System;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;

public static class SixPeaksPreview {
    private static readonly Regex GameFile = new Regex(@"^(?:index\.html|index(?:\.[a-z-]+)*\.(?:js|png)|game-[0-9a-f]{20}\.js|[0-9a-f]{32}\.bin)$");
    private static readonly Semaphore Slots = new Semaphore(32, 32);

    private static void Serve(TcpClient client, string root, string host) {
        try {
            using (client)
            using (NetworkStream output = client.GetStream()) {
                output.ReadTimeout = output.WriteTimeout = 10000;
                var header = new StringBuilder();
                while (header.Length < 8192) {
                    int b = output.ReadByte();
                    if (b < 0) return;
                    header.Append((char)b);
                    int n = header.Length;
                    if (n >= 4 && header[n-4] == '\r' && header[n-3] == '\n' && header[n-2] == '\r' && header[n-1] == '\n') break;
                }
                string data = header.ToString();
                if (!data.EndsWith("\r\n\r\n")) return;
                string[] lines = data.Split(new string[]{"\r\n"}, StringSplitOptions.None);
                string[] request = lines[0].Split(' ');
                if (request.Length != 3 || request[0] != "GET") return;
                bool local = false, ws = false, origin = false;
                foreach (string line in lines) {
                    if (line.Equals("Host: " + host, StringComparison.OrdinalIgnoreCase)) local = true;
                    if (line.Equals("Origin: http://" + host, StringComparison.OrdinalIgnoreCase)) origin = true;
                    if (line.Equals("Upgrade: websocket", StringComparison.OrdinalIgnoreCase)) ws = true;
                }
                if (!local) return;
                string uri = request[1].Split('?')[0];
                if (uri == "/ws" && origin && ws) {
                    using (var game = new TcpClient()) {
                        game.NoDelay = client.NoDelay = true;
                        try { game.Connect(IPAddress.Loopback, 24762); }
                        catch (SocketException) { Reply(output, "503 Service Unavailable", "text/plain", null); return; }
                        using (NetworkStream stream = game.GetStream()) {
                            byte[] raw = Encoding.ASCII.GetBytes(data);
                            stream.Write(raw, 0, raw.Length);
                            Task.WaitAny(stream.CopyToAsync(output), output.CopyToAsync(stream));
                        }
                    }
                    return;
                }
                string leaf = uri == "/" ? "index.html" : uri.TrimStart('/');
                if (!GameFile.IsMatch(leaf) || !File.Exists(Path.Combine(root, leaf))) {
                    Reply(output, "404 Not Found", "text/plain", null);
                    return;
                }
                string mime = leaf.EndsWith(".html") ? "text/html; charset=utf-8" :
                    leaf.EndsWith(".js") ? "application/javascript" :
                    leaf.EndsWith(".png") ? "image/png" : "application/octet-stream";
                using (FileStream body = File.OpenRead(Path.Combine(root, leaf)))
                    Reply(output, "200 OK", mime, body);
            }
        } catch (IOException) {
            // The optional menu stream is cancelled on scene changes.
        } catch (SocketException) {
        } catch (ObjectDisposedException) {
        } finally {
            client.Close();
            Slots.Release();
        }
    }

    private static void Reply(Stream output, string status, string mime, Stream body) {
        long length = body == null ? 0 : body.Length;
        byte[] header = Encoding.ASCII.GetBytes("HTTP/1.1 " + status + "\r\nContent-Type: " + mime +
            "\r\nContent-Length: " + length + "\r\nCache-Control: no-cache\r\nConnection: close\r\n\r\n");
        output.Write(header, 0, header.Length);
        if (body != null) body.CopyTo(output);
    }

    public static void Run(string root, int port, bool open) {
        if (!File.Exists(Path.Combine(root, "index.html"))) throw new FileNotFoundException("Extract the complete Web ZIP first.");
        var service = new TcpListener(IPAddress.Loopback, port);
        service.Start();
        try {
            string host = "127.0.0.1:" + ((IPEndPoint)service.LocalEndpoint).Port;
            string url = "http://" + host + "/";
            Console.WriteLine("LOCAL_READY " + url);
            Console.WriteLine("Keep this window open. Close it to stop.");
            if (open) Process.Start(new ProcessStartInfo(url) {UseShellExecute = true});
            while (true) {
                TcpClient client = service.AcceptTcpClient();
                if (!Slots.WaitOne(0)) { client.Close(); continue; }
                ThreadPool.QueueUserWorkItem(delegate(object obj){ Serve((TcpClient)obj, root, host); }, client);
            }
        } finally { service.Stop(); }
    }
}
