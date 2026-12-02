using System;

namespace MOT.Domain.Entities;

public class RevisionSchedule
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid UserId { get; set; }
    public User? User { get; set; }
    public Guid? SubjectId { get; set; }
    public Subject? Subject { get; set; }
    public Guid? ChapterId { get; set; }
    public SyllabusChapter? Chapter { get; set; }
    public Guid? TopicId { get; set; }
    public SyllabusTopic? Topic { get; set; }
    public string Title { get; set; } = string.Empty;
    public DateTime ScheduledAt { get; set; }
    public bool IsCompleted { get; set; } = false;
    public DateTime? CompletedAt { get; set; }
    public string? ClientRevisionId { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
