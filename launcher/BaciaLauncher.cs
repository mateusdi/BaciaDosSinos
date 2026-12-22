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
    static bool Complete(string dir) {
        foreach (string file in new[]{"BaciaDosSinos.exe","BaciaDosSinos.pck","bacia.dll","game-server.exe"}) {
            var info = new FileInfo(Path.Combine(dir,file));
            if (!info.Exists || info.Length == 0) return false;
        }
        return true;
    }
    static string Install(IProgress<string> status) {
        Directory.CreateDirectory(root);
        string pointer = Path.Combine(root, "current.txt");
        string temp = Path.Combine(root, Guid.NewGuid().ToString());
        try {
            using (var client = new WebClient()) {
                client.Headers["User-Agent"]="BaciaLauncher/1";
                string version=client.DownloadString(Feed+"game.sha256").Trim().ToUpperInvariant();
                string exe=Game(version);
                string folder=Path.GetDirectoryName(exe);
                if (!Complete(folder)) {
                    status.Report("Baixando a atualização…");
                    Directory.CreateDirectory(temp);
                    string zip=Path.Combine(temp,"game.zip");
                    client.DownloadProgressChanged += (sender,e) => status.Report("Baixando o jogo    " + e.ProgressPercentage + "%");
                    client.DownloadFileTaskAsync(new Uri(Feed+"game.zip"),zip).GetAwaiter().GetResult();
                    status.Report("Verificando integridade do pacote…");
                    using (var sha=SHA256.Create())
                    using (var input=File.OpenRead(zip)) {
                        if (BitConverter.ToString(sha.ComputeHash(input)).Replace("-","")!=version)
                            throw new InvalidDataException("Download incompleto ou alterado");
                    }
                    string stage=Path.Combine(temp,"build");
                    ZipFile.ExtractToDirectory(zip,stage);
                    if (!Complete(stage)) throw new InvalidDataException("Pacote incompleto");
                    if (Directory.Exists(folder)) Directory.Move(folder,folder+".incomplete-"+Guid.NewGuid());
                    Directory.Move(stage,folder);
                }
                string next=pointer+".new";
                File.WriteAllText(next,version);
                if (File.Exists(pointer)) File.Replace(next,pointer,null);
                else File.Move(next,pointer);
                return exe;
            }
        } catch(Exception error) {
            if (!File.Exists(pointer)) throw;
            string cached=Game(File.ReadAllText(pointer));
            if (!Complete(Path.GetDirectoryName(cached))) throw;
            if (MessageBox.Show(error.Message+"\nAbrir versão instalada?", "Falha na atualização",
                MessageBoxButtons.YesNo, MessageBoxIcon.Warning)!=DialogResult.Yes) return null;
            return cached;
        } finally {
            if (Directory.Exists(temp)) Directory.Delete(temp,true);
        }
    }
    [STAThread]
    static int Main() {
        ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
        Application.EnableVisualStyles();
        int result=0;
        using (var gate=new System.Threading.Mutex(false,"BaciaDosSinosUpdater"))
        using (var window=new Form {Text="Bacia dos Sinos", Width=440, Height=145,
                StartPosition=FormStartPosition.CenterScreen, ControlBox=false, FormBorderStyle=FormBorderStyle.FixedDialog}) {
            try { if (!gate.WaitOne(0)) return 0; }
            catch (System.Threading.AbandonedMutexException) { }
            var label=new Label {Left=24,Top=25,Width=380,Text="Procurando atualizações…"};
            window.Controls.Add(label);
            window.Controls.Add(new ProgressBar {Left=24,Top=58,Width=380,Height=12,Style=ProgressBarStyle.Marquee});
            window.Shown += async (sender,args) => {
                try {
                    var status=new Progress<string>(s=>label.Text=s);
                    string exe=await System.Threading.Tasks.Task.Run(()=>Install(status));
                    if (exe!=null) Process.Start(new ProcessStartInfo(exe){WorkingDirectory=Path.GetDirectoryName(exe)});
                } catch(Exception e) {
                    result=1;
                    MessageBox.Show(window,e.Message,"Bacia dos Sinos");
                } finally { window.Close(); }
            };
            Application.Run(window);
            gate.ReleaseMutex();
        }
        return result;
    }
}
