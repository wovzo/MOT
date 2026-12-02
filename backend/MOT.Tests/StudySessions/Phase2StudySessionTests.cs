using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using FluentAssertions;
using Microsoft.EntityFrameworkCore;
using Moq;
using MOT.Application.Common.Exceptions;
using MOT.Application.Common.Interfaces;
using MOT.Application.Gamification;
using MOT.Application.StudySessions;
using MOT.Domain.Entities;
using MOT.Tests.Common;
using Xunit;

namespace MOT.Tests.StudySessions;

public class Phase2StudySessionTests
{
    private readonly Mock<IAppDbContext> _dbMock = new();
    private readonly Mock<ICurrentUserService> _userMock = new();
    private readonly Mock<IGamificationService> _gamificationMock = new();
    private readonly Mock<IAchievementService> _achievementMock = new();
    private readonly Guid _userId = Guid.NewGuid();
    private readonly List<StudySession> _sessions = new();
    private readonly List<Subject> _subjects = new();

    public Phase2StudySessionTests()
    {
        _userMock.Setup(u => u.UserId).Returns(_userId.ToString());
        _dbMock.Setup(d => d.StudySessions).Returns(MockDbSetHelper.CreateMockDbSet(_sessions).Object);
        _dbMock.Setup(d => d.Subjects).Returns(MockDbSetHelper.CreateMockDbSet(_subjects).Object);
        _dbMock.Setup(d => d.SaveChangesAsync(It.IsAny<CancellationToken>())).ReturnsAsync(1);
    }

    [Fact]
    public async Task CancelStudySession_WhenActive_SetsIsCancelledAndClearsActiveUserId()
    {
        var session = new StudySession
        {
            Id = Guid.NewGuid(),
            UserId = _userId,
            ActiveUserId = _userId,
            Title = "Accidental Start",
            IsCompleted = false,
            IsCancelled = false
        };
        _sessions.Add(session);

        var handler = new CancelStudySessionCommandHandler(_dbMock.Object, _userMock.Object);
        var dto = await handler.Handle(new CancelStudySessionCommand { SessionId = session.Id }, CancellationToken.None);

        dto.IsCancelled.Should().BeTrue();
        dto.IsCompleted.Should().BeFalse();
        session.ActiveUserId.Should().BeNull();
        session.EndTime.Should().NotBeNull();
        _gamificationMock.Verify(g => g.AwardStudySessionXpAsync(It.IsAny<Guid>(), It.IsAny<StudySession>(), It.IsAny<CancellationToken>()), Times.Never);
    }

    [Fact]
    public async Task CancelStudySession_WhenAlreadyCompleted_ThrowsInvalidStudySessionStateException()
    {
        var session = new StudySession
        {
            Id = Guid.NewGuid(),
            UserId = _userId,
            IsCompleted = true
        };
        _sessions.Add(session);

        var handler = new CancelStudySessionCommandHandler(_dbMock.Object, _userMock.Object);
        Func<Task> act = () => handler.Handle(new CancelStudySessionCommand { SessionId = session.Id }, CancellationToken.None);

        await act.Should().ThrowAsync<InvalidStudySessionStateException>();
    }

    [Fact]
    public async Task SyncOfflineSession_WhenNewCompleted_SavesSessionAndAwardsXp()
    {
        var handler = new SyncOfflineStudySessionCommandHandler(
            _dbMock.Object, _userMock.Object, _gamificationMock.Object, _achievementMock.Object);

        var start = DateTime.UtcNow.AddMinutes(-30);
        var cmd = new SyncOfflineStudySessionCommand
        {
            ClientSessionId = "mot-offline-1",
            Title = "Offline Deep Focus",
            StudyMode = "DeepFocus",
            StartTimeUtc = start,
            EndTimeUtc = start.AddMinutes(25),
            AccumulatedSeconds = 1500,
            AccumulatedBreakSeconds = 300,
            PausedDurationSeconds = 60,
            IsCompleted = true,
            IsCancelled = false
        };

        var dto = await handler.Handle(cmd, CancellationToken.None);

        dto.ClientSessionId.Should().Be("mot-offline-1");
        dto.StudyMode.Should().Be("DeepFocus");
        dto.DurationMinutes.Should().Be(25);
        dto.AccumulatedBreakSeconds.Should().Be(300);
        dto.IsCompleted.Should().BeTrue();
        _sessions.Should().HaveCount(1);
        _gamificationMock.Verify(g => g.AwardStudySessionXpAsync(_userId, It.IsAny<StudySession>(), It.IsAny<CancellationToken>()), Times.Once);
    }

