using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using MOT.Application.Common.Interfaces;
using MOT.Domain.Entities;

namespace MOT.Application.Notifications;

public class GetNotificationsQuery : IRequest<PagedNotificationsDto>
{
    public int Page { get; set; } = 1;
    public int PageSize { get; set; } = 20;
    public bool UnreadOnly { get; set; } = false;
}

public class GetUnreadNotificationCountQuery : IRequest<int> { }

public class MarkNotificationReadCommand : IRequest<NotificationDto>
{
    public Guid NotificationId { get; set; }
}

public class MarkAllNotificationsReadCommand : IRequest<int> { }

public class DeleteNotificationCommand : IRequest<Unit>
{
    public Guid NotificationId { get; set; }
}

public class DeleteAllNotificationsCommand : IRequest<Unit> { }

public class GetNotificationPreferencesQuery : IRequest<NotificationPreferenceDto> { }

public class UpdateNotificationPreferencesCommand : IRequest<NotificationPreferenceDto>
{
    public bool MasterEnabled { get; set; } = true;
    public bool FriendsEnabled { get; set; } = true;
    public bool GroupsEnabled { get; set; } = true;
    public bool TasksEnabled { get; set; } = true;
    public bool ExamsEnabled { get; set; } = true;
    public bool RevisionsEnabled { get; set; } = true;
    public bool StudyRemindersEnabled { get; set; } = true;
    public int TimeZoneOffsetMinutes { get; set; } = 0;
    public int TaskReminderMinutesBefore { get; set; } = 60;
    public int ExamReminderDaysBefore { get; set; } = 3;
    public int DailyStudyReminderHourLocal { get; set; } = 19;
}

public class UpdateNotificationPreferencesCommandValidator : AbstractValidator<UpdateNotificationPreferencesCommand>
{
    public UpdateNotificationPreferencesCommandValidator()
    {
        RuleFor(x => x.TimeZoneOffsetMinutes).InclusiveBetween(-720, 840);
        RuleFor(x => x.TaskReminderMinutesBefore).InclusiveBetween(5, 1440);
        RuleFor(x => x.ExamReminderDaysBefore).InclusiveBetween(1, 30);
        RuleFor(x => x.DailyStudyReminderHourLocal).InclusiveBetween(0, 23);
    }
}

