using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.EntityFrameworkCore;
using MOT.Application.Common.Interfaces;
using MOT.Domain.Entities;

namespace MOT.Application.Notifications;

public record NotificationDto(
    Guid Id,
    string Category,
    string NotificationType,
    string Title,
    string Message,
    Guid? RelatedEntityId,
    string? RelatedEntityType,
    string? MetadataJson,
    bool IsRead,
    DateTime? ReadAt,
    DateTime? ExpiresAt,
    DateTime CreatedAt);

public record PagedNotificationsDto(
    List<NotificationDto> Items,
    int Page,
    int PageSize,
    int TotalCount,
    int UnreadCount,
    bool HasMore);

public record NotificationPreferenceDto(
    bool MasterEnabled,
    bool FriendsEnabled,
    bool GroupsEnabled,
    bool TasksEnabled,
    bool ExamsEnabled,
    bool RevisionsEnabled,
    bool StudyRemindersEnabled,
    int TimeZoneOffsetMinutes,
    int TaskReminderMinutesBefore,
    int ExamReminderDaysBefore,
    int DailyStudyReminderHourLocal);

public record CreateNotificationRequest(
    Guid RecipientUserId,
    string Category,
    string NotificationType,
    string Title,
    string Message,
    Guid? RelatedEntityId = null,
    string? RelatedEntityType = null,
    string? MetadataJson = null,
    string? DeduplicationKey = null,
    DateTime? ExpiresAt = null);

public interface INotificationRealtimeDispatcher
{
    Task DispatchToUserAsync(Guid recipientUserId, NotificationDto notification, int unreadCount, CancellationToken ct = default);
    Task DispatchUnreadCountAsync(Guid recipientUserId, int unreadCount, CancellationToken ct = default);
}

public interface INotificationService
{
    Task<NotificationDto?> TryCreateNotificationAsync(CreateNotificationRequest request, CancellationToken ct = default);
}

public class NotificationService : INotificationService
{
    private readonly IAppDbContext _context;
    private readonly INotificationRealtimeDispatcher? _realtimeDispatcher;

    public NotificationService(IAppDbContext context, INotificationRealtimeDispatcher? realtimeDispatcher = null)
    {
        _context = context;
        _realtimeDispatcher = realtimeDispatcher;
    }

    public static bool IsCategoryEnabled(NotificationPreference? pref, string category)
    {
        if (pref == null) return true;
        if (!pref.MasterEnabled) return false;
        return category switch
        {
            "Friends" => pref.FriendsEnabled,
            "Groups" => pref.GroupsEnabled,
            "Tasks" => pref.TasksEnabled,
            "Exams" => pref.ExamsEnabled,
            "Revisions" => pref.RevisionsEnabled,
            "Study" => pref.StudyRemindersEnabled,
            _ => true
        };
    }

    public async Task<NotificationDto?> TryCreateNotificationAsync(CreateNotificationRequest request, CancellationToken ct = default)
    {
        if (_context.Notifications == null) return null;

        if (_context.NotificationPreferences != null)
        {
            var pref = await _context.NotificationPreferences
                .AsNoTracking()
                .FirstOrDefaultAsync(p => p.UserId == request.RecipientUserId, ct);
            if (!IsCategoryEnabled(pref, request.Category))
                return null;
        }

        if (!string.IsNullOrWhiteSpace(request.DeduplicationKey))
        {
            var exists = await _context.Notifications.AnyAsync(
                n => n.RecipientUserId == request.RecipientUserId && n.DeduplicationKey == request.DeduplicationKey,
                ct);
            if (exists) return null;
        }

        var entity = new AppNotification
        {
            RecipientUserId = request.RecipientUserId,
            Category = request.Category,
            NotificationType = request.NotificationType,
            Title = request.Title.Length > 160 ? request.Title[..160] : request.Title,
            Message = request.Message.Length > 500 ? request.Message[..500] : request.Message,
            RelatedEntityId = request.RelatedEntityId,
            RelatedEntityType = request.RelatedEntityType,
            MetadataJson = request.MetadataJson,
            DeduplicationKey = request.DeduplicationKey,
            ExpiresAt = request.ExpiresAt,
            IsRead = false,
            CreatedAt = DateTime.UtcNow
        };

        _context.Notifications.Add(entity);
        await _context.SaveChangesAsync(ct);

        var now = DateTime.UtcNow;
        var unreadCount = await _context.Notifications.CountAsync(
            n => n.RecipientUserId == request.RecipientUserId && !n.IsRead && (n.ExpiresAt == null || n.ExpiresAt > now),
            ct);

        var dto = entity.ToDto();
        if (_realtimeDispatcher != null)
        {
            try
            {
                await _realtimeDispatcher.DispatchToUserAsync(request.RecipientUserId, dto, unreadCount, ct);
            }
            catch
            {
                // Non-fatal: notification is persisted in DB for offline/reconnect retrieval.
            }
        }

        return dto;
    }
}

public static class NotificationExtensions
{
    public static NotificationDto ToDto(this AppNotification n) => new(
        n.Id,
        n.Category,
        n.NotificationType,
        n.Title,
        n.Message,
        n.RelatedEntityId,
        n.RelatedEntityType,
        n.MetadataJson,
        n.IsRead,
        n.ReadAt,
        n.ExpiresAt,
        n.CreatedAt);

    public static NotificationPreferenceDto ToDto(this NotificationPreference p) => new(
        p.MasterEnabled,
        p.FriendsEnabled,
        p.GroupsEnabled,
        p.TasksEnabled,
        p.ExamsEnabled,
        p.RevisionsEnabled,
        p.StudyRemindersEnabled,
        p.TimeZoneOffsetMinutes,
        p.TaskReminderMinutesBefore,
        p.ExamReminderDaysBefore,
        p.DailyStudyReminderHourLocal);
}
