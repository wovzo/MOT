using Microsoft.EntityFrameworkCore;
using MOT.Domain.Entities;
using MOT.Application.Common.Interfaces;

namespace MOT.Infrastructure.Persistence;

public class AppDbContext : DbContext, IAppDbContext
{
    public AppDbContext(DbContextOptions<AppDbContext> options) : base(options) { }

    public DbSet<User> Users { get; set; }
    public DbSet<DailyTask> Tasks { get; set; }
    public DbSet<Habit> Habits { get; set; }
    public DbSet<HabitCompletion> HabitCompletions { get; set; }
    public DbSet<StudySession> StudySessions { get; set; }
    public DbSet<RoomParticipant> RoomParticipants { get; set; }
    public DbSet<XpTransaction> XpTransactions { get; set; }
    public DbSet<UserAchievement> UserAchievements { get; set; }
    public DbSet<Subject> Subjects { get; set; }
    public DbSet<DailyGoal> DailyGoals { get; set; }
    public DbSet<PasswordResetOtp> PasswordResetOtps { get; set; }
    public DbSet<Exam> Exams { get; set; }
    public DbSet<SyllabusChapter> SyllabusChapters { get; set; }
    public DbSet<SyllabusTopic> SyllabusTopics { get; set; }
    public DbSet<RevisionSchedule> RevisionSchedules { get; set; }

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);
        
        modelBuilder.Entity<User>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasIndex(e => e.Email).IsUnique();
        });

        modelBuilder.Entity<DailyTask>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.User)
                  .WithMany()
                  .HasForeignKey(e => e.UserId);

            entity.HasOne(e => e.Subject)
                  .WithMany()
                  .HasForeignKey(e => e.SubjectId)
                  .OnDelete(DeleteBehavior.SetNull);

            entity.HasIndex(e => e.SubjectId);
            entity.Property(e => e.Priority).HasMaxLength(16).HasDefaultValue("Medium").IsRequired();
            entity.Property(e => e.RecurrenceType).HasMaxLength(32).HasDefaultValue("None").IsRequired();
            entity.Property(e => e.RecurrenceDays).HasMaxLength(32);
            entity.Property(e => e.ClientTaskId).HasMaxLength(64);
            entity.HasIndex(e => new { e.UserId, e.ClientTaskId }).IsUnique();
            entity.HasIndex(e => new { e.UserId, e.DueDate });
        });

        modelBuilder.Entity<StudySession>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.User)
                  .WithMany()
                  .HasForeignKey(e => e.UserId)
                  .OnDelete(DeleteBehavior.Cascade)
                  .IsRequired();
            entity.HasIndex(e => e.UserId);

            entity.HasOne(e => e.Subject)
                  .WithMany()
                  .HasForeignKey(e => e.SubjectId)
                  .OnDelete(DeleteBehavior.SetNull);
            entity.HasIndex(e => e.SubjectId);

            entity.Property(e => e.ActiveUserId)
                  .HasColumnType("char(36)")
                  .IsRequired(false);
            entity.HasIndex(e => e.ActiveUserId)
                  .IsUnique();

            entity.Property(e => e.IsPaused)
                  .HasDefaultValue(false);
            entity.Property(e => e.AccumulatedSeconds)
                  .HasDefaultValue(0);

            entity.Property(e => e.StudyMode)
                  .HasMaxLength(32)
                  .HasDefaultValue("Normal")
                  .IsRequired();
            entity.Property(e => e.AccumulatedBreakSeconds)
                  .HasDefaultValue(0);
            entity.Property(e => e.PausedDurationSeconds)
                  .HasDefaultValue(0);
            entity.Property(e => e.IsCancelled)
                  .HasDefaultValue(false);
            entity.Property(e => e.ClientSessionId)
                  .HasMaxLength(64);
            entity.HasIndex(e => new { e.UserId, e.ClientSessionId })
                  .IsUnique();
            entity.Property(e => e.WasCameraEnabled)
                  .HasDefaultValue(false);
            entity.Property(e => e.CameraEnabledSeconds)
                  .HasDefaultValue(0);
        });

        modelBuilder.Entity<Subject>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.User)
                  .WithMany()
                  .HasForeignKey(e => e.UserId)
                  .OnDelete(DeleteBehavior.Cascade)
                  .IsRequired();

            entity.Property(e => e.Name)
                  .HasMaxLength(100)
                  .IsRequired();

            entity.Property(e => e.Description)
                  .HasMaxLength(500);

            entity.Property(e => e.ColorHex)
                  .HasMaxLength(9);

            entity.HasIndex(e => new { e.UserId, e.Name })
                  .IsUnique();
        });

        modelBuilder.Entity<DailyGoal>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.User)
                  .WithMany()
                  .HasForeignKey(e => e.UserId)
                  .OnDelete(DeleteBehavior.Cascade)
                  .IsRequired();

            entity.Property(e => e.TargetMinutes)
                  .IsRequired();

            entity.Property(e => e.Date)
                  .IsRequired();

            entity.HasIndex(e => new { e.UserId, e.Date })
                  .IsUnique();
        });

        modelBuilder.Entity<RoomParticipant>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.Property(e => e.RoomName)
                  .HasMaxLength(100)
                  .IsRequired();
            entity.Property(e => e.Username)
                  .HasMaxLength(100)
                  .IsRequired();

            entity.HasIndex(e => new { e.RoomName, e.SeatNumber })
                  .IsUnique();
            entity.HasIndex(e => new { e.RoomName, e.UserId })
                  .IsUnique();
        });

        modelBuilder.Entity<HabitCompletion>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.Habit)
                  .WithMany(e => e.Completions)
                  .HasForeignKey(e => e.HabitId)
                  .OnDelete(DeleteBehavior.Cascade);
            entity.HasIndex(e => new { e.HabitId, e.Date })
                  .IsUnique();
        });

        modelBuilder.Entity<XpTransaction>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.User)
                  .WithMany()
                  .HasForeignKey(e => e.UserId)
                  .OnDelete(DeleteBehavior.Cascade)
                  .IsRequired();

            entity.Property(e => e.SourceType)
                  .HasMaxLength(32)
                  .IsRequired();

            entity.Property(e => e.SourceId)
                  .HasMaxLength(64)
                  .IsRequired();

            entity.Property(e => e.Description)
                  .HasMaxLength(200)
                  .IsRequired();

            entity.Property(e => e.Amount)
                  .IsRequired();

            entity.Property(e => e.CreatedAt)
                  .IsRequired();

            entity.HasIndex(e => new { e.UserId, e.SourceType, e.SourceId })
                  .IsUnique();

            entity.HasIndex(e => new { e.UserId, e.CreatedAt });
        });

        modelBuilder.Entity<UserAchievement>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.User)
                  .WithMany()
                  .HasForeignKey(e => e.UserId)
                  .OnDelete(DeleteBehavior.Cascade)
                  .IsRequired();

            entity.Property(e => e.AchievementCode)
                  .HasMaxLength(64)
                  .IsRequired();

            entity.Property(e => e.UnlockedAt)
                  .IsRequired();

            entity.Property(e => e.XpAwarded)
                  .IsRequired();

            entity.HasIndex(e => new { e.UserId, e.AchievementCode })
                  .IsUnique();

            entity.HasIndex(e => new { e.UserId, e.UnlockedAt });
        });

        modelBuilder.Entity<PasswordResetOtp>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Email)
                  .HasMaxLength(255)
                  .IsRequired();
            entity.Property(e => e.OtpHash)
                  .HasMaxLength(255)
                  .IsRequired();
            entity.HasIndex(e => e.Email);
            entity.HasIndex(e => new { e.Email, e.IsUsed, e.ExpiresAt });
        });

        modelBuilder.Entity<Exam>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.User).WithMany().HasForeignKey(e => e.UserId).OnDelete(DeleteBehavior.Cascade).IsRequired();
            entity.HasOne(e => e.Subject).WithMany().HasForeignKey(e => e.SubjectId).OnDelete(DeleteBehavior.SetNull);
            entity.Property(e => e.Name).HasMaxLength(150).IsRequired();
            entity.Property(e => e.Description).HasMaxLength(500);
            entity.HasIndex(e => new { e.UserId, e.ExamDate });
        });

        modelBuilder.Entity<SyllabusChapter>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.User).WithMany().HasForeignKey(e => e.UserId).OnDelete(DeleteBehavior.Cascade).IsRequired();
            entity.HasOne(e => e.Subject).WithMany().HasForeignKey(e => e.SubjectId).OnDelete(DeleteBehavior.Cascade).IsRequired();
            entity.Property(e => e.Title).HasMaxLength(150).IsRequired();
            entity.HasIndex(e => new { e.UserId, e.SubjectId, e.OrderIndex });
        });

        modelBuilder.Entity<SyllabusTopic>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.User).WithMany().HasForeignKey(e => e.UserId).OnDelete(DeleteBehavior.Cascade).IsRequired();
            entity.HasOne(e => e.Chapter).WithMany(c => c.Topics).HasForeignKey(e => e.ChapterId).OnDelete(DeleteBehavior.Cascade).IsRequired();
            entity.Property(e => e.Title).HasMaxLength(200).IsRequired();
            entity.Property(e => e.Status).HasMaxLength(32).HasDefaultValue("NotStarted").IsRequired();
            entity.HasIndex(e => new { e.ChapterId, e.OrderIndex });
        });

        modelBuilder.Entity<RevisionSchedule>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.User).WithMany().HasForeignKey(e => e.UserId).OnDelete(DeleteBehavior.Cascade).IsRequired();
            entity.HasOne(e => e.Subject).WithMany().HasForeignKey(e => e.SubjectId).OnDelete(DeleteBehavior.SetNull);
            entity.HasOne(e => e.Chapter).WithMany().HasForeignKey(e => e.ChapterId).OnDelete(DeleteBehavior.SetNull);
            entity.HasOne(e => e.Topic).WithMany().HasForeignKey(e => e.TopicId).OnDelete(DeleteBehavior.SetNull);
            entity.Property(e => e.Title).HasMaxLength(200).IsRequired();
            entity.Property(e => e.ClientRevisionId).HasMaxLength(64);
            entity.HasIndex(e => new { e.UserId, e.ClientRevisionId }).IsUnique();
            entity.HasIndex(e => new { e.UserId, e.ScheduledAt });
        });
    }
}