public class NotificationHandlers :
    IRequestHandler<GetNotificationsQuery, PagedNotificationsDto>,
    IRequestHandler<GetUnreadNotificationCountQuery, int>,
    IRequestHandler<MarkNotificationReadCommand, NotificationDto>,
    IRequestHandler<MarkAllNotificationsReadCommand, int>,
    IRequestHandler<DeleteNotificationCommand, Unit>,
    IRequestHandler<DeleteAllNotificationsCommand, Unit>,
    IRequestHandler<GetNotificationPreferencesQuery, NotificationPreferenceDto>,
    IRequestHandler<UpdateNotificationPreferencesCommand, NotificationPreferenceDto>
{
    private readonly IAppDbContext _context;
    private readonly ICurrentUserService _currentUserService;
    private readonly INotificationRealtimeDispatcher? _realtimeDispatcher;

    public NotificationHandlers(
        IAppDbContext context,
        ICurrentUserService currentUserService,
        INotificationRealtimeDispatcher? realtimeDispatcher = null)
    {
        _context = context;
        _currentUserService = currentUserService;
        _realtimeDispatcher = realtimeDispatcher;
    }

    private Guid GetUserId()
    {
        var userIdStr = _currentUserService.UserId ?? throw new UnauthorizedAccessException();
        if (!Guid.TryParse(userIdStr, out var userId))
            throw new UnauthorizedAccessException();
        return userId;
    }

    public async Task<PagedNotificationsDto> Handle(GetNotificationsQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var now = DateTime.UtcNow;
        var page = Math.Max(1, request.Page);
        var pageSize = Math.Clamp(request.PageSize, 1, 50);

        var baseQuery = _context.Notifications
            .AsNoTracking()
            .Where(n => n.RecipientUserId == userId && (n.ExpiresAt == null || n.ExpiresAt > now));

        var unreadCount = await baseQuery.CountAsync(n => !n.IsRead, cancellationToken);
        var filtered = request.UnreadOnly ? baseQuery.Where(n => !n.IsRead) : baseQuery;
        var totalCount = await filtered.CountAsync(cancellationToken);

        var items = await filtered
            .OrderByDescending(n => n.CreatedAt)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .ToListAsync(cancellationToken);

        return new PagedNotificationsDto(
            items.Select(n => n.ToDto()).ToList(),
            page,
            pageSize,
            totalCount,
            unreadCount,
            page * pageSize < totalCount);
    }

    public async Task<int> Handle(GetUnreadNotificationCountQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var now = DateTime.UtcNow;
        return await _context.Notifications
            .AsNoTracking()
            .CountAsync(n => n.RecipientUserId == userId && !n.IsRead && (n.ExpiresAt == null || n.ExpiresAt > now), cancellationToken);
    }

    public async Task<NotificationDto> Handle(MarkNotificationReadCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var entity = await _context.Notifications
            .FirstOrDefaultAsync(n => n.Id == request.NotificationId && n.RecipientUserId == userId, cancellationToken)
            ?? throw new KeyNotFoundException("Notification not found.");

        if (!entity.IsRead)
        {
            entity.IsRead = true;
            entity.ReadAt = DateTime.UtcNow;
            await _context.SaveChangesAsync(cancellationToken);

            if (_realtimeDispatcher != null)
            {
                var unread = await Handle(new GetUnreadNotificationCountQuery(), cancellationToken);
                await _realtimeDispatcher.DispatchUnreadCountAsync(userId, unread, cancellationToken);
            }
        }

        return entity.ToDto();
    }

    public async Task<int> Handle(MarkAllNotificationsReadCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var unreadItems = await _context.Notifications
            .Where(n => n.RecipientUserId == userId && !n.IsRead)
            .ToListAsync(cancellationToken);

        var now = DateTime.UtcNow;
        foreach (var item in unreadItems)
        {
            item.IsRead = true;
            item.ReadAt = now;
        }

        if (unreadItems.Count > 0)
        {
            await _context.SaveChangesAsync(cancellationToken);
            if (_realtimeDispatcher != null)
            {
                await _realtimeDispatcher.DispatchUnreadCountAsync(userId, 0, cancellationToken);
            }
        }

        return unreadItems.Count;
    }

    public async Task<Unit> Handle(DeleteNotificationCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var entity = await _context.Notifications
            .FirstOrDefaultAsync(n => n.Id == request.NotificationId && n.RecipientUserId == userId, cancellationToken)
            ?? throw new KeyNotFoundException("Notification not found.");

        _context.Notifications.Remove(entity);
        await _context.SaveChangesAsync(cancellationToken);

        if (_realtimeDispatcher != null)
        {
            var unread = await Handle(new GetUnreadNotificationCountQuery(), cancellationToken);
            await _realtimeDispatcher.DispatchUnreadCountAsync(userId, unread, cancellationToken);
        }

        return Unit.Value;
    }

    public async Task<Unit> Handle(DeleteAllNotificationsCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var items = await _context.Notifications
            .Where(n => n.RecipientUserId == userId)
            .ToListAsync(cancellationToken);

        if (items.Count > 0)
        {
            _context.Notifications.RemoveRange(items);
            await _context.SaveChangesAsync(cancellationToken);
            if (_realtimeDispatcher != null)
            {
                await _realtimeDispatcher.DispatchUnreadCountAsync(userId, 0, cancellationToken);
            }
        }

        return Unit.Value;
    }

    public async Task<NotificationPreferenceDto> Handle(GetNotificationPreferencesQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var pref = await _context.NotificationPreferences
            .AsNoTracking()
            .FirstOrDefaultAsync(p => p.UserId == userId, cancellationToken);

        return pref?.ToDto() ?? new NotificationPreferenceDto(true, true, true, true, true, true, true, 0, 60, 3, 19);
    }

    public async Task<NotificationPreferenceDto> Handle(UpdateNotificationPreferencesCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var pref = await _context.NotificationPreferences
            .FirstOrDefaultAsync(p => p.UserId == userId, cancellationToken);

        if (pref == null)
        {
            pref = new NotificationPreference { UserId = userId };
            _context.NotificationPreferences.Add(pref);
        }

        pref.MasterEnabled = request.MasterEnabled;
        pref.FriendsEnabled = request.FriendsEnabled;
        pref.GroupsEnabled = request.GroupsEnabled;
        pref.TasksEnabled = request.TasksEnabled;
        pref.ExamsEnabled = request.ExamsEnabled;
        pref.RevisionsEnabled = request.RevisionsEnabled;
        pref.StudyRemindersEnabled = request.StudyRemindersEnabled;
        pref.TimeZoneOffsetMinutes = request.TimeZoneOffsetMinutes;
        pref.TaskReminderMinutesBefore = request.TaskReminderMinutesBefore;
        pref.ExamReminderDaysBefore = request.ExamReminderDaysBefore;
        pref.DailyStudyReminderHourLocal = request.DailyStudyReminderHourLocal;
        pref.UpdatedAt = DateTime.UtcNow;

        await _context.SaveChangesAsync(cancellationToken);
        return pref.ToDto();
    }
}
