using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using System.Windows.Automation;

namespace HuaYaoPet;

/// <summary>Observes a supported chat when it is in the foreground. No visible text leaves this process.</summary>
internal sealed class ChatActivityReader(ChatActivityReader.Provider provider)
{
    public enum Provider { Doubao, DeepSeekWeb, ChatGPTWeb, GeminiWeb }

    public const string Doubao = "豆包";
    public const string DeepSeekWeb = "DeepSeek 网页";
    public const string ChatGPTWeb = "ChatGPT 网页";
    public const string GeminiWeb = "Gemini 网页";

    public static string DisplayName(Provider provider) => provider switch
    {
        Provider.Doubao => Doubao,
        Provider.DeepSeekWeb => DeepSeekWeb,
        Provider.ChatGPTWeb => ChatGPTWeb,
        Provider.GeminiWeb => GeminiWeb,
        _ => throw new ArgumentOutOfRangeException(nameof(provider)),
    };

    public static string Site(Provider provider) => provider switch
    {
        Provider.Doubao => "豆包客户端或 doubao.com",
        Provider.DeepSeekWeb => "chat.deepseek.com",
        Provider.ChatGPTWeb => "chatgpt.com",
        Provider.GeminiWeb => "gemini.google.com",
        _ => throw new ArgumentOutOfRangeException(nameof(provider)),
    };

    private bool IsDoubao => provider == Provider.Doubao;
    private TimeSpan QuietInterval => TimeSpan.FromSeconds(IsDoubao ? 5 : 7);
    private string Platform => DisplayName(provider);
    private string ForegroundMessage => IsDoubao ? "请切回豆包客户端或网页版对话" : $"请在前台打开 {Platform} 对话";

    private sealed record Sample(IntPtr Window, string Conversation, int Fingerprint, bool Browser, bool IsReplying);
    private static readonly string[] DesktopProcesses = ["Doubao", "DoubaoDesktop", "doubao-desktop"];
    private static readonly string[] BrowserProcesses = ["chrome", "msedge", "firefox"];
    private static readonly string[] ReplyLabels = ["停止", "停止生成", "停止回答", "停止回复", "停止回答内容", "Stop", "Stop generating", "Stop response", "Stop streaming", "Stop generating response"];
    private Task<Sample?>? pending;
    private Sample? previous;
    private DateTimeOffset? lastChange;
    private bool streaming;
    private readonly DoubaoReplyTracker history = new();
    public DoubaoReply? HistoryUpdate { get; private set; }

    public PetTask Refresh(DateTimeOffset now, long cutoff)
    {
        HistoryUpdate = null;
        if (pending is null) { pending = Task.Run(Observe); return Disconnected("正在连接"); }
        if (!pending.IsCompleted) return Current(now);
        var sample = pending.Status == TaskStatus.RanToCompletion ? pending.Result : null;
        pending = Task.Run(Observe);
        if (sample is null || GetForegroundWindow() != sample.Window)
        {
            previous = null;
            lastChange = null;
            streaming = false;
            history.ResetObservation();
            return Disconnected(ForegroundMessage);
        }
        if (previous?.Window != sample.Window || !SameConversation(previous.Conversation, sample.Conversation))
        {
            previous = null;
            streaming = false;
            lastChange = null;
            history.ResetObservation();
        }
        else if (IsDoubao && previous.Conversation != sample.Conversation)
            history.ContinueConversation(HistoryKey(previous), HistoryKey(sample));

        var changed = previous is { } last && last.Fingerprint != sample.Fingerprint;
        if (IsDoubao)
            HistoryUpdate = history.Observe(HistoryKey(sample), sample.Browser, sample.IsReplying,
                previous?.IsReplying == true, changed, now, cutoff);
        var completed = streaming && !sample.IsReplying && (
            provider != Provider.GeminiWeb && previous?.IsReplying == true || !changed && lastChange is { } change && now - change >= QuietInterval);
        if (completed)
        {
            streaming = false;
            lastChange = null;
        }
        else if (sample.IsReplying || changed)
        {
            if (previous?.IsReplying != true || changed) lastChange = now;
            streaming = true;
        }
        previous = sample;
        return Current(now);
    }

    private bool SameConversation(string previous, string current)
    {
        if (previous == current) return true;
        var home = previous.TrimEnd('/');
        var conversation = current.TrimEnd('/');
        var homeSegment = IsDoubao ? "/chat" : "/app";
        return (provider == Provider.GeminiWeb || IsDoubao) && streaming && home.EndsWith(homeSegment, StringComparison.Ordinal) &&
            conversation.StartsWith(home + "/", StringComparison.Ordinal) && !conversation[(home.Length + 1)..].Contains('/');
    }

    private static string HistoryKey(Sample sample) => $"{sample.Browser}:{sample.Conversation}";

    public static PetTask HistoricalTask(DoubaoReply reply) => new(Doubao, reply.EventId,
        reply.Web ? "网页对话" : "客户端对话",
        new PetStatus(PetPhase.Done, "", reply.ActivityAt) { DoubaoReply = reply });

    private PetTask ChatTask(Sample sample, PetStatus status) =>
        new(Platform, sample.Browser ? "web-chat" : "desktop-chat",
            sample.Browser ? "网页对话" : "客户端对话", status);

    private PetTask Disconnected(string detail) => new(Platform, "connection", "", new PetStatus(PetPhase.Offline, detail));

    private PetTask Current(DateTimeOffset now)
    {
        if (previous is null || GetForegroundWindow() != previous.Window)
            return Disconnected(ForegroundMessage);
        var active = streaming && lastChange is { } change && (previous.IsReplying || now - change < QuietInterval);
        return ChatTask(previous, new PetStatus(active ? PetPhase.Working : PetPhase.Idle,
            active ? "正在回话" : "", active ? lastChange!.Value.ToUnixTimeMilliseconds() : 0));
    }

