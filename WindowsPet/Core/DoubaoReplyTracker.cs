using System.Text.Json.Serialization;

namespace HuaYaoPet;

public sealed record DoubaoReply(long ActivityAt, bool Web, Guid? Id = null, bool? Ended = null)
{
    [JsonIgnore]
    public string Label => Ended == true ? "回复已结束" : "观察到对话活动";
    [JsonIgnore]
    public string EventId => Id?.ToString() ?? $"{Web}-{ActivityAt}";
}

public sealed class DoubaoReplyTracker
{
    private readonly Dictionary<string, DoubaoReply> recent = new(StringComparer.Ordinal);
    private DateTimeOffset? stopMissingSince;

    public void ResetObservation() => stopMissingSince = null;

    public void ContinueConversation(string previous, string current)
    {
        if (recent.Remove(previous, out var record)) recent[current] = record;
    }

    public DoubaoReply? Observe(string conversation, bool web, bool replying, bool wasReplying,
        bool changed, DateTimeOffset now, long cutoff)
    {
        var ageLimit = Math.Max(cutoff, now.AddMinutes(-30).ToUnixTimeMilliseconds());
        foreach (var key in recent.Where(pair => pair.Value.ActivityAt <= ageLimit).Select(pair => pair.Key).ToArray())
            recent.Remove(key);

        if (replying) stopMissingSince = null;
        else if (wasReplying || stopMissingSince.HasValue && changed) stopMissingSince = now;

        recent.TryGetValue(conversation, out var current);
        if ((replying || changed) && (current is null || current.Ended == true && replying))
        {
            current = new DoubaoReply(now.ToUnixTimeMilliseconds(), web, Guid.NewGuid(), false);
            recent[conversation] = current;
            if (recent.Count > 32)
                recent.Remove(recent.MinBy(pair => pair.Value.ActivityAt).Key);
            return current;
        }

        if (current is { Ended: not true } && stopMissingSince is { } since &&
            !replying && !changed && now - since >= TimeSpan.FromSeconds(2))
        {
            stopMissingSince = null;
            current = current with { Ended = true };
            recent[conversation] = current;
            return current;
        }
        return null;
    }
}