    [Fact]
    public async Task SyncOfflineSession_WhenDuplicateClientSessionId_ReturnsExistingWithoutDuplicateXp()
    {
        var existing = new StudySession
        {
            Id = Guid.NewGuid(),
            UserId = _userId,
            ClientSessionId = "mot-dup-1",
            Title = "Already Synced",
            StudyMode = "Pomodoro",
            AccumulatedSeconds = 1500,
            DurationMinutes = 25,
            IsCompleted = true
        };
        _sessions.Add(existing);

        var handler = new SyncOfflineStudySessionCommandHandler(
            _dbMock.Object, _userMock.Object, _gamificationMock.Object, _achievementMock.Object);

        var dto = await handler.Handle(new SyncOfflineStudySessionCommand
        {
            ClientSessionId = "mot-dup-1",
            Title = "Already Synced",
            StartTimeUtc = DateTime.UtcNow.AddMinutes(-25),
            AccumulatedSeconds = 1500,
            IsCompleted = true
        }, CancellationToken.None);

        dto.Id.Should().Be(existing.Id);
        _sessions.Should().HaveCount(1);
        _gamificationMock.Verify(g => g.AwardStudySessionXpAsync(It.IsAny<Guid>(), It.IsAny<StudySession>(), It.IsAny<CancellationToken>()), Times.Never);
    }

    [Fact]
    public async Task SyncOfflineSession_WhenActiveAndOtherDeviceActive_ThrowsConflict()
    {
        _sessions.Add(new StudySession
        {
            Id = Guid.NewGuid(),
            UserId = _userId,
            ActiveUserId = _userId,
            IsCompleted = false,
            IsCancelled = false
        });

        var handler = new SyncOfflineStudySessionCommandHandler(
            _dbMock.Object, _userMock.Object, _gamificationMock.Object, _achievementMock.Object);

        Func<Task> act = () => handler.Handle(new SyncOfflineStudySessionCommand
        {
            ClientSessionId = "mot-active-2",
            Title = "Second Device",
            StartTimeUtc = DateTime.UtcNow,
            IsCompleted = false,
            IsCancelled = false
        }, CancellationToken.None);

        await act.Should().ThrowAsync<ActiveStudySessionAlreadyExistsException>();
    }

    [Fact]
    public async Task GetSubjectStudyTotals_AggregatesCompletedAndExcludesCancelled()
    {
        var mathId = Guid.NewGuid();
        var math = new Subject { Id = mathId, UserId = _userId, Name = "Math", ColorHex = "#FF0000" };
        _subjects.Add(math);

        _sessions.AddRange(new[]
        {
            new StudySession { UserId = _userId, SubjectId = mathId, Subject = math, StartTime = DateTime.UtcNow.AddHours(-1), AccumulatedSeconds = 1800, DurationMinutes = 30, IsCompleted = true, IsCancelled = false },
            new StudySession { UserId = _userId, SubjectId = mathId, Subject = math, StartTime = DateTime.UtcNow.AddDays(-2), AccumulatedSeconds = 1200, DurationMinutes = 20, IsCompleted = true, IsCancelled = false },
            new StudySession { UserId = _userId, SubjectId = mathId, Subject = math, StartTime = DateTime.UtcNow, AccumulatedSeconds = 900, DurationMinutes = 15, IsCompleted = false, IsCancelled = true }
        });

        var handler = new GetSubjectStudyTotalsQueryHandler(_dbMock.Object, _userMock.Object);
        var totals = await handler.Handle(new GetSubjectStudyTotalsQuery { TimeZoneOffsetMinutes = 0 }, CancellationToken.None);

        totals.Should().HaveCount(1);
        totals[0].SubjectName.Should().Be("Math");
        totals[0].TotalMinutes.Should().Be(50);
        totals[0].TodayMinutes.Should().Be(30);
        totals[0].SessionCount.Should().Be(2);
    }

    [Fact]
    public async Task StartStudySession_WithStudyModeAndClientId_IsIdempotent()
    {
        var handler = new StartStudySessionCommandHandler(_dbMock.Object, _userMock.Object);

        var first = await handler.Handle(new StartStudySessionCommand
        {
            Title = "Pomodoro Run",
            StudyMode = "Pomodoro",
            TargetDurationSeconds = 1500,
            BreakDurationSeconds = 300,
            ClientSessionId = "mot-start-1"
        }, CancellationToken.None);

        var second = await handler.Handle(new StartStudySessionCommand
        {
            Title = "Pomodoro Run",
            StudyMode = "Pomodoro",
            TargetDurationSeconds = 1500,
            BreakDurationSeconds = 300,
            ClientSessionId = "mot-start-1"
        }, CancellationToken.None);

        first.Id.Should().Be(second.Id);
        first.StudyMode.Should().Be("Pomodoro");
        first.TargetDurationSeconds.Should().Be(1500);
        _sessions.Should().HaveCount(1);
    }
}
