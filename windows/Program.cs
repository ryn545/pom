// Pom pour Windows : le petit compagnon de Claude Code, posé en bas à droite de l'écran.
// Même fonctionnement que la version Mac (mêmes dossiers dans ~/.claude, même hook).
using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Shapes;
using System.Windows.Threading;
using IOPath = System.IO.Path;
using WF = System.Windows.Forms;

namespace Pom;

enum Face { Normal, Happy, Surprised, Sleeping, Working }

static class Program
{
    [STAThread]
    static void Main()
    {
        var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
        new PomWindow().Show();
        app.Run();
    }
}

class PomWindow : Window
{
    // Fenêtre transparente ; le corps de Pom est centré en (CX, CY).
    const double W = 300, H = 420, CX = 150, CY = 300;

    static readonly string Claude = IOPath.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".claude");
    static readonly string StatusDir = IOPath.Combine(Claude, "compagnon");
    static readonly string AttentionDir = IOPath.Combine(Claude, "compagnon-attention");
    static readonly string CardDir = IOPath.Combine(Claude, "compagnon-card");
    static readonly string ChatDir = IOPath.Combine(Claude, "compagnon-chat");

    const string PomSystem = "Tu es Pom, un petit compagnon posé sur le bureau de l'ordinateur. Réponds en français, de façon courte et naturelle (1 à 4 phrases), sans titres, sans listes et sans mise en forme Markdown.";
    // Mémoire de Pom : ce qu'il retient de toi d'une conversation à l'autre (même fichier que sur Mac).
    static readonly string MemoryFile = IOPath.Combine(ChatDir, "memoire.md");
    const string MemoryHeader = "# Ce que Pom sait de toi\n\nUne ligne par souvenir. Tu peux en corriger ou en supprimer, Pom relit ce fichier à chaque question.\n\n";
    static readonly Regex MemoryTag = new(@"\[\[\s*(retenir|oublier)\s*:\s*(.+?)\s*\]\]", RegexOptions.IgnoreCase | RegexOptions.Singleline);

    static System.Collections.Generic.List<string> MemoryFacts() =>
        File.Exists(MemoryFile)
            ? File.ReadAllLines(MemoryFile).Select(l => l.Trim()).Where(l => l.StartsWith("- "))
                .Select(l => l[2..].Trim()).Where(l => l.Length > 0).ToList()
            : new();

    static void SaveMemory(System.Collections.Generic.List<string> list)
    {
        Directory.CreateDirectory(ChatDir);
        var body = MemoryHeader + string.Concat(list.Select(f => "- " + f + "\n"));
        File.WriteAllText(MemoryFile, body.Replace("\n", Environment.NewLine), new UTF8Encoding(false));
    }

    static string MemoryPrompt()
    {
        var known = MemoryFacts();
        var s = "\n\nTu as une mémoire qui dure d'une conversation à l'autre. ";
        s += known.Count == 0 ? "Tu ne sais encore rien de la personne."
            : "Ce que tu sais déjà de la personne (sers-t'en naturellement, sans le réciter) :\n" + string.Join("\n", known.Select(f => "- " + f));
        s += "\n\nQuand la personne te dit quelque chose d'utile à retenir pour plus tard (son prénom, ses goûts, ses projets, ses habitudes, ou quand elle te demande de t'en souvenir), ajoute tout à la fin de ta réponse une ligne [[retenir: le fait en une phrase courte]]. ";
        s += "Si elle te demande d'oublier quelque chose ou si un souvenir est devenu faux, ajoute [[oublier: quelques mots du souvenir]]. ";
        s += "Ne retiens jamais de mot de passe, de code ni de donnée bancaire ou de santé. Ne parle jamais de ces balises : la personne ne les voit pas.";
        return s;
    }

    /// Applique les balises [[retenir: …]] et [[oublier: …]] de la réponse et rend le texte sans elles.
    static string AbsorbMemory(string answer)
    {
        var matches = MemoryTag.Matches(answer);
        if (matches.Count == 0) return answer;
        var list = MemoryFacts();
        foreach (Match m in matches)
        {
            var text = m.Groups[2].Value.Replace("\n", " ").Trim();
            if (m.Groups[1].Value.ToLowerInvariant() == "retenir")
            {
                if (!list.Any(f => string.Equals(f, text, StringComparison.OrdinalIgnoreCase))) list.Add(text);
            }
            else
            {
                var low = text.ToLowerInvariant();
                var words = low.Split(' ', StringSplitOptions.RemoveEmptyEntries).Where(w => w.Length > 1).ToArray();
                list.RemoveAll(f => { var fl = f.ToLowerInvariant(); return fl.Contains(low) || (words.Length > 0 && words.All(w => fl.Contains(w))); });
            }
        }
        if (list.Count > 80) list.RemoveRange(0, list.Count - 80);
        SaveMemory(list);
        return MemoryTag.Replace(answer, "").Trim();
    }

    const string ContinueLink = "claude://code/continue?session=last&source=desktop_action";

    static readonly Brush Ink = Rgb(0x2B, 0x2D, 0x33);
    static readonly Color Light = Color.FromRgb(0xFC, 0xFC, 0xFF), Shade = Color.FromRgb(0xDB, 0xE0, 0xED);
    static readonly Brush ShadeBrush = new SolidColorBrush(Shade);

    // État
    Face face = Face.Normal;
    bool attention, hookWorking, thinking, hovered, inputOpen, inputToCode;
    DateTime lastMove = DateTime.Now, lastCheck = DateTime.MinValue, hopAt = DateTime.MinValue;
    DateTime? faceBackAt;
    DateTime bubbleUntil = DateTime.MinValue;
    string? bubbleLink, lastCardStamp, chatSession;
    DateTime lastChat = DateTime.MinValue;
    System.Drawing.Point lastMouse;
    Vector look;
    readonly DateTime start = DateTime.Now;

    // Dessin
    readonly Canvas root = new() { Width = W, Height = H };
    readonly Canvas pom = new() { Width = W, Height = H };
    readonly Rectangle body = new()
    {
        Width = 72, Height = 66, RadiusX = 30, RadiusY = 30, Stroke = Brushes.White, StrokeThickness = 1.5,
        Fill = new LinearGradientBrush(Light, Shade, 90),
        Effect = new System.Windows.Media.Effects.DropShadowEffect { BlurRadius = 10, ShadowDepth = 3, Opacity = 0.18, Direction = 270 },
    };
    readonly Rectangle eyeL = new() { Fill = Ink }, eyeR = new() { Fill = Ink };
    readonly System.Windows.Shapes.Path mouth = new()
    {
        Stroke = Ink, StrokeThickness = 2.2, StrokeStartLineCap = PenLineCap.Round, StrokeEndLineCap = PenLineCap.Round,
    };
    readonly Ellipse blushL = Blush(), blushR = Blush();
    readonly Rectangle armL = Limb(10, 22), armR = Limb(10, 22), legL = Limb(11, 16), legR = Limb(11, 16);
    readonly Canvas laptop = new();
    readonly Ellipse dot = new()
    {
        Width = 13, Height = 13, Stroke = Brushes.White, StrokeThickness = 2,
        Fill = new LinearGradientBrush(Color.FromRgb(0xFF, 0xD9, 0x4D), Color.FromRgb(0xFA, 0xBD, 0x29), 90),
    };
    readonly TextBlock zzz = new() { Text = "z", FontSize = 17, FontWeight = FontWeights.Bold, Foreground = Ink };
    readonly Border bubble = new();
    readonly TextBlock bubbleText = new();
    readonly TextBlock bubbleClose = new() { Text = "✕", Margin = new Thickness(10, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center, ToolTip = "Non merci" };
    string? pendingUpdate;   // version proposée tant que la personne n'a ni installé ni refusé
    static readonly string RefusedFile = IOPath.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".claude", "compagnon-update-refusee");
    readonly Border inputBox = new();
    readonly TextBox input = new();
    readonly TextBlock inputHint = new();
    readonly WF.NotifyIcon tray = new();
    readonly WF.ToolStripMenuItem toggleItem = new("Masquer");

    public PomWindow()
    {
        WindowStyle = WindowStyle.None;
        AllowsTransparency = true;          // les pixels transparents laissent passer les clics
        Background = Brushes.Transparent;
        Topmost = true;
        ShowInTaskbar = false;
        ShowActivated = false;
        ResizeMode = ResizeMode.NoResize;
        Width = W; Height = H;
        var wa = SystemParameters.WorkArea;
        Left = wa.Right - W - 8;
        Top = wa.Bottom - H;
        Title = "Pom";

        BuildPom();
        BuildBubble();
        BuildInput();
        root.Children.Add(pom);
        root.Children.Add(bubble);
        root.Children.Add(inputBox);
        Content = root;

        BuildTray();
        SourceInitialized += (_, _) => { HideFromAltTab(); RegisterHotkeys(); };
        Closed += (_, _) => tray.Dispose();

        var timer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(33) };
        timer.Tick += (_, _) => Tick();
        timer.Start();

        // Mise à jour : un premier coup d'œil 20 s après le lancement, puis une fois par jour.
        var daily = new DispatcherTimer { Interval = TimeSpan.FromHours(24) };
        daily.Tick += (_, _) => CheckForUpdate();
        daily.Start();
        var first = new DispatcherTimer { Interval = TimeSpan.FromSeconds(20) };
        first.Tick += (_, _) => { first.Stop(); CheckForUpdate(); };
        first.Start();
    }

    /// Si GitHub a une version plus récente que celle notée à l'installation, Pom le dit (clic = installer).
    async void CheckForUpdate()
    {
        try
        {
            var file = IOPath.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".claude", "compagnon-version");
            if (!File.Exists(file)) return;
            var installed = File.ReadAllText(file).Trim();
            using var http = new System.Net.Http.HttpClient();
            http.DefaultRequestHeaders.UserAgent.ParseAdd("Pom");
            http.DefaultRequestHeaders.Accept.ParseAdd("application/vnd.github.sha");
            var latest = (await http.GetStringAsync("https://api.github.com/repos/ryn545/pom/commits/main")).Trim();
            var refused = File.Exists(RefusedFile) ? File.ReadAllText(RefusedFile).Trim() : "";
            if (installed.Length == 40 && latest.Length == 40 && latest != installed && latest != refused) pendingUpdate = latest;
        }
        catch { }
    }

    const string UpdateLink = "pom:update";

    // MARK: Construction

    static Brush Rgb(byte r, byte g, byte b) => new SolidColorBrush(Color.FromRgb(r, g, b));
    static Rectangle Limb(double w, double h) => new() { Width = w, Height = h, RadiusX = w / 2, RadiusY = w / 2, Fill = ShadeBrush };
    static Ellipse Blush() => new() { Width = 10, Height = 7, Fill = new SolidColorBrush(Color.FromArgb(90, 0xFF, 0x8C, 0x99)) };

    static void Place(UIElement e, double x, double y) { Canvas.SetLeft(e, x); Canvas.SetTop(e, y); }

    void BuildPom()
    {
        Place(legL, CX - 12 - 5.5, CY + 27);
        Place(legR, CX + 12 - 5.5, CY + 27);
        Place(armL, CX - 36 - 7, CY - 4);
        Place(armR, CX + 36 - 3, CY - 4);
        armL.RenderTransformOrigin = armR.RenderTransformOrigin = new Point(0.5, 0);
        armL.RenderTransform = new RotateTransform(); armR.RenderTransform = new RotateTransform();
        Place(body, CX - 36, CY - 33);

        // Ordinateur posé devant lui quand il travaille.
        var screen = new Border
        {
            Width = 40, Height = 24, CornerRadius = new CornerRadius(3),
            Background = new LinearGradientBrush(Color.FromRgb(0xCC, 0xCC, 0xCC), Color.FromRgb(0xA8, 0xA8, 0xA8), 90),
        };
        var baseBar = new Rectangle { Width = 52, Height = 4, RadiusX = 2, RadiusY = 2, Fill = Rgb(0x91, 0x91, 0x91) };
        Place(screen, 6, 0); Place(baseBar, 0, 24);
        laptop.Children.Add(screen); laptop.Children.Add(baseBar);
        laptop.Effect = new System.Windows.Media.Effects.DropShadowEffect { BlurRadius = 4, ShadowDepth = 2, Opacity = 0.2, Direction = 270 };
        Place(laptop, CX - 26, CY + 16);

        Place(dot, CX + 24, CY - 40);
        dot.RenderTransformOrigin = new Point(0.5, 0.5);
        dot.RenderTransform = new ScaleTransform();

        foreach (var e in new UIElement[] { legL, legR, armL, armR, body, blushL, blushR, eyeL, eyeR, mouth, laptop, dot, zzz })
            pom.Children.Add(e);
        pom.RenderTransform = new TransformGroup { Children = { new RotateTransform(0, CX, CY + 33), new TranslateTransform() } };

        // Le corps : glisser pour déplacer, cliquer pour parler à Pom.
        foreach (var e in new FrameworkElement[] { body, eyeL, eyeR, mouth, laptop, armL, armR, legL, legR })
        {
            e.Cursor = Cursors.Hand;
            e.MouseLeftButtonDown += BodyDown;
        }
    }

    void BuildBubble()
    {
        bubbleText.Foreground = Brushes.White;      // texte blanc, bien lisible même écran peu lumineux
        bubbleText.FontSize = 13.5;
        bubbleText.FontWeight = FontWeights.Medium;
        bubbleText.FontFamily = new FontFamily("Segoe UI Variable Text, Segoe UI");
        bubbleText.TextWrapping = TextWrapping.Wrap;
        bubbleText.TextTrimming = TextTrimming.CharacterEllipsis;
        bubbleText.MaxHeight = 200;
        bubbleClose.Foreground = new SolidColorBrush(Color.FromArgb(170, 255, 255, 255));
        bubbleClose.FontSize = 11;
        bubbleClose.Visibility = Visibility.Collapsed;
        bubbleClose.MouseLeftButtonUp += (_, e) =>
        {
            // La croix : on ne repropose plus cette version, seulement une plus récente.
            e.Handled = true;
            try { if (pendingUpdate != null) File.WriteAllText(RefusedFile, pendingUpdate); } catch { }
            pendingUpdate = null;
            HideBubble();
        };
        var row = new DockPanel();
        DockPanel.SetDock(bubbleClose, Dock.Right);
        row.Children.Add(bubbleClose);
        row.Children.Add(bubbleText);
        bubble.Child = row;
        bubble.MaxWidth = 280;
        bubble.Padding = new Thickness(13, 9, 13, 10);
        bubble.CornerRadius = new CornerRadius(16);
        bubble.Background = new SolidColorBrush(Color.FromArgb(240, 0x26, 0x27, 0x2C));
        bubble.BorderBrush = new SolidColorBrush(Color.FromArgb(60, 255, 255, 255));
        bubble.BorderThickness = new Thickness(0.5);
        bubble.Effect = new System.Windows.Media.Effects.DropShadowEffect { BlurRadius = 14, ShadowDepth = 4, Opacity = 0.22, Direction = 270 };
        bubble.Visibility = Visibility.Collapsed;
        bubble.Cursor = Cursors.Hand;
        bubble.MouseLeftButtonUp += (_, _) =>
        {
            if (bubbleLink == UpdateLink) pendingUpdate = null;
            if (bubbleLink != null) OpenUrl(bubbleLink);
            HideBubble();
        };
    }

    void BuildInput()
    {
        input.Background = Brushes.Transparent;
        input.BorderThickness = new Thickness(0);
        input.Foreground = Brushes.White;
        input.CaretBrush = Brushes.White;
        input.FontSize = 13.5;
        input.FontFamily = new FontFamily("Segoe UI Variable Text, Segoe UI");
        input.VerticalContentAlignment = VerticalAlignment.Center;
        input.KeyDown += (_, e) =>
        {
            if (e.Key == Key.Enter) { e.Handled = true; Submit(); }
            else if (e.Key == Key.Escape) { e.Handled = true; CloseInput(); }
        };
        input.TextChanged += (_, _) => inputHint.Visibility = input.Text.Length == 0 ? Visibility.Visible : Visibility.Collapsed;
        inputHint.Foreground = new SolidColorBrush(Color.FromArgb(150, 255, 255, 255));
        inputHint.FontSize = 13.5;
        inputHint.IsHitTestVisible = false;
        inputHint.VerticalAlignment = VerticalAlignment.Center;
        inputHint.Margin = new Thickness(3, 0, 0, 0);
        var grid = new Grid();
        grid.Children.Add(inputHint);
        grid.Children.Add(input);
        inputBox.Child = grid;
        inputBox.Width = 270; inputBox.Height = 38;
        inputBox.Padding = new Thickness(12, 0, 12, 0);
        inputBox.CornerRadius = new CornerRadius(19);
        inputBox.Background = new SolidColorBrush(Color.FromArgb(240, 0x26, 0x27, 0x2C));
        inputBox.BorderBrush = new SolidColorBrush(Color.FromArgb(60, 255, 255, 255));
        inputBox.BorderThickness = new Thickness(0.5);
        inputBox.Visibility = Visibility.Collapsed;
        Place(inputBox, CX - 135, CY + 52);
        input.LostKeyboardFocus += (_, _) => { if (input.Text.Length == 0) CloseInput(); };
    }

    void BuildTray()
    {
        // Petite icône de Pom dessinée à la volée (corps arrondi et deux yeux).
        using var bmp = new System.Drawing.Bitmap(32, 32);
        using (var g = System.Drawing.Graphics.FromImage(bmp))
        {
            g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
            using var shape = new System.Drawing.Drawing2D.GraphicsPath();
            shape.AddArc(2, 3, 14, 14, 180, 90); shape.AddArc(16, 3, 14, 14, 270, 90);
            shape.AddArc(16, 15, 14, 14, 0, 90); shape.AddArc(2, 15, 14, 14, 90, 90);
            shape.CloseFigure();
            g.FillPath(System.Drawing.Brushes.WhiteSmoke, shape);
            g.DrawPath(new System.Drawing.Pen(System.Drawing.Color.FromArgb(0x9A, 0xA0, 0xAE), 1.5f), shape);
            using var ink = new System.Drawing.SolidBrush(System.Drawing.Color.FromArgb(0x2B, 0x2D, 0x33));
            g.FillEllipse(ink, 10, 12, 4, 6); g.FillEllipse(ink, 18, 12, 4, 6);
        }
        tray.Icon = System.Drawing.Icon.FromHandle(bmp.GetHicon());
        tray.Text = "Pom";
        var menu = new WF.ContextMenuStrip();
        toggleItem.Click += (_, _) => ToggleVisible();
        menu.Items.Add(toggleItem);
        menu.Items.Add("Parler à Pom (Ctrl+Alt+I)", null, (_, _) => OpenInput(toCode: false));
        menu.Items.Add("Envoyer à Claude Code (Ctrl+Alt+U)", null, (_, _) => OpenInput(toCode: true));
        menu.Items.Add(new WF.ToolStripSeparator());
        menu.Items.Add("Ce que Pom sait de toi…", null, (_, _) =>
        {
            if (!File.Exists(MemoryFile)) SaveMemory(new());
            Process.Start(new ProcessStartInfo("notepad.exe", "\"" + MemoryFile + "\"") { UseShellExecute = true });
        });
        menu.Items.Add("Effacer sa mémoire…", null, (_, _) =>
        {
            if (System.Windows.MessageBox.Show("Pom oubliera tout ce qu'il a retenu de toi. L'historique des conversations reste.",
                    "Effacer la mémoire de Pom ?", MessageBoxButton.OKCancel) != MessageBoxResult.OK) return;
            SaveMemory(new());
            Say("J'ai tout oublié… on se présente ?");
        });
        menu.Items.Add(new WF.ToolStripSeparator());
        menu.Items.Add("Quitter Pom", null, (_, _) => { tray.Visible = false; Application.Current.Shutdown(); });
        tray.ContextMenuStrip = menu;
        tray.MouseClick += (_, e) => { if (e.Button == WF.MouseButtons.Left) ToggleVisible(); };
        tray.Visible = true;
    }

    // MARK: Fenêtre et raccourcis

    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr hWnd, int id, uint mods, uint vk);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr hWnd, int index);
    [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr hWnd, int index, int value);
    const uint ModAlt = 0x1, ModCtrl = 0x2, NoRepeat = 0x4000;

    void HideFromAltTab()
    {
        var h = new WindowInteropHelper(this).Handle;
        SetWindowLong(h, -20, GetWindowLong(h, -20) | 0x80);   // WS_EX_TOOLWINDOW
    }

    // Ctrl+Alt au lieu de Ctrl seul : sous Windows, Ctrl+I et Ctrl+U servent déjà (italique, souligné).
    void RegisterHotkeys()
    {
        var h = new WindowInteropHelper(this).Handle;
        HwndSource.FromHwnd(h).AddHook(WndProc);
        var keys = new (int id, uint vk, string name)[] { (1, 0x49, "Ctrl+Alt+I"), (2, 0x55, "Ctrl+Alt+U"), (3, 0x4D, "Ctrl+Alt+M") };
        var taken = keys.Where(k => !RegisterHotKey(h, k.id, ModCtrl | ModAlt | NoRepeat, k.vk)).Select(k => k.name).ToList();
        if (taken.Count > 0) Say($"Raccourci déjà pris : {string.Join(", ", taken)}", seconds: 6);
    }

    IntPtr WndProc(IntPtr hwnd, int msg, IntPtr wParam, IntPtr lParam, ref bool handled)
    {
        if (msg != 0x0312) return IntPtr.Zero;   // WM_HOTKEY
        handled = true;
        switch (wParam.ToInt32())
        {
            case 1: OpenInput(toCode: false); break;
            case 2: OpenInput(toCode: true); break;
            case 3: ToggleVisible(); break;
        }
        return IntPtr.Zero;
    }

    void ToggleVisible()
    {
        if (IsVisible) { Hide(); toggleItem.Text = "Afficher"; }
        else { Show(); toggleItem.Text = "Masquer"; }
    }

    static void OpenUrl(string url)
    {
        if (url == UpdateLink)
        {
            // Relance l'installateur officiel dans Git Bash : il reconstruit Pom, le quitte et rouvre la nouvelle version.
            try { Process.Start(new ProcessStartInfo("bash", "-c \"curl -fsSL https://raw.githubusercontent.com/ryn545/pom/main/install.sh | bash\"") { UseShellExecute = false }); } catch { }
            return;
        }
        try { Process.Start(new ProcessStartInfo(url) { UseShellExecute = true }); } catch { }
    }

    // MARK: Clic, glisser, saisie

    void BodyDown(object sender, MouseButtonEventArgs e)
    {
        var before = new Point(Left, Top);
        try { DragMove(); } catch (InvalidOperationException) { }
        if (Math.Abs(Left - before.X) + Math.Abs(Top - before.Y) > 3) return;   // c'était un déplacement
        if (face == Face.Sleeping) { WakeUp(); return; }
        if (bubbleLink != null && bubble.Visibility == Visibility.Visible) { if (bubbleLink == UpdateLink) pendingUpdate = null; OpenUrl(bubbleLink); HideBubble(); return; }
        if (inputOpen) CloseInput(); else OpenInput(toCode: false);
    }

    void OpenInput(bool toCode)
    {
        if (!IsVisible) ToggleVisible();
        inputToCode = toCode;
        inputOpen = true;
        inputHint.Text = toCode ? "Message pour Claude Code…" : "Demande à Pom…";
        input.Text = "";
        inputBox.Visibility = Visibility.Visible;
        if (face == Face.Sleeping || face == Face.Working) SetFace(Face.Normal);
        Activate();
        input.Focus();
        Keyboard.Focus(input);
    }

    void CloseInput()
    {
        inputOpen = false;
        inputBox.Visibility = Visibility.Collapsed;
    }

    async void Submit()
    {
        var text = input.Text.Trim();
        CloseInput();
        if (text.Length == 0) return;
        if (inputToCode)
        {
            OpenUrl("claude://code/new?q=" + Uri.EscapeDataString(text));
            SetFace(Face.Happy, back: 1.5);
            Hop();
            return;
        }
        thinking = true;
        Say("…", seconds: 600);
        var (answer, ok) = await AskClaude(text);
        thinking = false;
        SetFace(ok ? Face.Happy : Face.Normal, back: 1.5);
        Say(answer, seconds: Math.Clamp(answer.Length / 14.0, 6, 40));
    }

    // MARK: Conversation avec Claude (même commande que sur Mac)

    static string? FindClaude()
    {
        var home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        var candidates = new[] { IOPath.Combine(home, ".local", "bin", "claude.exe") }
            .Concat((Environment.GetEnvironmentVariable("PATH") ?? "").Split(';', StringSplitOptions.RemoveEmptyEntries)
                .SelectMany(d => new[] { IOPath.Combine(d, "claude.exe"), IOPath.Combine(d, "claude.cmd") }));
        return candidates.FirstOrDefault(File.Exists);
    }

    async Task<(string text, bool ok)> AskClaude(string prompt)
    {
        var exe = FindClaude();
        if (exe == null) return ("Je ne trouve pas Claude Code sur cet ordinateur.", false);
        Directory.CreateDirectory(ChatDir);
        var psi = new ProcessStartInfo(exe)
        {
            UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = ChatDir,
            RedirectStandardInput = true, RedirectStandardOutput = true, RedirectStandardError = true,
            StandardOutputEncoding = Encoding.UTF8,
        };
        foreach (var a in new[] { "-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
                                  "--tools", "", "--strict-mcp-config", "--setting-sources", "project",
                                  "--append-system-prompt", PomSystem + MemoryPrompt() })
            psi.ArgumentList.Add(a);
        if (chatSession != null && (DateTime.Now - lastChat).TotalMinutes < 30)
        {
            psi.ArgumentList.Add("--resume");
            psi.ArgumentList.Add(chatSession);
        }
        try
        {
            using var p = Process.Start(psi)!;
            var line = JsonSerializer.Serialize(new
            {
                type = "user",
                message = new { role = "user", content = new object[] { new { type = "text", text = prompt } } },
            });
            using (var stdin = new StreamWriter(p.StandardInput.BaseStream, new UTF8Encoding(false)))
                await stdin.WriteLineAsync(line);
            var output = p.StandardOutput.ReadToEndAsync();
            _ = p.StandardError.ReadToEndAsync();
            await p.WaitForExitAsync();
            foreach (var l in (await output).Split('\n').Reverse())
            {
                if (!l.Contains("\"result\"")) continue;
                try
                {
                    using var doc = JsonDocument.Parse(l);
                    var r = doc.RootElement;
                    if (r.GetProperty("type").GetString() != "result") continue;
                    if (r.TryGetProperty("session_id", out var sid)) chatSession = sid.GetString();
                    lastChat = DateTime.Now;
                    var isError = r.TryGetProperty("is_error", out var ie) && ie.GetBoolean();
                    var text = r.TryGetProperty("result", out var res) ? res.GetString() ?? "" : "";
                    if (!isError) text = AbsorbMemory(text);
                    return (text.Length > 0 ? text : "Je n'ai pas de réponse.", !isError);
                }
                catch (Exception) { }
            }
            return ("Claude Code n'a pas répondu.", false);
        }
        catch (Exception ex)
        {
            return ("Impossible de lancer Claude Code : " + ex.Message, false);
        }
    }

    // MARK: Bulle

    void Say(string text, double seconds = 4, string? link = null)
    {
        bubbleText.Text = text;
        bubbleLink = link;
        bubbleClose.Visibility = link == UpdateLink ? Visibility.Visible : Visibility.Collapsed;
        bubble.Visibility = Visibility.Visible;
        bubbleUntil = DateTime.Now.AddSeconds(seconds);
        bubble.Measure(new Size(bubble.MaxWidth, double.PositiveInfinity));
        var s = bubble.DesiredSize;
        Place(bubble, Math.Clamp(CX - s.Width / 2, 4, W - 4 - s.Width), Math.Max(4, CY - 48 - s.Height));
    }

    void HideBubble()
    {
        bubble.Visibility = Visibility.Collapsed;
        bubbleLink = null;
    }

    // MARK: Boucle

    static bool AnyRecent(string folder, double maxAgeSeconds)
    {
        if (!Directory.Exists(folder)) return false;
        var now = DateTime.Now;
        foreach (var f in Directory.GetFiles(folder))
        {
            if (IOPath.GetFileName(f).StartsWith(".")) continue;
            if ((now - File.GetLastWriteTime(f)).TotalSeconds < maxAgeSeconds) return true;
            try { File.Delete(f); } catch { }   // session interrompue : on oublie
        }
        return false;
    }

    void CheckStatus()
    {
        var was = hookWorking;
        hookWorking = AnyRecent(StatusDir, 600);
        var waiting = AnyRecent(AttentionDir, 3600);
        if (waiting != attention)
        {
            attention = waiting;
            if (waiting) Hop();
        }
        RefreshCard();
        if (was && !hookWorking && !attention && !inputOpen)
        {
            SetFace(Face.Happy, back: 2);
            Hop();
            if (bubble.Visibility != Visibility.Visible) Say("C'est fini !", seconds: 8, link: ContinueLink);
        }
    }

    /// Fin de la réponse de Claude Code (stop.json écrit par le hook), montrée dans la bulle.
    void RefreshCard()
    {
        var stop = IOPath.Combine(CardDir, "stop.json");
        if (!File.Exists(stop)) return;
        var stamp = File.GetLastWriteTimeUtc(stop).Ticks.ToString();
        if (stamp == lastCardStamp) return;
        var first = lastCardStamp == null;
        lastCardStamp = stamp;
        if (first || (DateTime.UtcNow - File.GetLastWriteTimeUtc(stop)).TotalHours > 3) return;
        try
        {
            using var doc = JsonDocument.Parse(File.ReadAllText(stop));
            var r = doc.RootElement;
            var reply = r.TryGetProperty("last_assistant_message", out var m) ? m.GetString() : null;
            if (string.IsNullOrWhiteSpace(reply) && r.TryGetProperty("transcript_path", out var tp))
                reply = LastAssistantText(tp.GetString());
            if (string.IsNullOrWhiteSpace(reply)) return;
            reply = reply.Trim();
            if (reply.Length > 320) reply = "…" + reply[^320..];
            Say(reply, seconds: 15, link: ContinueLink);
        }
        catch (Exception) { }
    }

    /// Dernier texte de l'assistant dans le transcript (seulement les 400 derniers Ko).
    static string? LastAssistantText(string? path)
    {
        if (path == null || !File.Exists(path)) return null;
        using var fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
        fs.Seek(Math.Max(0, fs.Length - 400_000), SeekOrigin.Begin);
        var lines = new StreamReader(fs, Encoding.UTF8).ReadToEnd().Split('\n');
        foreach (var l in lines.Reverse())
        {
            if (!l.Contains("\"assistant\"")) continue;
            try
            {
                using var doc = JsonDocument.Parse(l);
                var r = doc.RootElement;
                if (r.GetProperty("type").GetString() != "assistant") continue;
                var content = r.GetProperty("message").GetProperty("content");
                if (content.ValueKind != JsonValueKind.Array) continue;
                var text = string.Join("\n", content.EnumerateArray()
                    .Where(c => c.TryGetProperty("type", out var t) && t.GetString() == "text")
                    .Select(c => c.GetProperty("text").GetString()));
                if (text.Trim().Length > 0) return text;
            }
            catch (Exception) { }
        }
        return null;
    }

    void SetFace(Face f, double back = 0)
    {
        face = f;
        faceBackAt = back > 0 ? DateTime.Now.AddSeconds(back) : null;
    }

    void Hop() => hopAt = DateTime.Now;

    void WakeUp()
    {
        SetFace(Face.Surprised, back: 0.7);
        Hop();
        Say("Oh ! Je suis là.", seconds: 2.5);
    }

    void Tick()
    {
        if (!IsVisible) return;
        var now = DateTime.Now;
        if ((now - lastCheck).TotalSeconds > 0.5) { lastCheck = now; CheckStatus(); }
        if (faceBackAt is { } at && now >= at) { faceBackAt = null; face = Face.Normal; }
        if (bubble.Visibility == Visibility.Visible && now > bubbleUntil && !thinking) HideBubble();
        // La bulle de mise à jour reste jusqu'à un clic ou la croix ; elle revient après les autres messages.
        if (pendingUpdate != null && bubble.Visibility != Visibility.Visible && !thinking && !inputOpen)
            Say("Une mise à jour de Pom est prête", 1e6, UpdateLink);

        var shouldWork = (hookWorking || thinking) && !inputOpen && !attention;
        if (shouldWork && face != Face.Working) { face = Face.Working; faceBackAt = null; }
        else if (!shouldWork && face == Face.Working) face = Face.Normal;

        // Souris : réveil, regard, survol.
        var m = WF.Cursor.Position;
        if (m != lastMouse)
        {
            lastMouse = m;
            lastMove = now;
            if (face == Face.Sleeping) WakeUp();
        }
        if (face == Face.Normal && !inputOpen && (now - lastMove).TotalSeconds > 90) { face = Face.Sleeping; look = new Vector(); }

        var src = PresentationSource.FromVisual(this);
        var toDip = src?.CompositionTarget?.TransformFromDevice ?? Matrix.Identity;
        var mp = toDip.Transform(new Point(m.X, m.Y));
        var center = new Point(Left + CX, Top + CY);
        var d = mp - center;
        var inside = Math.Abs(d.X) < 40 && Math.Abs(d.Y) < 36;
        if (inside != hovered)
        {
            hovered = inside;
            if (inside && face == Face.Normal) face = Face.Happy;
            if (!inside && face == Face.Happy && faceBackAt == null && !inputOpen) face = Face.Normal;
        }
        if (face != Face.Sleeping && face != Face.Working)
        {
            var dist = Math.Max(d.Length, 1);
            var reach = Math.Min(dist / 220, 1);
            look = new Vector(d.X / dist * 7 * reach, d.Y / dist * 5 * reach);
        }

        Draw((now - start).TotalSeconds, now);
    }

    // MARK: Dessin

    void Draw(double t, DateTime now)
    {
        var working = face == Face.Working;
        var g = (TransformGroup)pom.RenderTransform;
        var rot = (RotateTransform)g.Children[0];
        var move = (TranslateTransform)g.Children[1];
        var hopP = (now - hopAt).TotalSeconds / 0.35;
        var hopY = hopP is >= 0 and < 1 ? -Math.Sin(Math.PI * hopP) * 14 : 0;
        move.Y = (working ? -Math.Abs(Math.Sin(t * 9)) * 1.6 : Math.Sin(t * 2) * 1.0) + hopY;
        rot.Angle = working ? Math.Sin(t * 2.2) * 2 : 0;

        var tap = working ? Math.Sin(t * 14) * 8 : 0;
        var wave = hovered && !working ? 14 : 0;
        var arm = working ? -48 + tap : 22 + wave;
        ((RotateTransform)armL.RenderTransform).Angle = arm;
        ((RotateTransform)armR.RenderTransform).Angle = -arm;

        laptop.Visibility = working ? Visibility.Visible : Visibility.Collapsed;
        dot.Visibility = attention ? Visibility.Visible : Visibility.Collapsed;
        var pulse = 1.03 + Math.Sin(t * 3) * 0.09;
        ((ScaleTransform)dot.RenderTransform).ScaleX = ((ScaleTransform)dot.RenderTransform).ScaleY = pulse;
        zzz.Visibility = face == Face.Sleeping ? Visibility.Visible : Visibility.Collapsed;
        Place(zzz, CX + 30, CY - 58 + Math.Sin(t * 1.5) * 4);

        // Yeux et bouche selon l'humeur.
        var lx = look.X; var ly = working ? 4 : look.Y;
        var (ew, eh) = face switch
        {
            Face.Happy => (9.0, 4.0),
            Face.Surprised => (10.0, 12.0),
            Face.Sleeping => (9.0, 2.2),
            _ => (8.0, 10.0),
        };
        foreach (var (eye, sx) in new[] { (eyeL, -11.5), (eyeR, 11.5) })
        {
            eye.Width = ew; eye.Height = eh; eye.RadiusX = ew / 2; eye.RadiusY = eh / 2;
            Place(eye, CX + sx + lx - ew / 2, CY - 6 + ly - eh / 2);
        }
        var my = CY + 9 + ly;
        mouth.Fill = face == Face.Surprised ? Ink : null;
        mouth.Data = face switch
        {
            Face.Happy => Geometry.Parse("M -6,0 Q 0,6 6,0"),
            Face.Surprised => new EllipseGeometry(new Point(0, 1.5), 3, 3.5),
            Face.Sleeping or Face.Working => Geometry.Parse("M -3.5,1 L 3.5,1"),
            _ => Geometry.Parse("M -4.5,0 Q 0,3.5 4.5,0"),
        };
        Place(mouth, CX + lx, my);
        var blush = face == Face.Happy ? Visibility.Visible : Visibility.Collapsed;
        blushL.Visibility = blushR.Visibility = blush;
        Place(blushL, CX - 20 + lx - 5, CY + 3 + ly);
        Place(blushR, CX + 20 + lx - 5, CY + 3 + ly);
    }
}
