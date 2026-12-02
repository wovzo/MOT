using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Linq;

namespace MOT.Api.Hubs;

public record UserPresenceDto(
    Guid UserId,
    bool IsOnline,
    string ActivityState, // Offline, Online, InStudySession, InGroupStudyRoom, InLiveVideo
    Guid? ActiveGroupId,
    DateTime LastSeenUtc);

public interface ISocialPresenceTracker
{
    UserPresenceDto AddConnection(Guid userId, string connectionId, string activityState = "Online", Guid? groupId = null);
    UserPresenceDto? UpdateState(Guid userId, string connectionId, string activityState, Guid? groupId = null);
    void Heartbeat(Guid userId, string connectionId);
    (Guid UserId, UserPresenceDto Presence)? RemoveConnection(string connectionId);
    UserPresenceDto GetPresence(Guid userId);
    List<UserPresenceDto> GetPresences(IEnumerable<Guid> userIds);
    int CleanupStaleConnections(TimeSpan maxAge);
}

public class SocialPresenceTracker : ISocialPresenceTracker
{
    private sealed record ConnectionState(string ActivityState, Guid? GroupId, DateTime LastSeenUtc);

    private readonly ConcurrentDictionary<Guid, ConcurrentDictionary<string, ConnectionState>> _userConnections = new();
    private readonly ConcurrentDictionary<string, Guid> _connectionToUser = new();
    private readonly object _lock = new();

    private static int StatePriority(string state) => state switch
    {
        "InLiveVideo" => 4,
        "InGroupStudyRoom" => 3,
        "InStudySession" => 2,
        "Online" => 1,
        _ => 0
    };

    private UserPresenceDto ComputeAggregate(Guid userId)
    {
        if (!_userConnections.TryGetValue(userId, out var conns) || conns.IsEmpty)
        {
            return new UserPresenceDto(userId, false, "Offline", null, DateTime.UtcNow);
        }

        var best = conns.Values
            .OrderByDescending(c => StatePriority(c.ActivityState))
            .ThenByDescending(c => c.LastSeenUtc)
            .First();

        return new UserPresenceDto(
            userId,
            true,
            best.ActivityState,
            best.GroupId,
            conns.Values.Max(c => c.LastSeenUtc));
    }

    public UserPresenceDto AddConnection(Guid userId, string connectionId, string activityState = "Online", Guid? groupId = null)
    {
        lock (_lock)
        {
            var conns = _userConnections.GetOrAdd(userId, _ => new ConcurrentDictionary<string, ConnectionState>());
            conns[connectionId] = new ConnectionState(activityState, groupId, DateTime.UtcNow);
            _connectionToUser[connectionId] = userId;
            return ComputeAggregate(userId);
        }
    }

    public UserPresenceDto? UpdateState(Guid userId, string connectionId, string activityState, Guid? groupId = null)
    {
        lock (_lock)
        {
            if (!_userConnections.TryGetValue(userId, out var conns))
                return null;
            conns[connectionId] = new ConnectionState(activityState, groupId, DateTime.UtcNow);
            _connectionToUser[connectionId] = userId;
            return ComputeAggregate(userId);
        }
    }

    public void Heartbeat(Guid userId, string connectionId)
    {
        lock (_lock)
        {
            if (_userConnections.TryGetValue(userId, out var conns) &&
                conns.TryGetValue(connectionId, out var existing))
            {
                conns[connectionId] = existing with { LastSeenUtc = DateTime.UtcNow };
            }
        }
    }

    public (Guid UserId, UserPresenceDto Presence)? RemoveConnection(string connectionId)
    {
        lock (_lock)
        {
            if (!_connectionToUser.TryRemove(connectionId, out var userId))
                return null;

            if (_userConnections.TryGetValue(userId, out var conns))
            {
                conns.TryRemove(connectionId, out _);
                if (conns.IsEmpty)
                {
                    _userConnections.TryRemove(userId, out _);
                }
            }

            return (userId, ComputeAggregate(userId));
        }
    }

    public UserPresenceDto GetPresence(Guid userId)
    {
        lock (_lock)
        {
            return ComputeAggregate(userId);
        }
    }

    public List<UserPresenceDto> GetPresences(IEnumerable<Guid> userIds)
    {
        lock (_lock)
        {
            return userIds.Distinct().Select(ComputeAggregate).ToList();
        }
    }

    public int CleanupStaleConnections(TimeSpan maxAge)
    {
        var cutoff = DateTime.UtcNow - maxAge;
        var removed = 0;
        lock (_lock)
        {
            foreach (var userEntry in _userConnections.ToList())
            {
                foreach (var connEntry in userEntry.Value.ToList())
                {
                    if (connEntry.Value.LastSeenUtc < cutoff)
                    {
                        if (userEntry.Value.TryRemove(connEntry.Key, out _))
                        {
                            _connectionToUser.TryRemove(connEntry.Key, out _);
                            removed++;
                        }
                    }
                }
                if (userEntry.Value.IsEmpty)
                {
                    _userConnections.TryRemove(userEntry.Key, out _);
                }
            }
        }
        return removed;
    }
}
