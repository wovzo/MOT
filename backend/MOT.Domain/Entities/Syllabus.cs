using System;
using System.Collections.Generic;

namespace MOT.Domain.Entities;

public class SyllabusChapter
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid UserId { get; set; }
    public User? User { get; set; }
    public Guid SubjectId { get; set; }
    public Subject? Subject { get; set; }
    public string Title { get; set; } = string.Empty;
    public int OrderIndex { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public ICollection<SyllabusTopic> Topics { get; set; } = new List<SyllabusTopic>();
}

public class SyllabusTopic
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid UserId { get; set; }
    public User? User { get; set; }
    public Guid ChapterId { get; set; }
    public SyllabusChapter? Chapter { get; set; }
    public string Title { get; set; } = string.Empty;
    public string Status { get; set; } = "NotStarted"; // NotStarted, InProgress, Completed
    public int OrderIndex { get; set; }
    public DateTime? UpdatedAt { get; set; }
}
