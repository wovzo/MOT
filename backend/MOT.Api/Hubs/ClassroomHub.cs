using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Linq;
using System.Security.Claims;
using System.Threading.Tasks;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;
using Microsoft.EntityFrameworkCore;
using MOT.Application.Common.Interfaces;

namespace MOT.Api.Hubs;

public record VideoParticipantDto(
    string ConnectionId,
    Guid UserId,
    string Username,
    bool IsVideoOn,
    bool IsAudioOn);

public interface IClassroomVideoRoomTracker
{
    (List<VideoParticipantDto> ExistingParticipants, VideoParticipantDto Joined, List<string> ReplacedConnections)
        JoinRoom(string roomName, string connectionId, Guid userId, string username, bool isVideoOn, bool isAudioOn, int maxParticipants = 6);

    (string RoomName, VideoParticipantDto Participant)? RemoveConnection(string connectionId);
    VideoParticipantDto? LeaveRoom(string roomName, string connectionId);
    bool IsParticipantInRoom(string roomName, string connectionId);
    VideoParticipantDto? UpdateMediaState(string roomName, string connectionId, bool isVideoOn, bool isAudioOn);
}

public class ClassroomVideoRoomTracker : IClassroomVideoRoomTracker
{
    private readonly ConcurrentDictionary<string, ConcurrentDictionary<string, VideoParticipantDto>> _rooms =
        new(StringComparer.OrdinalIgnoreCase);
    private readonly object _lock = new();

    public (List<VideoParticipantDto> ExistingParticipants, VideoParticipantDto Joined, List<string> ReplacedConnections)
        JoinRoom(string roomName, string connectionId, Guid userId, string username, bool isVideoOn, bool isAudioOn, int maxParticipants = 6)
    {
        lock (_lock)
        {
            var room = _rooms.GetOrAdd(roomName, _ => new ConcurrentDictionary<string, VideoParticipantDto>());

            // Remove stale connections for the same user in this room (rejoin/reconnect)
            var replaced = room.Where(kvp => kvp.Value.UserId == userId && kvp.Key != connectionId)
                .Select(kvp => kvp.Key)
                .ToList();
            foreach (var oldConn in replaced)
            {
                room.TryRemove(oldConn, out _);
            }

            if (!room.ContainsKey(connectionId) && room.Count >= maxParticipants)
            {
                throw new HubException($"Video room '{roomName}' is full (max {maxParticipants} live video participants).");
            }

            var existing = room.Values.Where(p => p.ConnectionId != connectionId).ToList();
            var joined = new VideoParticipantDto(connectionId, userId, username, isVideoOn, isAudioOn);
            room[connectionId] = joined;

            return (existing, joined, replaced);
        }
    }

    public (string RoomName, VideoParticipantDto Participant)? RemoveConnection(string connectionId)
    {
        lock (_lock)
        {
            foreach (var kvp in _rooms)
            {
                if (kvp.Value.TryRemove(connectionId, out var removed))
                {
                    if (kvp.Value.IsEmpty)
                    {
                        _rooms.TryRemove(kvp.Key, out _);
                    }
                    return (kvp.Key, removed);
                }
            }
            return null;
        }
    }

    public VideoParticipantDto? LeaveRoom(string roomName, string connectionId)
    {
        lock (_lock)
        {
            if (_rooms.TryGetValue(roomName, out var room) && room.TryRemove(connectionId, out var removed))
            {
                if (room.IsEmpty)
                {
                    _rooms.TryRemove(roomName, out _);
                }
                return removed;
            }
            return null;
        }
    }

    public bool IsParticipantInRoom(string roomName, string connectionId)
    {
        return _rooms.TryGetValue(roomName, out var room) && room.ContainsKey(connectionId);
    }

    public VideoParticipantDto? UpdateMediaState(string roomName, string connectionId, bool isVideoOn, bool isAudioOn)
    {
        lock (_lock)
        {
            if (_rooms.TryGetValue(roomName, out var room) && room.TryGetValue(connectionId, out var current))
            {
                var updated = current with { IsVideoOn = isVideoOn, IsAudioOn = isAudioOn };
                room[connectionId] = updated;
                return updated;
            }
            return null;
        }
    }
}

[Authorize]
public class ClassroomHub : Hub
{
    public const int MaxVideoParticipants = 6;
    private readonly IClassroomVideoRoomTracker _tracker;
    private readonly IAppDbContext _dbContext;

    public ClassroomHub(IClassroomVideoRoomTracker tracker, IAppDbContext dbContext)
    {
        _tracker = tracker;
        _dbContext = dbContext;
    }

    private static string GroupKey(string roomName) => $"video:{roomName.Trim().ToLowerInvariant()}";

