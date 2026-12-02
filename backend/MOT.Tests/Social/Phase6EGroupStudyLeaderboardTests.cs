using System;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
using FluentAssertions;
using Moq;
using MOT.Application.Common.Interfaces;
using MOT.Application.Social;
using MOT.Domain.Entities;
using MOT.Tests.Common;
using Xunit;

namespace MOT.Tests.Social;

public class Phase6EGroupStudyLeaderboardTests
{
    [Fact]
    public async Task GroupStatsAndLeaderboard_CountsOnlyCompletedNonCancelledSessionsAndEnforcesPrivacy()
    {
        var aliceId = Guid.NewGuid();
        var bobId = Guid.NewGuid();
        var outsiderId = Guid.NewGuid();
        var groupId = Guid.NewGuid();

        var alice = new User { Id = aliceId, DisplayName = "Alice", PublicCode = "AL1" };
        var bob = new User { Id = bobId, DisplayName = "Bob", PublicCode = "BO2" };

        var groups = new List<StudyGroup>
        {
            new StudyGroup { Id = groupId, Name = "Private Physics", Visibility = "Private", OwnerId = aliceId }
        };
        var members = new List<StudyGroupMember>
        {
            new StudyGroupMember { GroupId = groupId, UserId = aliceId, User = alice, Role = "Owner", Status = "Active" },
            new StudyGroupMember { GroupId = groupId, UserId = bobId, User = bob, Role = "Member", Status = "Active" }
        };
        var now = DateTime.UtcNow;
        var sessions = new List<StudySession>
        {
            new StudySession { UserId = aliceId, StartTime = now.AddHours(-2), EndTime = now.AddHours(-1), DurationMinutes = 60, IsCompleted = true, IsCancelled = false },
            new StudySession { UserId = bobId, StartTime = now.AddHours(-3), EndTime = now.AddHours(-1), DurationMinutes = 90, IsCompleted = true, IsCancelled = false },
            // Cancelled session must NOT count
            new StudySession { UserId = aliceId, StartTime = now.AddHours(-4), EndTime = now.AddHours(-3), DurationMinutes = 120, IsCompleted = true, IsCancelled = true },
            // Incomplete session must NOT count
            new StudySession { UserId = aliceId, StartTime = now.AddMinutes(-20), DurationMinutes = 20, IsCompleted = false, IsCancelled = false }
        };

        var dbMock = new Mock<IAppDbContext>();
        var currentUserMock = new Mock<ICurrentUserService>();
        currentUserMock.Setup(u => u.UserId).Returns(outsiderId.ToString());

        dbMock.Setup(c => c.StudyGroups).Returns(MockDbSetHelper.CreateMockDbSet(groups).Object);
        dbMock.Setup(c => c.StudyGroupMembers).Returns(MockDbSetHelper.CreateMockDbSet(members).Object);
        dbMock.Setup(c => c.StudySessions).Returns(MockDbSetHelper.CreateMockDbSet(sessions).Object);

        var handler = new GroupStudyStatsHandlers(dbMock.Object, currentUserMock.Object);

        // Outsider cannot view private group stats or join study room
        await FluentActions.Invoking(() =>
                handler.Handle(new GetGroupStudyStatsQuery { GroupId = groupId }, CancellationToken.None))
            .Should().ThrowAsync<UnauthorizedAccessException>();

        await FluentActions.Invoking(() =>
                handler.Handle(new JoinGroupStudyRoomCommand { GroupId = groupId }, CancellationToken.None))
            .Should().ThrowAsync<UnauthorizedAccessException>();

        // Member Alice sees accurate ranking: Bob (90m) #1, Alice (60m) #2
        currentUserMock.Setup(u => u.UserId).Returns(aliceId.ToString());
        var stats = await handler.Handle(new GetGroupStudyStatsQuery { GroupId = groupId, Period = "Weekly" }, CancellationToken.None);
        stats.TotalGroupMinutes.Should().Be(150);
        stats.TotalSessions.Should().Be(2);
        stats.Leaderboard.Should().HaveCount(2);
        stats.Leaderboard[0].UserId.Should().Be(bobId);
        stats.Leaderboard[0].Rank.Should().Be(1);
        stats.Leaderboard[1].UserId.Should().Be(aliceId);
        stats.Leaderboard[1].TotalMinutes.Should().Be(60);

        var roomJoin = await handler.Handle(new JoinGroupStudyRoomCommand { GroupId = groupId }, CancellationToken.None);
        roomJoin.MaxVideoParticipants.Should().Be(6);
    }
}
