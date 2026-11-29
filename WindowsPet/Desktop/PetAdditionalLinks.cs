using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Windows;
using System.Windows.Controls;

namespace HuaYaoPet;

internal sealed partial class PetWindow
{
    private readonly CompanionHooks hooks = CompanionHooks.ForCurrentUser();
    private readonly Dictionary<ChatActivityReader.Provider, ChatActivityReader> chatReaders =
        Enum.GetValues<ChatActivityReader.Provider>().ToDictionary(platform => platform, platform => new ChatActivityReader(platform));
    private bool AnyLinkEnabled => prefs.Link || prefs.CodexLink || prefs.WorkBuddyLink ||
        prefs.TraeLink || prefs.AntigravityLink || chatReaders.Keys.Any(ChatLinkEnabled);

    private bool ChatLinkEnabled(ChatActivityReader.Provider platform) => platform switch
    {
        ChatActivityReader.Provider.Doubao => prefs.DoubaoLink,
        ChatActivityReader.Provider.DeepSeekWeb => prefs.DeepSeekWebLink,
        ChatActivityReader.Provider.ChatGPTWeb => prefs.ChatGPTWebLink,
        ChatActivityReader.Provider.GeminiWeb => prefs.GeminiWebLink,
        _ => false,
    };

    private void AddAdditionalLinks(ContextMenu menu)
    {
        Add(menu, prefs.TraeLink ? "移除 TRAE 联动…" : "配置 TRAE 联动…", () => ConfigureHook("TRAE", prefs.TraeLink));
        Add(menu, prefs.AntigravityLink ? "移除 Antigravity 联动…" : "配置 Antigravity 联动…",
            () => ConfigureHook("Antigravity", prefs.AntigravityLink));
        foreach (var platform in chatReaders.Keys)
            AddChatLink(menu, ChatActivityReader.DisplayName(platform), ChatLinkEnabled(platform), () => ToggleChatLink(platform));
    }

    private void AddChatLink(ContextMenu menu, string platform, bool enabled, Action toggle)
    {
        var task = companionTasks.FirstOrDefault(item => item.Platform == platform);
        var label = !enabled ? $"联动 {platform}" : task is null ? $"{platform} · 正在连接" : $"{platform} · {TaskLabel(task)}";
        Add(menu, label, toggle, enabled);
    }

    private void ConfigureHook(string platform, bool remove)
    {
        if (!remove && System.Windows.MessageBox.Show(this,
                $"在 {platform} 的用户配置中添加花妖桌宠的任务状态 Hook。现有其他 Hook 会保留。",
                $"配置 {platform} 联动", MessageBoxButton.OKCancel, MessageBoxImage.Question) != MessageBoxResult.OK)
            return;
        try
        {
            if (remove) hooks.Uninstall(platform);
            else hooks.Install(platform, Environment.ProcessPath ?? throw new IOException("找不到桌宠程序路径。"));
            if (platform == "TRAE") prefs.TraeLink = !remove;
            else prefs.AntigravityLink = !remove;
            prefs.Save();
            RefreshLinks();
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or JsonException)
        {
            System.Windows.MessageBox.Show(this, error.Message, $"无法更新 {platform} 联动", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }

    private void ToggleChatLink(ChatActivityReader.Provider platform)
    {
        var enabled = ChatLinkEnabled(platform);
        var name = ChatActivityReader.DisplayName(platform);
        if (!enabled && System.Windows.MessageBox.Show(this,
                $"{ChatActivityReader.Site(platform)} 的对话在前台时，桌宠通过 Windows UI 自动化检查回复控件和对话内容变化。对话文字仅在本机内存中用于比较。",
                $"开启 {name} 联动", MessageBoxButton.OKCancel, MessageBoxImage.Question) != MessageBoxResult.OK)
            return;

        switch (platform)
        {
            case ChatActivityReader.Provider.Doubao: prefs.DoubaoLink = !enabled; break;
            case ChatActivityReader.Provider.DeepSeekWeb: prefs.DeepSeekWebLink = !enabled; break;
            case ChatActivityReader.Provider.ChatGPTWeb: prefs.ChatGPTWebLink = !enabled; break;
            case ChatActivityReader.Provider.GeminiWeb: prefs.GeminiWebLink = !enabled; break;
        }
        if (enabled) chatReaders[platform] = new ChatActivityReader(platform);
        prefs.Save();
        RefreshLinks();
    }
}
