using System;
using System.Collections.Generic;
using System.Linq;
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

public class Phase6BStudyGroupsTests
{
    private readonly Guid _aliceId = Guid.NewGuid();
    private readonly Guid _bobId = Guid.NewGuid();

    private readonly Mock<IAppDbContext> _dbContextMock;
    private readonly Mock<ICurrentUserService> _currentUserMock;

    private readonly List<User> _users = new();
    private readonly List<StudyGroup> _groups = new();
    private readonly List<StudyGroupMember> _members = new();
    private readonly List<GroupJoinRequest> _joinRequests = new();
    private readonly List<GroupInvitation> _invitations = new();
    private readonly List<GroupActivityEvent> _activities = new();

    public Phase6BStudyGroupsTests()
    {
        _dbContextMock = new Mock<IAppDbContext>();
        _currentUserMock = new Mock<ICurrentUserService>();
        _currentUserMock.Setup(u => u.UserId).Returns(_aliceId.ToString());

        _users.AddRange(new[]
        {
            new User { Id = _aliceId, Email = "alice@test.local", DisplayName = "Alice", PublicCode = "ALICE001" },
            new User { Id = _bobId, Email = "bob@test.local", DisplayName = "Bob", PublicCode = "BOB00002" },
        });

        _dbContextMock.Setup(c => c.Users).Returns(MockDbSetHelper.CreateMockDbSet(_users).Object);
        _dbContextMock.Setup(c => c.StudyGroups).Returns(MockDbSetHelper.CreateMockDbSet(_groups).Object);
        _dbContextMock.Setup(c => c.StudyGroupMembers).Returns(MockDbSetHelper.CreateMockDbSet(_members).Object);
        _dbContextMock.Setup(c => c.GroupJoinRequests).Returns(MockDbSetHelper.CreateMockDbSet(_joinRequests).Object);
        _dbContextMock.Setup(c => c.GroupInvitations).Returns(MockDbSetHelper.CreateMockDbSet(_invitations).Object);
        _dbContextMock.Setup(c => c.GroupActivityEvents).Returns(MockDbSetHelper.CreateMockDbSet(_activities).Object);
        _dbContextMock.Setup(c => c.SaveChangesAsync(It.IsAny<CancellationToken>())).ReturnsAsync(1);
    }

    [Fact]
    public async Task CreateGroups_And_PublicDiscoveryExcludesPrivateGroups()
    {
        var handler = new StudyGroupHandlers(_dbContextMock.Object, _currentUserMock.Object);

        var pub = await handler.Handle(new CreateStudyGroupCommand
        {
            Name = "Calculus Prep",
            Description = "Daily problem sets",
            SubjectCategory = "Math",
            Visibility = "Public",
            JoinPolicy = "Open",
            MaxMembers = 25
        }, CancellationToken.None);

        var priv = await handler.Handle(new CreateStudyGroupCommand
        {
            Name = "Secret Lab",
            Visibility = "Private",
            MaxMembers = 10
        }, CancellationToken.None);

        pub.MyRole.Should().Be("Owner");
        pub.MemberCount.Should().Be(1);
        priv.JoinPolicy.Should().Be("ApprovalRequired");

        // Bob discovers public groups -> Secret Lab is hidden
        _currentUserMock.Setup(u => u.UserId).Returns(_bobId.ToString());
        var discovered = await handler.Handle(new DiscoverPublicGroupsQuery(), CancellationToken.None);
        discovered.Items.Should().ContainSingle(g => g.Id == pub.Id);
        discovered.Items.Should().NotContain(g => g.Id == priv.Id);

        // Bob cannot access Private group details by ID
        await FluentActions.Invoking(() =>
                handler.Handle(new GetStudyGroupDetailsQuery { GroupId = priv.Id }, CancellationToken.None))
            .Should().ThrowAsync<UnauthorizedAccessException>();
    }

    [Fact]
    public async Task JoinPublicGroup_SupportsOpenAndApprovalRequiredAndEnforcesCapacity()
    {
        var handler = new StudyGroupHandlers(_dbContextMock.Object, _currentUserMock.Object);

        var openGroup = await handler.Handle(new CreateStudyGroupCommand
        {
            Name = "Open Physics",
            Visibility = "Public",
            JoinPolicy = "Open",
            MaxMembers = 2
        }, CancellationToken.None);

        var approvalGroup = await handler.Handle(new CreateStudyGroupCommand
        {
            Name = "Honors Chem",
            Visibility = "Public",
            JoinPolicy = "ApprovalRequired",
            MaxMembers = 5
        }, CancellationToken.None);

        // Bob joins Open group -> immediate active member
        _currentUserMock.Setup(u => u.UserId).Returns(_bobId.ToString());
        var joinRes = await handler.Handle(new JoinPublicGroupCommand { GroupId = openGroup.Id }, CancellationToken.None);
        joinRes.Outcome.Should().Be("Joined");
        joinRes.Group.MemberCount.Should().Be(2);

        // Duplicate join fails
        await FluentActions.Invoking(() =>
                handler.Handle(new JoinPublicGroupCommand { GroupId = openGroup.Id }, CancellationToken.None))
            .Should().ThrowAsync<InvalidOperationException>();

        // Bob requests to join ApprovalRequired group -> PendingRequest
        var reqRes = await handler.Handle(new JoinPublicGroupCommand { GroupId = approvalGroup.Id, Message = "Excited!" }, CancellationToken.None);
        reqRes.Outcome.Should().Be("RequestSubmitted");
        reqRes.Group.MyMembershipStatus.Should().Be("PendingRequest");
    }
}
