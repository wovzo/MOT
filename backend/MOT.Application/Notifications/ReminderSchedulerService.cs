using System;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.EntityFrameworkCore;
using MOT.Application.Common.Interfaces;

namespace MOT.Application.Notifications;

public class ReminderSchedulerService
{
    private readonly IAppDbContext _context;
    private readonly INotificationService _notificationService;

    public ReminderSchedulerService(IAppDbContext context, INotificationService notificationService)
    {
        _context = context;
        _notificationService = notificationService;
    }

    public async Task<int> RunCycleAsync(DateTime? utcNowOverride = null, CancellationToken ct = default)
    {
        var nowUtc = utcNowOverride ?? DateTime.UtcNow;
        int createdCount = 0;

        var prefsByUser = _context.NotificationPreferences != null
            ? await _context.NotificationPreferences.AsNoTracking().ToDictionaryAsync(p => p.UserId, ct)
            : new System.Collections.Generic.Dictionary<Guid, MOT.Domain.Entities.NotificationPreference>();

        // 1. Tasks Due Soon & Overdue
        if (_context.Tasks != null)
        {
            var pendingTasks = await _context.Tasks
                .AsNoTracking()
                .Where(t => !t.IsCompleted && t.DueDate != null)
                .ToListAsync(ct);

            foreach (var task in pendingTasks)
            {
                prefsByUser.TryGetValue(task.UserId, out var pref);
                var minsBefore = pref?.TaskReminderMinutesBefore ?? 60;
                var dueUtc = task.DueDate!.Value;

                if (dueUtc > nowUtc && dueUtc <= nowUtc.AddMinutes(minsBefore))
                {
                    var res = await _notificationService.TryCreateNotificationAsync(new CreateNotificationRequest(
                        RecipientUserId: task.UserId,
                        Category: "Tasks",
                        NotificationType: "TaskDueSoon",
                        Title: "Task Due Soon",
                        Message: $"\"{task.Title}\" is due soon.",
                        RelatedEntityId: task.Id,
                        RelatedEntityType: "DailyTask",
                        DeduplicationKey: $"task_due_soon_{task.Id}_{dueUtc:yyyyMMddHHmm}",
                        ExpiresAt: dueUtc.AddHours(24)), ct);
                    if (res != null) createdCount++;
                }
                else if (dueUtc <= nowUtc)
                {
                    var res = await _notificationService.TryCreateNotificationAsync(new CreateNotificationRequest(
                        RecipientUserId: task.UserId,
                        Category: "Tasks",
                        NotificationType: "TaskOverdue",
                        Title: "Task Overdue",
                        Message: $"\"{task.Title}\" is overdue.",
                        RelatedEntityId: task.Id,
                        RelatedEntityType: "DailyTask",
                        DeduplicationKey: $"task_overdue_{task.Id}_{dueUtc:yyyyMMdd}",
                        ExpiresAt: nowUtc.AddDays(7)), ct);
                    if (res != null) createdCount++;
                }
            }
        }

        // 2. Exams Approaching
        if (_context.Exams != null)
        {
            var exams = await _context.Exams
                .AsNoTracking()
                .Where(e => !e.IsCompleted)
                .ToListAsync(ct);

            foreach (var exam in exams)
            {
                prefsByUser.TryGetValue(exam.UserId, out var pref);
                var offset = pref?.TimeZoneOffsetMinutes ?? 0;
                var daysBefore = pref?.ExamReminderDaysBefore ?? 3;

                var localToday = nowUtc.AddMinutes(offset).Date;
                var examLocalDate = exam.ExamDate.AddMinutes(offset).Date;
                var daysRemaining = (examLocalDate - localToday).Days;

                if (daysRemaining >= 0 && daysRemaining <= daysBefore)
                {
                    var label = daysRemaining == 0 ? "today" : $"in {daysRemaining} day(s)";
                    var res = await _notificationService.TryCreateNotificationAsync(new CreateNotificationRequest(
                        RecipientUserId: exam.UserId,
                        Category: "Exams",
                        NotificationType: "ExamApproaching",
                        Title: "Upcoming Exam",
                        Message: $"{exam.Name} is {label}.",
                        RelatedEntityId: exam.Id,
                        RelatedEntityType: "Exam",
                        DeduplicationKey: $"exam_approaching_{exam.Id}_{localToday:yyyyMMdd}",
                        ExpiresAt: exam.ExamDate.AddDays(1)), ct);
                    if (res != null) createdCount++;
                }
            }
        }

        // 3. Revisions Due / Overdue
        if (_context.RevisionSchedules != null)
        {
            var revisions = await _context.RevisionSchedules
                .AsNoTracking()
                .Where(r => !r.IsCompleted)
                .ToListAsync(ct);

            foreach (var rev in revisions)
            {
                if (rev.ScheduledAt <= nowUtc)
                {
                    var res = await _notificationService.TryCreateNotificationAsync(new CreateNotificationRequest(
                        RecipientUserId: rev.UserId,
                        Category: "Revisions",
                        NotificationType: "RevisionOverdue",
                        Title: "Revision Overdue",
                        Message: $"Scheduled revision \"{rev.Title}\" is overdue.",
                        RelatedEntityId: rev.Id,
                        RelatedEntityType: "RevisionSchedule",
                        DeduplicationKey: $"rev_overdue_{rev.Id}_{rev.ScheduledAt:yyyyMMdd}",
                        ExpiresAt: nowUtc.AddDays(7)), ct);
                    if (res != null) createdCount++;
                }
                else if (rev.ScheduledAt <= nowUtc.AddMinutes(60))
                {
                    var res = await _notificationService.TryCreateNotificationAsync(new CreateNotificationRequest(
                        RecipientUserId: rev.UserId,
                        Category: "Revisions",
                        NotificationType: "RevisionDueSoon",
                        Title: "Revision Starting Soon",
                        Message: $"Revision \"{rev.Title}\" is scheduled within the hour.",
                        RelatedEntityId: rev.Id,
                        RelatedEntityType: "RevisionSchedule",
                        DeduplicationKey: $"rev_due_{rev.Id}_{rev.ScheduledAt:yyyyMMddHHmm}",
                        ExpiresAt: rev.ScheduledAt.AddHours(12)), ct);
                    if (res != null) createdCount++;
                }
            }
        }

        // 4. Daily Study Goal Reminder (timezone-aware)
        if (_context.DailyGoals != null)
        {
            var goals = await _context.DailyGoals.AsNoTracking().ToListAsync(ct);
            foreach (var goal in goals)
            {
                prefsByUser.TryGetValue(goal.UserId, out var pref);
                var offset = pref?.TimeZoneOffsetMinutes ?? 0;
                var reminderHour = pref?.DailyStudyReminderHourLocal ?? 19;
                var localNow = nowUtc.AddMinutes(offset);
                if (localNow.Hour == reminderHour)
                {
                    var res = await _notificationService.TryCreateNotificationAsync(new CreateNotificationRequest(
                        RecipientUserId: goal.UserId,
                        Category: "Study",
                        NotificationType: "StudyGoalReminder",
                        Title: "Daily Study Reminder",
                        Message: $"Keep your streak alive! Your daily target is {goal.TargetMinutes} minutes.",
                        RelatedEntityId: goal.Id,
                        RelatedEntityType: "DailyGoal",
                        DeduplicationKey: $"study_goal_{goal.UserId}_{localNow:yyyyMMdd}",
                        ExpiresAt: nowUtc.AddHours(18)), ct);
                    if (res != null) createdCount++;
                }
            }
        }

        return createdCount;
    }
}
