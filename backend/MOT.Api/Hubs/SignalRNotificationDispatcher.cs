using System;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.AspNetCore.SignalR;
using MOT.Application.Notifications;

namespace MOT.Api.Hubs;

public class SignalRNotificationDispatcher : INotificationRealtimeDispatcher
{
    private readonly IHubContext<ClassroomHub> _hubContext;

    public SignalRNotificationDispatcher(IHubContext<ClassroomHub> hubContext)
    {
        _hubContext = hubContext;
    }

    private static string UserGroupKey(Guid userId) => $"user_{userId}";

    public async Task DispatchToUserAsync(
        Guid recipientUserId,
        NotificationDto notification,
        int unreadCount,
        CancellationToken ct = default)
    {
        var group = UserGroupKey(recipientUserId);
        await _hubContext.Clients.Group(group).SendAsync("NotificationReceived", notification, ct);
        await _hubContext.Clients.Group(group).SendAsync("UnreadCountUpdated", unreadCount, ct);
    }

    public async Task DispatchUnreadCountAsync(Guid recipientUserId, int unreadCount, CancellationToken ct = default)
    {
        await _hubContext.Clients.Group(UserGroupKey(recipientUserId))
            .SendAsync("UnreadCountUpdated", unreadCount, ct);
    }
}