    private Sample? Observe()
    {
        try
        {
            var window = GetForegroundWindow();
            if (window == IntPtr.Zero || GetWindowThreadProcessId(window, out var pid) == 0) return null;
            using var app = Process.GetProcessById((int)pid);
            var browser = BrowserProcesses.Contains(app.ProcessName, StringComparer.OrdinalIgnoreCase);
            if (!browser && (!IsDoubao || !DesktopProcesses.Contains(app.ProcessName, StringComparer.OrdinalIgnoreCase))) return null;
            var root = AutomationElement.FromHandle(window);
            if (root is null) return null;
            var document = browser ? Walk(root, 300).FirstOrDefault(element => ChatUrl(element) is not null) : root;
            if (document is null) return null;
            var conversation = browser ? ChatUrl(document)?.AbsolutePath : null;
            if (browser && conversation is null) return null;
            var marker = Walk(document, IsDoubao ? 650 : 1000).FirstOrDefault(element => IsDoubao
                ? element.Current.AutomationId == "doc_editor" || element.Current.Name == "doc_editor"
                : IsWebComposer(element));
            if (marker is null) return null;
            var editor = IsDoubao ? marker : document;
            var replying = Walk(editor, IsDoubao ? 500 : 1000).Any(element => element.Current.ControlType == ControlType.Button &&
                !element.Current.IsOffscreen && ReplyLabels.Contains(element.Current.Name));
            var hash = new HashCode();
            int count = 0;
            foreach (var entry in Walk(editor, 500, newestFirst: true))
            {
                if (entry.Current.ControlType != ControlType.Text || entry.Current.IsOffscreen) continue;
                var text = entry.Current.Name;
                if (string.IsNullOrEmpty(text)) continue;
                hash.Add(text[..Math.Min(2048, text.Length)]);
                if (++count >= 40) break;
            }
            if (GetForegroundWindow() != window || browser && ChatUrl(document)?.AbsolutePath != conversation) return null;
            return new Sample(window, conversation ?? string.Join(",", editor.GetRuntimeId()), hash.ToHashCode(), browser, replying);
        }
        catch (Exception error) when (error is InvalidOperationException or ArgumentException or
                                      ElementNotAvailableException or COMException or System.ComponentModel.Win32Exception)
        { return null; }
    }

    private bool IsWebComposer(AutomationElement element)
    {
        var info = element.Current;
        if (info.ControlType != ControlType.Edit && info.ControlType != ControlType.Document) return false;
        var labels = new[] { info.Name.Trim(), info.HelpText.Trim() };
        return provider switch
        {
            Provider.DeepSeekWeb => info.AutomationId == "chat-input" ||
                labels.Any(label => label.Contains("DeepSeek", StringComparison.OrdinalIgnoreCase)),
            Provider.ChatGPTWeb => info.AutomationId == "prompt-textarea" ||
                labels.Intersect(["询问 ChatGPT", "询问任何问题", "问任何问题", "Ask ChatGPT", "Ask anything", "Message ChatGPT"]).Any(),
            Provider.GeminiWeb =>
                labels.Intersect(["为 Gemini 输入提示", "输入提示", "Enter a prompt for Gemini", "Ask Gemini", "Enter a prompt here"]).Any(),
            _ => false,
        };
    }

    private Uri? ChatUrl(AutomationElement element)
    {
        if (element.Current.ControlType != ControlType.Document || element.Current.IsOffscreen ||
            !element.TryGetCurrentPattern(ValuePattern.Pattern, out var pattern) ||
            !Uri.TryCreate(((ValuePattern)pattern).Current.Value, UriKind.Absolute, out var uri) ||
            uri.Scheme != Uri.UriSchemeHttps) return null;
        if (IsDoubao)
            return (uri.Host == "www.doubao.com" || uri.Host == "doubao.com") &&
                (uri.AbsolutePath == "/chat" || uri.AbsolutePath.StartsWith("/chat/", StringComparison.Ordinal)) ? uri : null;
        if (uri.Host != Site(provider)) return null;

        var path = uri.AbsolutePath.Trim('/').Split('/', StringSplitOptions.RemoveEmptyEntries).AsSpan();
        switch (provider)
        {
            case Provider.DeepSeekWeb:
                return path.IsEmpty || (path.Length == 4 && path[..3].SequenceEqual(new[] { "a", "chat", "s" })) ? uri : null;
            case Provider.ChatGPTWeb:
                if (path.Length >= 2 && path[0] == "g") path = path[2..];
                return path.IsEmpty || (path.Length == 2 && path[0] == "c") ? uri : null;
            case Provider.GeminiWeb:
                if (path.Length >= 3 && path[0] == "u" && int.TryParse(path[1], out _)) path = path[2..];
                return path.Length is 1 or 2 && path[0] == "app" ? uri : null;
            default:
                return null;
        }
    }

    private static IEnumerable<AutomationElement> Walk(AutomationElement root, int limit, bool newestFirst = false)
    {
        var pending = new Queue<AutomationElement>();
        pending.Enqueue(root);
        int visited = 0;
        var walker = TreeWalker.RawViewWalker;
        while (pending.TryDequeue(out var element) && visited < limit)
        {
            visited++;
            yield return element;
            for (var child = newestFirst ? walker.GetLastChild(element) : walker.GetFirstChild(element);
                 child is not null && visited + pending.Count < limit;
                 child = newestFirst ? walker.GetPreviousSibling(child) : walker.GetNextSibling(child)) pending.Enqueue(child);
        }
    }

    [DllImport("user32.dll")]
    private static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr window, out uint pid);
}
