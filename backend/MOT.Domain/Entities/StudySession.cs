using System;

namespace MOT.Domain.Entities
{
    public class StudySession
    {
        public Guid Id { get; set; } = Guid.NewGuid();
        public Guid UserId { get; set; }
        public User? User { get; set; }
        public string Title { get; set; } = "Focus Session";
        
        public Guid? SubjectId { get; set; }
        public Subject? Subject { get; set; }

        public DateTime StartTime { get; set; } = DateTime.UtcNow;
        public DateTime? EndTime { get; set; }
        
        public int DurationMinutes { get; set; } = 0;
        public bool IsCompleted { get; set; } = false;
        public Guid? ActiveUserId { get; set; }

        public bool IsPaused { get; set; } = false;
        public DateTime? LastPausedAt { get; set; }
        public DateTime? LastResumedAt { get; set; }
        public int AccumulatedSeconds { get; set; } = 0;

        public string StudyMode { get; set; } = "Normal";
        public int? TargetDurationSeconds { get; set; }
        public int? BreakDurationSeconds { get; set; }
        public int AccumulatedBreakSeconds { get; set; } = 0;
        public int PausedDurationSeconds { get; set; } = 0;
        public bool IsCancelled { get; set; } = false;
        public string? ClientSessionId { get; set; }
        public bool WasCameraEnabled { get; set; } = false;
        public int CameraEnabledSeconds { get; set; } = 0;
    }
}
