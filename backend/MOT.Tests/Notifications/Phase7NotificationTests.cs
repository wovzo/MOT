using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using FluentAssertions;
using Microsoft.AspNetCore.SignalR;
using Moq;
using MOT.Api.Hubs;
using MOT.Application.Common.Interfaces;
using MOT.Application.Notifications;
using MOT.Application.Revisions;
using MOT.Application.Social;
using MOT.Domain.Entities;
using MOT.Tests.Common;
using Xunit;

namespace MOT.Tests.Notifications;

public class Phase7NotificationTests
{
    private readonly Guid _aliceId = Guid.NewGuid();
    private readonly Guid _bobId = Guid.NewGuid();
    private readonly Mock<IAppDbContext> _dbMock = new();
    private readonly Mock<ICurrentUserService> _userMock = new();

    private readonly List<User> _users = new();
    private readonly List<AppNotification> _notifications = new();
    private readonly List<NotificationPreference> _preferences = new();
    private readonly List<Friendship> _friendships = new();
    private readonly List<UserBlock> _blocks = new();
    private readonly List<DailyTask> _tasks = new();
    private readonly List<Exam> _exams = new();
    private readonly List<RevisionSchedule> _revisions = new();
    private readonly List<DailyGoal> _goals = new();

    public Phase7NotificationTests()
    {
        _userMock.Setup(u => u.UserId).Returns(_aliceId.ToString());
        _users.AddRange(new[]
        {
            new User { Id = _aliceId, DisplayName = "Alice", PublicCode = "AL1" },
            new User { Id = _bobId, DisplayName = "Bob", PublicCode = "BO2" },
        });

        _dbMock.Setup(c => c.Users).Returns(MockDbSetHelper.CreateMockDbSet(_users).Object);
        _dbMock.Setup(c => c.Notifications).Returns(MockDbSetHelper.CreateMockDbSet(_notifications).Object);
        _dbMock.Setup(c => c.NotificationPreferences).Returns(MockDbSetHelper.CreateMockDbSet(_preferences).Object);
        _dbMock.Setup(c => c.Friendships).Returns(MockDbSetHelper.CreateMockDbSet(_friendships).Object);
        _dbMock.Setup(c => c.UserBlocks).Returns(MockDbSetHelper.CreateMockDbSet(_blocks).Object);
        _dbMock.Setup(c => c.Tasks).Returns(MockDbSetHelper.CreateMockDbSet(_tasks).Object);
        _dbMock.Setup(c => c.Exams).Returns(MockDbSetHelper.CreateMockDbSet(_exams).Object);
        _dbMock.Setup(c => c.RevisionSchedules).Returns(MockDbSetHelper.CreateMockDbSet(_revisions).Object);
        _dbMock.Setup(c => c.DailyGoals).Returns(MockDbSetHelper.CreateMockDbSet(_goals).Object);
        _dbMock.Setup(c => c.SaveChangesAsync(It.IsAny<CancellationToken>())).ReturnsAsync(1);
    }

    [Fact]
    public async Task NotificationService_EnforcesDeduplicationPreferencesAndRealtimeDispatch()
    {
        var dispatcherMock = new Mock<INotificationRealtimeDispatcher>();
        var service = new NotificationService(_dbMock.Object, dispatcherMock.Object);

        // Create notification for Bob
        var created = await service.TryCreateNotificationAsync(new CreateNotificationRequest(
            RecipientUserId: _bobId,
            Category: "Friends",
            NotificationType: "FriendRequestReceived",
            Title: "New Friend Request",
            Message: "Alice sent you a request.",
            DeduplicationKey: "req-1"));
        created.Should().NotBeNull();
        _notifications.Should().HaveCount(1);
        dispatcherMock.Verify(d => d.DispatchToUserAsync(_bobId, It.IsAny<NotificationDto>(), 1, It.IsAny<CancellationToken>()), Times.Once);

        // Duplicate key -> skipped
        var dup = await service.TryCreateNotificationAsync(new CreateNotificationRequest(
            RecipientUserId: _bobId,
            Category: "Friends",
            NotificationType: "FriendRequestReceived",
            Title: "New Friend Request",
            Message: "Alice sent you a request.",
            DeduplicationKey: "req-1"));
        dup.Should().BeNull();
        _notifications.Should().HaveCount(1);

        // Disabled category -> skipped
        _preferences.Add(new NotificationPreference { UserId = _bobId, MasterEnabled = true, FriendsEnabled = false });
        var blockedByPref = await service.TryCreateNotificationAsync(new CreateNotificationRequest(
            RecipientUserId: _bobId,
            Category: "Friends",
            NotificationType: "FriendRequestReceived",
            Title: "Another",
            Message: "Should not persist",
            DeduplicationKey: "req-2"));
        blockedByPref.Should().BeNull();
        _notifications.Should().HaveCount(1);
    }

