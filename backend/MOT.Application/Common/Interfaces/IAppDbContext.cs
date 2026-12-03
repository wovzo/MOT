using Microsoft.EntityFrameworkCore;
using MOT.Domain.Entities;

namespace MOT.Application.Common.Interfaces;

public interface IAppDbContext
{
    DbSet<User> Users { get; }
    DbSet<DailyTask> Tasks { get; }
    DbSet<Habit> Habits { get; }
    DbSet<HabitCompletion> HabitCompletions { get; }
    DbSet<StudySession> StudySessions { get; }
    DbSet<RoomParticipant> RoomParticipants { get; }
    DbSet<XpTransaction> XpTransactions { get; }
    DbSet<UserAchievement> UserAchievements { get; }
    DbSet<Subject> Subjects { get; }
    DbSet<DailyGoal> DailyGoals { get; }
    DbSet<PasswordResetOtp> PasswordResetOtps { get; }
    DbSet<Exam> Exams { get; }
    DbSet<SyllabusChapter> SyllabusChapters { get; }
    DbSet<SyllabusTopic> SyllabusTopics { get; }
    DbSet<RevisionSchedule> RevisionSchedules { get; }
    DbSet<Friendship> Friendships { get; }
    DbSet<UserBlock> UserBlocks { get; }
    DbSet<StudyGroup> StudyGroups { get; }
    DbSet<StudyGroupMember> StudyGroupMembers { get; }
    DbSet<GroupInvitation> GroupInvitations { get; }
    DbSet<GroupJoinRequest> GroupJoinRequests { get; }
    DbSet<GroupActivityEvent> GroupActivityEvents { get; }
    DbSet<AppNotification> Notifications { get; }
    DbSet<NotificationPreference> NotificationPreferences { get; }
    
    Task<int> SaveChangesAsync(CancellationToken cancellationToken);
}
