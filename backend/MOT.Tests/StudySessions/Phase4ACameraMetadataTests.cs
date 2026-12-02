using System;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
using FluentAssertions;
using Moq;
using MOT.Application.Common.Interfaces;
using MOT.Application.Gamification;
using MOT.Application.StudySessions;
using MOT.Domain.Entities;
using MOT.Tests.Common;
using Xunit;

namespace MOT.Tests.StudySessions;

public class Phase4ACameraMetadataTests
{
    private readonly Mock<IAppDbContext> _dbMock = new();
    private readonly Mock<ICurrentUserService> _userMock = new();
    private readonly Mock<IGamificationService> _gamificationMock = new();
    private readonly Mock<IAchievementService> _achievementMock = new();
    private readonly Guid _userId = Guid.NewGuid();
    private readonly List<StudySession> _sessions = new();

    public Phase4ACameraMetadataTests()
    {
        _userMock.Setup(u => u.UserId).Returns(_userId.ToString());
        _dbMock.Setup(d => d.StudySessions).Returns(MockDbSetHelper.CreateMockDbSet(_sessions).Object);
        _dbMock.Setup(d => d.SaveChangesAsync(It.IsAny<CancellationToken>())).ReturnsAsync(1);
    }

    [Fact]
    public async Task EndStudySession_WithCameraMetadata_PersistsCameraFields()
    {
        var session = new StudySession
        {
            Id = Guid.NewGuid(),
            UserId = _userId,
            ActiveUserId = _userId,
            Title = "Camera Focus",
            StartTime = DateTime.UtcNow.AddMinutes(-20),
            LastResumedAt = DateTime.UtcNow.AddMinutes(-20),
            IsCompleted = false
        };
        _sessions.Add(session);

        var handler = new EndStudySessionCommandHandler(
            _dbMock.Object, _userMock.Object, _gamificationMock.Object, _achievementMock.Object);

        var dto = await handler.Handle(new EndStudySessionCommand
        {
            SessionId = session.Id,
            WasCameraEnabled = true,
            CameraEnabledSeconds = 900
        }, CancellationToken.None);

        dto.WasCameraEnabled.Should().BeTrue();
        dto.CameraEnabledSeconds.Should().Be(900);
        session.WasCameraEnabled.Should().BeTrue();
        session.CameraEnabledSeconds.Should().Be(900);
    }

    [Fact]
    public async Task EndStudySession_WithoutCameraMetadata_SucceedsWithDefaults()
    {
        var session = new StudySession
        {
            Id = Guid.NewGuid(),
            UserId = _userId,
            ActiveUserId = _userId,
            Title = "No Camera Focus",
            StartTime = DateTime.UtcNow.AddMinutes(-15),
            LastResumedAt = DateTime.UtcNow.AddMinutes(-15),
            IsCompleted = false
        };
        _sessions.Add(session);

        var handler = new EndStudySessionCommandHandler(
            _dbMock.Object, _userMock.Object, _gamificationMock.Object, _achievementMock.Object);

        var dto = await handler.Handle(new EndStudySessionCommand
        {
            SessionId = session.Id
        }, CancellationToken.None);

        dto.IsCompleted.Should().BeTrue();
        dto.WasCameraEnabled.Should().BeFalse();
        dto.CameraEnabledSeconds.Should().Be(0);
    }

    [Fact]
    public async Task SyncOfflineSession_PersistsCameraMetadata()
    {
        var handler = new SyncOfflineStudySessionCommandHandler(
            _dbMock.Object, _userMock.Object, _gamificationMock.Object, _achievementMock.Object);

        var start = DateTime.UtcNow.AddMinutes(-30);
        var dto = await handler.Handle(new SyncOfflineStudySessionCommand
        {
            ClientSessionId = "mot-cam-offline-1",
            Title = "Offline Camera Study",
            StartTimeUtc = start,
            EndTimeUtc = start.AddMinutes(30),
            AccumulatedSeconds = 1800,
            IsCompleted = true,
            WasCameraEnabled = true,
            CameraEnabledSeconds = 1200
        }, CancellationToken.None);

        dto.WasCameraEnabled.Should().BeTrue();
        dto.CameraEnabledSeconds.Should().Be(1200);
    }
}
