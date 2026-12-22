using System;
using System.Net;
using System.IO;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Diagnostics;
using System.Text.RegularExpressions;
using System.Windows.Forms;

class Launcher {
    const string Feed = "https://github.com/mateusdi/BaciaDosSinos/releases/latest/download/";
    static string root = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "BaciaDosSinos");
    static string Game(string version) {
        if (!Regex.IsMatch(version, "^[A-F0-9]{64}$")) throw new InvalidDataException("Versão inválida");
        return Path.Combine(root, version, "BaciaDosSinos.exe");
    }
    static string Install() {
        Directory.CreateDirectory(root);
        string pointer = Path.Combine(root, "current.txt");
        string temp = Path.Combine(root, Guid.NewGuid().ToString());
        try {
            using (var client = new WebClient()) {
                client.Headers["User-Agent"]="BaciaLauncher/1";
                string version=client.DownloadString(Feed+"game.sha256").Trim().ToUpperInvariant();
                string exe=Game(version);
                if (!File.Exists(exe)) {
                    Console.WriteLine("Baixando o jogo...");
                    Directory.CreateDirectory(temp);
                    string zip=Path.Combine(temp,"game.zip");
                    client.DownloadFile(Feed+"game.zip",zip);
                    using (var sha=SHA256.Create())
                    using (var input=File.OpenRead(zip)) {
                        if (BitConverter.ToString(sha.ComputeHash(input)).Replace("-","")!=version)
                            throw new InvalidDataException("Download incompleto ou alterado");
                    }
                    string stage=Path.Combine(temp,"build");
                    ZipFile.ExtractToDirectory(zip,stage);
                    foreach (string file in new[]{"BaciaDosSinos.exe","BaciaDosSinos.pck","bacia.dll","game-server.exe"})
                        if (!File.Exists(Path.Combine(stage,file))) throw new InvalidDataException(file);
                    Directory.Move(stage,Path.GetDirectoryName(exe));
                }
                string next=pointer+".new";
                File.WriteAllText(next,version);
                if (File.Exists(pointer)) File.Replace(next,pointer,null);
                else File.Move(next,pointer);
                return exe;
            }
        } catch(Exception) {
            if (!File.Exists(pointer)) throw;
            Console.WriteLine("Usando a última instalação.");
            return Game(File.ReadAllText(pointer));
        } finally {
            if (Directory.Exists(temp)) Directory.Delete(temp,true);
        }
    }
    static int Main() {
        try {
            ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
            Console.WriteLine("Bacia dos Sinos - verificando atualizações...");
            string exe=Install();
            Process.Start(new ProcessStartInfo(exe){WorkingDirectory=Path.GetDirectoryName(exe)});
            return 0;
        } catch(Exception e) {
            MessageBox.Show(e.Message,"Bacia dos Sinos");
            return 1;
        }
    }
}
