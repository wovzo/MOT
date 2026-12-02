using System;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
using FluentAssertions;
using Moq;
using MOT.Api.Hubs;
using MOT.Application.Common.Interfaces;
using MOT.Application.Social;
using MOT.Domain.Entities;
using MOT.Tests.Common;
using Xunit;

namespace MOT.Tests.Social;

public class Phase6DPresenceActivityTests
{
    [Fact]
    public void SocialPresenceTracker_HandlesMultiDeviceStatePriorityAndStaleCleanup()
    {
        var tracker = new SocialPresenceTracker();
        var userId = Guid.NewGuid();

        var p1 = tracker.AddConnection(userId, "conn-web", "Online");
        p1.IsOnline.Should().BeTrue();
        p1.ActivityState.Should().Be("Online");

        // Second device enters InLiveVideo -> higher priority
        var p2 = tracker.AddConnection(userId, "conn-mobile", "InLiveVideo");
        p2.IsOnline.Should().BeTrue();
        p2.ActivityState.Should().Be("InLiveVideo");

        // Disconnecting mobile still keeps web online
        var afterMobileDrop = tracker.RemoveConnection("conn-mobile");
        afterMobileDrop.Should().NotBeNull();
        afterMobileDrop!.Value.Presence.IsOnline.Should().BeTrue();
        afterMobileDrop.Value.Presence.ActivityState.Should().Be("Online");

        // Disconnecting last connection marks Offline
        var afterWebDrop = tracker.RemoveConnection("conn-web");
        afterWebDrop.Should().NotBeNull();
        afterWebDrop!.Value.Presence.IsOnline.Should().BeFalse();
        afterWebDrop.Value.Presence.ActivityState.Should().Be("Offline");
    }

    [Fact]
    public async Task GetGroupActivity_EnforcesPrivateAccessAndPaginates()
    {
        var aliceId = Guid.NewGuid();
        var bobId = Guid.NewGuid();
        var groupId = Guid.NewGuid();

        var dbMock = new Mock<IAppDbContext>();
        var currentUserMock = new Mock<ICurrentUserService>();
        currentUserMock.Setup(u => u.UserId).Returns(bobId.ToString());

        var groups = new List<StudyGroup>
        {
            new StudyGroup { Id = groupId, Name = "Private Group", Visibility = "Private", OwnerId = aliceId }
        };
        var members = new List<StudyGroupMember>
        {
            new StudyGroupMember { GroupId = groupId, UserId = aliceId, Role = "Owner", Status = "Active" }
        };
        var events = new List<GroupActivityEvent>
        {
            new GroupActivityEvent { GroupId = groupId, ActorUserId = aliceId, EventType = "GroupCreated", Summary = "Created", CreatedAt = DateTime.UtcNow.AddMinutes(-2) },
            new GroupActivityEvent { GroupId = groupId, ActorUserId = aliceId, EventType = "SessionCompleted", Summary = "Studied 25m", CreatedAt = DateTime.UtcNow }
        };

        dbMock.Setup(c => c.StudyGroups).Returns(MockDbSetHelper.CreateMockDbSet(groups).Object);
        dbMock.Setup(c => c.StudyGroupMembers).Returns(MockDbSetHelper.CreateMockDbSet(members).Object);
        dbMock.Setup(c => c.GroupActivityEvents).Returns(MockDbSetHelper.CreateMockDbSet(events).Object);

        var handler = new GroupActivityHandlers(dbMock.Object, currentUserMock.Object);

        // Non-member Bob cannot read private group activity
        await FluentActions.Invoking(() =>
                handler.Handle(new GetGroupActivityQuery { GroupId = groupId }, CancellationToken.None))
            .Should().ThrowAsync<UnauthorizedAccessException>();

        // Owner Alice reads paginated activity
        currentUserMock.Setup(u => u.UserId).Returns(aliceId.ToString());
        var page1 = await handler.Handle(new GetGroupActivityQuery { GroupId = groupId, Page = 1, PageSize = 1 }, CancellationToken.None);
        page1.Items.Should().HaveCount(1);
        page1.TotalCount.Should().Be(2);
        page1.HasMore.Should().BeTrue();
        page1.Items[0].EventType.Should().Be("SessionCompleted");
    }
}
