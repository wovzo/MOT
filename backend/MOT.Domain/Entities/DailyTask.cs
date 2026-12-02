using System;

namespace MOT.Domain.Entities;

public class DailyTask
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Title { get; set; } = string.Empty;
    public string? Description { get; set; }
    public bool IsCompleted { get; set; } = false;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    
    // Foreign Key for the User
    public Guid UserId { get; set; }
    public User? User { get; set; }

    // Optional Subject association
    public Guid? SubjectId { get; set; }
    public Subject? Subject { get; set; }

    // Phase 5: Planner, Priority & Recurrence
    public string Priority { get; set; } = "Medium"; // Low, Medium, High
    public DateTime? DueDate { get; set; }
    public string RecurrenceType { get; set; } = "None"; // None, Daily, Weekly, SelectedWeekdays, Monthly
    public string? RecurrenceDays { get; set; } // e.g. "1,3,5" (ISO DayOfWeek 1=Mon..7=Sun)
    public DateTime? RecurrenceEndDate { get; set; }
    public string? ClientTaskId { get; set; }
}
