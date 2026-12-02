using System;
using System.Collections.Generic;
using System.Security.Claims;
using System.Threading;
using System.Threading.Tasks;
using FluentAssertions;
using Microsoft.AspNetCore.SignalR;
using Moq;
using MOT.Api.Hubs;
using MOT.Application.Common.Interfaces;
using MOT.Domain.Entities;
using MOT.Tests.Common;
using Xunit;

namespace MOT.Tests.Classrooms;

public class ClassroomHubTests
{
    private readonly ClassroomVideoRoomTracker _tracker = new();
    private readonly Mock<IAppDbContext> _dbMock = new();
    private readonly List<User> _users = new();

    public ClassroomHubTests()
    {
        _dbMock.Setup(d => d.Users).Returns(MockDbSetHelper.CreateMockDbSet(_users).Object);
    }

    private (ClassroomHub Hub, Mock<ISingleClientProxy> CallerProxy, Mock<IClientProxy> OthersProxy, Mock<ISingleClientProxy> TargetProxy, Mock<IGroupManager> GroupsMock)
        CreateHub(Guid? userId, string connectionId)
    {
        var clientsMock = new Mock<IHubCallerClients>();
        var callerProxy = new Mock<ISingleClientProxy>();
        var othersProxy = new Mock<IClientProxy>();
        var targetProxy = new Mock<ISingleClientProxy>();
        var groupsMock = new Mock<IGroupManager>();
        var contextMock = new Mock<HubCallerContext>();

        contextMock.Setup(c => c.ConnectionId).Returns(connectionId);
        if (userId.HasValue)
        {
            var identity = new ClaimsIdentity(new[]
            {
                new Claim(ClaimTypes.NameIdentifier, userId.Value.ToString())
            }, "Test");
            contextMock.Setup(c => c.User).Returns(new ClaimsPrincipal(identity));
        }

        clientsMock.Setup(c => c.Caller).Returns(callerProxy.Object);
        clientsMock.Setup(c => c.OthersInGroup(It.IsAny<string>())).Returns(othersProxy.Object);
        clientsMock.Setup(c => c.Group(It.IsAny<string>())).Returns(othersProxy.Object);
        clientsMock.Setup(c => c.Client(It.IsAny<string>())).Returns(targetProxy.Object);

        var hub = new ClassroomHub(_tracker, _dbMock.Object)
        {
            Clients = clientsMock.Object,
            Groups = groupsMock.Object,
            Context = contextMock.Object
        };

        return (hub, callerProxy, othersProxy, targetProxy, groupsMock);
    }

    [Fact]
    public async Task JoinVideoRoom_WhenAuthenticated_JoinsAndNotifiesOthers()
    {
        var userA = Guid.NewGuid();
        var userB = Guid.NewGuid();
        _users.Add(new User { Id = userA, DisplayName = "Alice" });
        _users.Add(new User { Id = userB, DisplayName = "Bob" });

        var (hubA, _, _, _, _) = CreateHub(userA, "conn-a");
        var existingForA = await hubA.JoinVideoRoom("CS101", true, true);
        existingForA.Should().BeEmpty();

        var (hubB, _, othersB, _, _) = CreateHub(userB, "conn-b");
        var existingForB = await hubB.JoinVideoRoom("CS101", true, false);

        existingForB.Should().HaveCount(1);
        existingForB[0].Username.Should().Be("Alice");
        othersB.Verify(p => p.SendCoreAsync("ParticipantJoined", It.IsAny<object[]>(), It.IsAny<CancellationToken>()), Times.Once);
    }

    [Fact]
    public async Task JoinVideoRoom_WhenUnauthenticated_ThrowsHubException()
    {
        var (hub, _, _, _, _) = CreateHub(null, "conn-anon");
        Func<Task> act = () => hub.JoinVideoRoom("CS101", true, true);
        await act.Should().ThrowAsync<HubException>();
    }