    [Fact]
    public async Task NotificationHandlers_EnforcesUserIsolationReadAndDelete()
    {
        var n1 = new AppNotification
        {
            Id = Guid.NewGuid(),
            RecipientUserId = _aliceId,
            Category = "Tasks",
            NotificationType = "TaskDueSoon",
            Title = "Task 1",
            Message = "Due soon",
            CreatedAt = DateTime.UtcNow
        };
        var nExpired = new AppNotification
        {
            Id = Guid.NewGuid(),
            RecipientUserId = _aliceId,
            Category = "Tasks",
            NotificationType = "TaskDueSoon",
            Title = "Expired",
            Message = "Old",
            ExpiresAt = DateTime.UtcNow.AddMinutes(-5),
            CreatedAt = DateTime.UtcNow.AddHours(-2)
        };
        _notifications.AddRange(new[] { n1, nExpired });

        var handler = new NotificationHandlers(_dbMock.Object, _userMock.Object);

        // Alice sees only non-expired notification
        var page = await handler.Handle(new GetNotificationsQuery(), CancellationToken.None);
        page.Items.Should().ContainSingle(x => x.Id == n1.Id);
        page.UnreadCount.Should().Be(1);

        // Bob cannot mark Alice's notification read
        _userMock.Setup(u => u.UserId).Returns(_bobId.ToString());
        await FluentActions.Invoking(() =>
                handler.Handle(new MarkNotificationReadCommand { NotificationId = n1.Id }, CancellationToken.None))
            .Should().ThrowAsync<KeyNotFoundException>();

        // Alice marks read
        _userMock.Setup(u => u.UserId).Returns(_aliceId.ToString());
        var read = await handler.Handle(new MarkNotificationReadCommand { NotificationId = n1.Id }, CancellationToken.None);
        read.IsRead.Should().BeTrue();
        (await handler.Handle(new GetUnreadNotificationCountQuery(), CancellationToken.None)).Should().Be(0);

        // Delete
        await handler.Handle(new DeleteNotificationCommand { NotificationId = n1.Id }, CancellationToken.None);
        _notifications.Should().NotContain(n => n.Id == n1.Id);
    }

    [Fact]
    public async Task ReminderScheduler_GeneratesTimezoneAwareRemindersWithoutDuplicates()
    {
        var nowUtc = new DateTime(2026, 12, 3, 13, 30, 0, DateTimeKind.Utc);
        // Offset +330 min (IST) -> local time is 19:00
        _preferences.Add(new NotificationPreference
        {
            UserId = _aliceId,
            MasterEnabled = true,
            TimeZoneOffsetMinutes = 330,
            TaskReminderMinutesBefore = 60,
            ExamReminderDaysBefore = 3,
            DailyStudyReminderHourLocal = 19
        });

        _tasks.Add(new DailyTask
        {
            Id = Guid.NewGuid(),
            UserId = _aliceId,
            Title = "Finish Physics Sheet",
            DueDate = nowUtc.AddMinutes(30),
            IsCompleted = false
        });
        _exams.Add(new Exam
        {
            Id = Guid.NewGuid(),
            UserId = _aliceId,
            Name = "Math Midterm",
            ExamDate = nowUtc.AddDays(2),
            IsCompleted = false
        });
        _revisions.Add(new RevisionSchedule
        {
            Id = Guid.NewGuid(),
            UserId = _aliceId,
            Title = "Organic Chem",
            ScheduledAt = nowUtc.AddMinutes(-15),
            IsCompleted = false
        });
        _goals.Add(new DailyGoal { Id = Guid.NewGuid(), UserId = _aliceId, TargetMinutes = 90 });

        var notifService = new NotificationService(_dbMock.Object);
        var scheduler = new ReminderSchedulerService(_dbMock.Object, notifService);

        var firstRun = await scheduler.RunCycleAsync(nowUtc, CancellationToken.None);
        firstRun.Should().Be(4);
        _notifications.Select(n => n.NotificationType).Should().BeEquivalentTo(new[]
        {
            "TaskDueSoon",
            "ExamApproaching",
            "RevisionOverdue",
            "StudyGoalReminder"
        });

        // Second run at same cycle -> 0 duplicates
        var secondRun = await scheduler.RunCycleAsync(nowUtc, CancellationToken.None);
        secondRun.Should().Be(0);
        _notifications.Should().HaveCount(4);
    }

    [Fact]
    public async Task FriendsAndRevisionsHandlers_EmitRealNotifications()
    {
        var notifService = new NotificationService(_dbMock.Object);
        var friendsHandler = new FriendsHandlers(_dbMock.Object, _userMock.Object, notifService);
        var revHandler = new RevisionHandlers(_dbMock.Object, _userMock.Object, notifService);

        await friendsHandler.Handle(new SendFriendRequestCommand { TargetUserId = _bobId }, CancellationToken.None);
        _notifications.Should().ContainSingle(n => n.RecipientUserId == _bobId && n.NotificationType == "FriendRequestReceived");

        await revHandler.Handle(new CreateRevisionCommand
        {
            Title = "Linear Algebra",
            ScheduledAt = DateTime.UtcNow.AddHours(5)
        }, CancellationToken.None);
        _notifications.Should().ContainSingle(n => n.RecipientUserId == _aliceId && n.NotificationType == "RevisionScheduled");
    }

    [Fact]
    public async Task SignalRNotificationDispatcher_TargetsRecipientUserGroupOnly()
    {
        var hubMock = new Mock<IHubContext<ClassroomHub>>();
        var clientsMock = new Mock<IHubClients>();
        var proxyMock = new Mock<IClientProxy>();
        hubMock.Setup(h => h.Clients).Returns(clientsMock.Object);
        clientsMock.Setup(c => c.Group($"user_{_bobId}")).Returns(proxyMock.Object);

        var dispatcher = new SignalRNotificationDispatcher(hubMock.Object);
        var dto = new NotificationDto(Guid.NewGuid(), "Friends", "FriendRequestReceived", "Hi", "Msg", null, null, null, false, null, null, DateTime.UtcNow);

        await dispatcher.DispatchToUserAsync(_bobId, dto, 3, CancellationToken.None);

        clientsMock.Verify(c => c.Group($"user_{_bobId}"), Times.Exactly(2));
        proxyMock.Verify(p => p.SendCoreAsync("NotificationReceived", It.IsAny<object[]>(), It.IsAny<CancellationToken>()), Times.Once);
        proxyMock.Verify(p => p.SendCoreAsync("UnreadCountUpdated", It.Is<object[]>(args => (int)args[0] == 3), It.IsAny<CancellationToken>()), Times.Once);
    }
}
