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
    public DbSet<Friendship> Friendships { get; set; }
    public DbSet<UserBlock> UserBlocks { get; set; }
    public DbSet<StudyGroup> StudyGroups { get; set; }
    public DbSet<StudyGroupMember> StudyGroupMembers { get; set; }
    public DbSet<GroupInvitation> GroupInvitations { get; set; }
    public DbSet<GroupJoinRequest> GroupJoinRequests { get; set; }
    public DbSet<GroupActivityEvent> GroupActivityEvents { get; set; }
    public DbSet<AppNotification> Notifications { get; set; }
    public DbSet<NotificationPreference> NotificationPreferences { get; set; }

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);
        
        modelBuilder.Entity<User>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasIndex(e => e.Email).IsUnique();
            entity.Property(e => e.PublicCode).HasMaxLength(24).IsRequired();
            entity.HasIndex(e => e.PublicCode);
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

        modelBuilder.Entity<Friendship>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.Requester)
                  .WithMany()
                  .HasForeignKey(e => e.RequesterId)
                  .OnDelete(DeleteBehavior.Cascade)
                  .IsRequired();
            entity.HasOne(e => e.Addressee)
                  .WithMany()
                  .HasForeignKey(e => e.AddresseeId)
                  .OnDelete(DeleteBehavior.Restrict)
                  .IsRequired();
            entity.Property(e => e.Status).HasMaxLength(24).HasDefaultValue("Pending").IsRequired();
            entity.HasIndex(e => new { e.RequesterId, e.AddresseeId }).IsUnique();
            entity.HasIndex(e => new { e.AddresseeId, e.Status });
        });

        modelBuilder.Entity<UserBlock>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.Blocker)
                  .WithMany()
                  .HasForeignKey(e => e.BlockerId)
                  .OnDelete(DeleteBehavior.Cascade)
                  .IsRequired();
            entity.HasOne(e => e.BlockedUser)
                  .WithMany()
                  .HasForeignKey(e => e.BlockedUserId)
                  .OnDelete(DeleteBehavior.Restrict)
                  .IsRequired();
            entity.HasIndex(e => new { e.BlockerId, e.BlockedUserId }).IsUnique();
        });

        modelBuilder.Entity<StudyGroup>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.Owner)
                  .WithMany()
                  .HasForeignKey(e => e.OwnerId)
                  .OnDelete(DeleteBehavior.Restrict)
                  .IsRequired();
            entity.Property(e => e.Name).HasMaxLength(120).IsRequired();
            entity.Property(e => e.Description).HasMaxLength(600);
            entity.Property(e => e.SubjectCategory).HasMaxLength(80);
            entity.Property(e => e.AvatarUrl).HasMaxLength(500);
            entity.Property(e => e.Visibility).HasMaxLength(20).HasDefaultValue("Public").IsRequired();
            entity.Property(e => e.JoinPolicy).HasMaxLength(24).HasDefaultValue("Open").IsRequired();
            entity.Property(e => e.ClassroomRoomCode).HasMaxLength(64).IsRequired();
            entity.HasIndex(e => e.ClassroomRoomCode).IsUnique();
            entity.HasIndex(e => new { e.Visibility, e.CreatedAt });
        });

        modelBuilder.Entity<StudyGroupMember>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.Group)
                  .WithMany(g => g.Members)
                  .HasForeignKey(e => e.GroupId)
                  .OnDelete(DeleteBehavior.Cascade)
                  .IsRequired();
            entity.HasOne(e => e.User)
                  .WithMany()
                  .HasForeignKey(e => e.UserId)
                  .OnDelete(DeleteBehavior.Cascade)
                  .IsRequired();
            entity.Property(e => e.Role).HasMaxLength(20).HasDefaultValue("Member").IsRequired();
            entity.Property(e => e.Status).HasMaxLength(20).HasDefaultValue("Active").IsRequired();
            entity.HasIndex(e => new { e.GroupId, e.UserId }).IsUnique();
            entity.HasIndex(e => new { e.UserId, e.Status });
        });

        modelBuilder.Entity<GroupInvitation>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.Group).WithMany().HasForeignKey(e => e.GroupId).OnDelete(DeleteBehavior.Cascade).IsRequired();
            entity.HasOne(e => e.Inviter).WithMany().HasForeignKey(e => e.InviterId).OnDelete(DeleteBehavior.Restrict).IsRequired();
            entity.HasOne(e => e.Invitee).WithMany().HasForeignKey(e => e.InviteeId).OnDelete(DeleteBehavior.Cascade).IsRequired();
            entity.Property(e => e.Status).HasMaxLength(20).HasDefaultValue("Pending").IsRequired();
            entity.HasIndex(e => new { e.InviteeId, e.Status });
            entity.HasIndex(e => new { e.GroupId, e.InviteeId, e.Status });
        });

        modelBuilder.Entity<GroupJoinRequest>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.Group).WithMany().HasForeignKey(e => e.GroupId).OnDelete(DeleteBehavior.Cascade).IsRequired();
            entity.HasOne(e => e.User).WithMany().HasForeignKey(e => e.UserId).OnDelete(DeleteBehavior.Cascade).IsRequired();
            entity.Property(e => e.Message).HasMaxLength(300);
            entity.Property(e => e.Status).HasMaxLength(20).HasDefaultValue("Pending").IsRequired();
            entity.HasIndex(e => new { e.GroupId, e.Status });
        });

        modelBuilder.Entity<GroupActivityEvent>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.Group).WithMany().HasForeignKey(e => e.GroupId).OnDelete(DeleteBehavior.Cascade).IsRequired();
            entity.HasOne(e => e.ActorUser).WithMany().HasForeignKey(e => e.ActorUserId).OnDelete(DeleteBehavior.SetNull);
            entity.Property(e => e.EventType).HasMaxLength(40).IsRequired();
            entity.Property(e => e.Summary).HasMaxLength(300).IsRequired();
            entity.HasIndex(e => new { e.GroupId, e.CreatedAt });
        });

        modelBuilder.Entity<AppNotification>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.RecipientUser).WithMany().HasForeignKey(e => e.RecipientUserId).OnDelete(DeleteBehavior.Cascade).IsRequired();
            entity.Property(e => e.Category).HasMaxLength(32).IsRequired();
            entity.Property(e => e.NotificationType).HasMaxLength(64).IsRequired();
            entity.Property(e => e.Title).HasMaxLength(160).IsRequired();
            entity.Property(e => e.Message).HasMaxLength(500).IsRequired();
            entity.Property(e => e.RelatedEntityType).HasMaxLength(64);
            entity.Property(e => e.DeduplicationKey).HasMaxLength(160);
            entity.HasIndex(e => new { e.RecipientUserId, e.IsRead, e.CreatedAt });
            entity.HasIndex(e => new { e.RecipientUserId, e.DeduplicationKey }).IsUnique();
        });

        modelBuilder.Entity<NotificationPreference>(entity =>
        {
            entity.HasKey(e => e.Id);
            entity.HasOne(e => e.User).WithMany().HasForeignKey(e => e.UserId).OnDelete(DeleteBehavior.Cascade).IsRequired();
            entity.HasIndex(e => e.UserId).IsUnique();
        });
    }
}