    [Fact]
    public async Task SendOffer_BetweenRoomParticipants_RelaysToTarget()
    {
        var userA = Guid.NewGuid();
        var userB = Guid.NewGuid();
        _users.Add(new User { Id = userA, DisplayName = "Alice" });
        _users.Add(new User { Id = userB, DisplayName = "Bob" });

        var (hubA, _, _, targetA, _) = CreateHub(userA, "conn-a");
        var (hubB, _, _, _, _) = CreateHub(userB, "conn-b");
        await hubA.JoinVideoRoom("CS101", true, true);
        await hubB.JoinVideoRoom("CS101", true, true);

        await hubA.SendOffer("CS101", "conn-b", "v=0...", "offer");
        targetA.Verify(p => p.SendCoreAsync("ReceiveOffer", It.Is<object[]>(args => (string)args[0] == "conn-a"), It.IsAny<CancellationToken>()), Times.Once);
    }

    [Fact]
    public async Task SendOffer_WhenSenderNotInRoom_ThrowsHubException()
    {
        var userA = Guid.NewGuid();
        var userB = Guid.NewGuid();
        _users.Add(new User { Id = userB, DisplayName = "Bob" });

        var (hubB, _, _, _, _) = CreateHub(userB, "conn-b");
        await hubB.JoinVideoRoom("CS101", true, true);

        var (hubOutsider, _, _, _, _) = CreateHub(userA, "conn-outsider");
        Func<Task> act = () => hubOutsider.SendOffer("CS101", "conn-b", "v=0...", "offer");
        await act.Should().ThrowAsync<HubException>();
    }

    [Fact]
    public async Task SendIceCandidate_WhenTargetInDifferentRoom_ThrowsHubException()
    {
        var userA = Guid.NewGuid();
        var userB = Guid.NewGuid();
        _users.Add(new User { Id = userA, DisplayName = "Alice" });
        _users.Add(new User { Id = userB, DisplayName = "Bob" });

        var (hubA, _, _, _, _) = CreateHub(userA, "conn-a");
        var (hubB, _, _, _, _) = CreateHub(userB, "conn-b");
        await hubA.JoinVideoRoom("Room1", true, true);
        await hubB.JoinVideoRoom("Room2", true, true);

        Func<Task> act = () => hubA.SendIceCandidate("Room1", "conn-b", "candidate:1", "0", 0);
        await act.Should().ThrowAsync<HubException>();
    }

    [Fact]
    public async Task OnDisconnectedAsync_RemovesParticipantAndNotifiesOthers()
    {
        var userA = Guid.NewGuid();
        _users.Add(new User { Id = userA, DisplayName = "Alice" });

        var (hubA, _, othersA, _, _) = CreateHub(userA, "conn-a");
        await hubA.JoinVideoRoom("CS101", true, true);

        await hubA.OnDisconnectedAsync(null);
        _tracker.IsParticipantInRoom("CS101", "conn-a").Should().BeFalse();
        othersA.Verify(p => p.SendCoreAsync("ParticipantLeft", It.Is<object[]>(args => (string)args[0] == "conn-a"), It.IsAny<CancellationToken>()), Times.Once);
    }

    [Fact]
    public async Task JoinVideoRoom_EnforcesMaxSixParticipants()
    {
        for (var i = 0; i < 6; i++)
        {
            var uid = Guid.NewGuid();
            _users.Add(new User { Id = uid, DisplayName = $"User{i}" });
            var (hub, _, _, _, _) = CreateHub(uid, $"conn-{i}");
            await hub.JoinVideoRoom("FullRoom", true, true);
        }

        var extraUser = Guid.NewGuid();
        _users.Add(new User { Id = extraUser, DisplayName = "User7" });
        var (hub7, _, _, _, _) = CreateHub(extraUser, "conn-7");
        Func<Task> act = () => hub7.JoinVideoRoom("FullRoom", true, true);

        await act.Should().ThrowAsync<HubException>();
    }
}