    private Guid GetAuthenticatedUserId()
    {
        var userIdStr = Context.User?.FindFirstValue(ClaimTypes.NameIdentifier)
                        ?? Context.User?.FindFirstValue("sub");
        if (string.IsNullOrWhiteSpace(userIdStr) || !Guid.TryParse(userIdStr, out var userId))
        {
            throw new HubException("Unauthorized: valid user identity required.");
        }
        return userId;
    }

    public async Task<List<VideoParticipantDto>> JoinVideoRoom(string roomName, bool isVideoOn, bool isAudioOn)
    {
        if (string.IsNullOrWhiteSpace(roomName))
            throw new HubException("Room name is required.");

        var normalizedRoom = roomName.Trim();
        var userId = GetAuthenticatedUserId();

        var user = await _dbContext.Users.AsNoTracking()
            .FirstOrDefaultAsync(u => u.Id == userId);
        var username = user?.DisplayName ?? "Scholar";

        var (existing, joined, replaced) = _tracker.JoinRoom(
            normalizedRoom, Context.ConnectionId, userId, username, isVideoOn, isAudioOn, MaxVideoParticipants);

        var group = GroupKey(normalizedRoom);
        foreach (var oldConn in replaced)
        {
            await Groups.RemoveFromGroupAsync(oldConn, group);
            await Clients.Group(group).SendAsync("ParticipantLeft", oldConn);
        }

        await Groups.AddToGroupAsync(Context.ConnectionId, group);
        await Clients.OthersInGroup(group).SendAsync("ParticipantJoined", joined);

        return existing;
    }

    public async Task LeaveVideoRoom(string roomName)
    {
        if (string.IsNullOrWhiteSpace(roomName)) return;
        var normalizedRoom = roomName.Trim();
        var removed = _tracker.LeaveRoom(normalizedRoom, Context.ConnectionId);
        var group = GroupKey(normalizedRoom);
        await Groups.RemoveFromGroupAsync(Context.ConnectionId, group);
        if (removed != null)
        {
            await Clients.OthersInGroup(group).SendAsync("ParticipantLeft", Context.ConnectionId);
        }
    }

    public async Task UpdateMediaState(string roomName, bool isVideoOn, bool isAudioOn)
    {
        if (string.IsNullOrWhiteSpace(roomName))
            throw new HubException("Room name is required.");
        GetAuthenticatedUserId();

        var normalizedRoom = roomName.Trim();
        if (!_tracker.IsParticipantInRoom(normalizedRoom, Context.ConnectionId))
            throw new HubException("You are not a participant in this video room.");

        var updated = _tracker.UpdateMediaState(normalizedRoom, Context.ConnectionId, isVideoOn, isAudioOn);
        if (updated != null)
        {
            await Clients.OthersInGroup(GroupKey(normalizedRoom))
                .SendAsync("ParticipantMediaUpdated", updated);
        }
    }

    public async Task SendOffer(string roomName, string targetConnectionId, string sdp, string type)
    {
        ValidateSignaling(roomName, targetConnectionId, sdp);
        var normalizedRoom = roomName.Trim();
        await Clients.Client(targetConnectionId).SendAsync(
            "ReceiveOffer",
            Context.ConnectionId,
            sdp,
            type);
    }

    public async Task SendAnswer(string roomName, string targetConnectionId, string sdp, string type)
    {
        ValidateSignaling(roomName, targetConnectionId, sdp);
        await Clients.Client(targetConnectionId).SendAsync(
            "ReceiveAnswer",
            Context.ConnectionId,
            sdp,
            type);
    }

    public async Task SendIceCandidate(string roomName, string targetConnectionId, string candidate, string sdpMid, int sdpMLineIndex)
    {
        ValidateSignaling(roomName, targetConnectionId, candidate);
        await Clients.Client(targetConnectionId).SendAsync(
            "ReceiveIceCandidate",
            Context.ConnectionId,
            candidate,
            sdpMid,
            sdpMLineIndex);
    }

    private void ValidateSignaling(string roomName, string targetConnectionId, string payload)
    {
        GetAuthenticatedUserId();
        if (string.IsNullOrWhiteSpace(roomName) || string.IsNullOrWhiteSpace(targetConnectionId) || string.IsNullOrWhiteSpace(payload))
            throw new HubException("Invalid signaling message.");

        var normalizedRoom = roomName.Trim();
        if (!_tracker.IsParticipantInRoom(normalizedRoom, Context.ConnectionId))
            throw new HubException("Sender does not belong to the requested video room.");
        if (!_tracker.IsParticipantInRoom(normalizedRoom, targetConnectionId))
            throw new HubException("Target participant does not belong to the requested video room.");
    }

    public override async Task OnDisconnectedAsync(Exception? exception)
    {
        var removed = _tracker.RemoveConnection(Context.ConnectionId);
        if (removed.HasValue)
        {
            await Clients.OthersInGroup(GroupKey(removed.Value.RoomName))
                .SendAsync("ParticipantLeft", Context.ConnectionId);
        }
        await base.OnDisconnectedAsync(exception);
    }
}
