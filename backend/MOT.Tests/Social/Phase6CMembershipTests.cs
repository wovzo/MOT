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

public class Phase6CMembershipTests
{
    private readonly Guid _ownerId = Guid.NewGuid();
    private readonly Guid _bobId = Guid.NewGuid();
    private readonly Guid _carolId = Guid.NewGuid();

    private readonly Mock<IAppDbContext> _dbContextMock;
    private readonly Mock<ICurrentUserService> _currentUserMock;

    private readonly List<User> _users = new();
    private readonly List<UserBlock> _blocks = new();
    private readonly List<StudyGroup> _groups = new();
    private readonly List<StudyGroupMember> _members = new();
    private readonly List<GroupInvitation> _invitations = new();
    private readonly List<GroupJoinRequest> _joinRequests = new();
    private readonly List<GroupActivityEvent> _activities = new();

    public Phase6CMembershipTests()
    {
        _dbContextMock = new Mock<IAppDbContext>();
        _currentUserMock = new Mock<ICurrentUserService>();
        _currentUserMock.Setup(u => u.UserId).Returns(_ownerId.ToString());

        _users.AddRange(new[]
        {
            new User { Id = _ownerId, Email = "owner@test.local", DisplayName = "Owner", PublicCode = "OWN001" },
            new User { Id = _bobId, Email = "bob@test.local", DisplayName = "Bob", PublicCode = "BOB002" },
            new User { Id = _carolId, Email = "carol@test.local", DisplayName = "Carol", PublicCode = "CAR003" },
        });

        _dbContextMock.Setup(c => c.Users).Returns(MockDbSetHelper.CreateMockDbSet(_users).Object);
        _dbContextMock.Setup(c => c.UserBlocks).Returns(MockDbSetHelper.CreateMockDbSet(_blocks).Object);
        _dbContextMock.Setup(c => c.StudyGroups).Returns(MockDbSetHelper.CreateMockDbSet(_groups).Object);
        _dbContextMock.Setup(c => c.StudyGroupMembers).Returns(MockDbSetHelper.CreateMockDbSet(_members).Object);
        _dbContextMock.Setup(c => c.GroupInvitations).Returns(MockDbSetHelper.CreateMockDbSet(_invitations).Object);
        _dbContextMock.Setup(c => c.GroupJoinRequests).Returns(MockDbSetHelper.CreateMockDbSet(_joinRequests).Object);
        _dbContextMock.Setup(c => c.GroupActivityEvents).Returns(MockDbSetHelper.CreateMockDbSet(_activities).Object);
        _dbContextMock.Setup(c => c.SaveChangesAsync(It.IsAny<CancellationToken>())).ReturnsAsync(1);
    }

    [Fact]
    public async Task InviteAndAcceptPrivateGroup_EnforcesPermissionsDuplicatesAndCapacity()
    {
        var group = new StudyGroup
        {
            Id = Guid.NewGuid(),
            Name = "Private Elite",
            Visibility = "Private",
            MaxMembers = 2,
            OwnerId = _ownerId
        };
        _groups.Add(group);
        _members.Add(new StudyGroupMember { GroupId = group.Id, UserId = _ownerId, Role = "Owner", Status = "Active" });

        var handler = new StudyGroupMembershipHandlers(_dbContextMock.Object, _currentUserMock.Object);

        // Invite Bob
        var inv = await handler.Handle(new InviteToGroupCommand { GroupId = group.Id, InviteeUserId = _bobId }, CancellationToken.None);
        inv.Status.Should().Be("Pending");

        // Duplicate invite fails
        await FluentActions.Invoking(() =>
                handler.Handle(new InviteToGroupCommand { GroupId = group.Id, InviteeUserId = _bobId }, CancellationToken.None))
            .Should().ThrowAsync<InvalidOperationException>();

        // Bob accepts
        _currentUserMock.Setup(u => u.UserId).Returns(_bobId.ToString());
        var accepted = await handler.Handle(new RespondGroupInvitationCommand { InvitationId = inv.Id, Accept = true }, CancellationToken.None);
        accepted.Status.Should().Be("Accepted");
        _members.Count(m => m.Status == "Active").Should().Be(2);

        // Capacity reached (2/2) -> Owner cannot invite Carol
        _currentUserMock.Setup(u => u.UserId).Returns(_ownerId.ToString());
        await FluentActions.Invoking(() =>
                handler.Handle(new InviteToGroupCommand { GroupId = group.Id, InviteeUserId = _carolId }, CancellationToken.None))
            .Should().ThrowAsync<InvalidOperationException>();
    }

    [Fact]
    public async Task JoinRequestApproval_RolePromotion_OwnerLeaveGuard_AndOwnershipTransfer()
    {
        var group = new StudyGroup
        {
            Id = Guid.NewGuid(),
            Name = "Approval Math",
            Visibility = "Public",
            JoinPolicy = "ApprovalRequired",
            MaxMembers = 10,
            OwnerId = _ownerId
        };
        _groups.Add(group);
        _members.Add(new StudyGroupMember { GroupId = group.Id, UserId = _ownerId, Role = "Owner", Status = "Active" });

        var req = new GroupJoinRequest
        {
            Id = Guid.NewGuid(),
            GroupId = group.Id,
            UserId = _bobId,
            User = _users[1],
            Group = group,
            Status = "Pending"
        };
        _joinRequests.Add(req);

        var handler = new StudyGroupMembershipHandlers(_dbContextMock.Object, _currentUserMock.Object);

        // Non-admin Bob cannot approve
        _currentUserMock.Setup(u => u.UserId).Returns(_bobId.ToString());
        await FluentActions.Invoking(() =>
                handler.Handle(new RespondJoinRequestCommand { RequestId = req.Id, Approve = true }, CancellationToken.None))
            .Should().ThrowAsync<UnauthorizedAccessException>();

        // Owner approves Bob
        _currentUserMock.Setup(u => u.UserId).Returns(_ownerId.ToString());
        var approved = await handler.Handle(new RespondJoinRequestCommand { RequestId = req.Id, Approve = true }, CancellationToken.None);
        approved.Status.Should().Be("Approved");

        // Owner promotes Bob to Admin
        var promoted = await handler.Handle(new UpdateMemberRoleCommand { GroupId = group.Id, TargetUserId = _bobId, Role = "Admin" }, CancellationToken.None);
        promoted.Role.Should().Be("Admin");

        // Owner cannot leave without transferring ownership
        await FluentActions.Invoking(() =>
                handler.Handle(new LeaveStudyGroupCommand { GroupId = group.Id }, CancellationToken.None))
            .Should().ThrowAsync<InvalidOperationException>();

        // Transfer ownership to Bob -> old owner becomes Admin and can leave
        await handler.Handle(new TransferGroupOwnershipCommand { GroupId = group.Id, NewOwnerUserId = _bobId }, CancellationToken.None);
        group.OwnerId.Should().Be(_bobId);
        await handler.Handle(new LeaveStudyGroupCommand { GroupId = group.Id }, CancellationToken.None);
        _members.Single(m => m.UserId == _ownerId).Status.Should().Be("Left");
    }
}
