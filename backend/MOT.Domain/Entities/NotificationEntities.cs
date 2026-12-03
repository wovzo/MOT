using System;

namespace MOT.Domain.Entities;

public class AppNotification
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid RecipientUserId { get; set; }
    public User? RecipientUser { get; set; }

    // Friends, Groups, Tasks, Exams, Revisions, Study
    public string Category { get; set; } = "Study";
    public string NotificationType { get; set; } = string.Empty;
    public string Title { get; set; } = string.Empty;
    public string Message { get; set; } = string.Empty;

    public Guid? RelatedEntityId { get; set; }
    public string? RelatedEntityType { get; set; }
    public string? MetadataJson { get; set; }
    public string? DeduplicationKey { get; set; }

    public bool IsRead { get; set; } = false;
    public DateTime? ReadAt { get; set; }
    public DateTime? ExpiresAt { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

public class NotificationPreference
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid UserId { get; set; }
    public User? User { get; set; }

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

    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}
