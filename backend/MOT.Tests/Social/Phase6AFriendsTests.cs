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

public class Phase6AFriendsTests
{
    private readonly Guid _aliceId = Guid.NewGuid();
    private readonly Guid _bobId = Guid.NewGuid();
    private readonly Guid _carolId = Guid.NewGuid();

    private readonly Mock<IAppDbContext> _dbContextMock;
    private readonly Mock<ICurrentUserService> _currentUserMock;

    private readonly List<User> _users = new();
    private readonly List<Friendship> _friendships = new();
    private readonly List<UserBlock> _blocks = new();

    public Phase6AFriendsTests()
    {
        _dbContextMock = new Mock<IAppDbContext>();
        _currentUserMock = new Mock<ICurrentUserService>();
        _currentUserMock.Setup(u => u.UserId).Returns(_aliceId.ToString());

        _users.AddRange(new[]
        {
            new User { Id = _aliceId, Email = "alice@secret.test", DisplayName = "Alice", PublicCode = "ALICE001", Level = 3, XP = 300 },
            new User { Id = _bobId, Email = "bob@secret.test", DisplayName = "Bob Builder", PublicCode = "BOB00002", Level = 4, XP = 450 },
            new User { Id = _carolId, Email = "carol@secret.test", DisplayName = "Carol Scholar", PublicCode = "CAROL003", Level = 2, XP = 120 },
        });

        _dbContextMock.Setup(c => c.Users).Returns(MockDbSetHelper.CreateMockDbSet(_users).Object);
        _dbContextMock.Setup(c => c.Friendships).Returns(MockDbSetHelper.CreateMockDbSet(_friendships).Object);
        _dbContextMock.Setup(c => c.UserBlocks).Returns(MockDbSetHelper.CreateMockDbSet(_blocks).Object);
        _dbContextMock.Setup(c => c.SaveChangesAsync(It.IsAny<CancellationToken>())).ReturnsAsync(1);
    }

    [Fact]
    public async Task DiscoverUsers_ExcludesSelfAndBlocked_SearchesDisplayNameAndPublicCode()
    {
        var handler = new FriendsHandlers(_dbContextMock.Object, _currentUserMock.Object);

        var all = await handler.Handle(new DiscoverUsersQuery(), CancellationToken.None);
        all.Items.Should().HaveCount(2);
        all.Items.Should().NotContain(u => u.UserId == _aliceId);

        var byCode = await handler.Handle(new DiscoverUsersQuery { Query = "CAROL003" }, CancellationToken.None);
        byCode.Items.Should().ContainSingle(u => u.UserId == _carolId);

        // Block Carol -> excluded from discovery
        _blocks.Add(new UserBlock { BlockerId = _aliceId, BlockedUserId = _carolId });
        var afterBlock = await handler.Handle(new DiscoverUsersQuery(), CancellationToken.None);
        afterBlock.Items.Should().ContainSingle(u => u.UserId == _bobId);
    }

    [Fact]
    public async Task SendFriendRequest_PreventsSelfAndDuplicates_AndAutoAcceptsOpposite()
    {
        var handler = new FriendsHandlers(_dbContextMock.Object, _currentUserMock.Object);

        await FluentActions.Invoking(() =>
                handler.Handle(new SendFriendRequestCommand { TargetUserId = _aliceId }, CancellationToken.None))
            .Should().ThrowAsync<InvalidOperationException>();

        var req = await handler.Handle(new SendFriendRequestCommand { TargetUserId = _bobId }, CancellationToken.None);
        req.Status.Should().Be("Pending");

        // Duplicate pending fails
        await FluentActions.Invoking(() =>
                handler.Handle(new SendFriendRequestCommand { TargetUserId = _bobId }, CancellationToken.None))
            .Should().ThrowAsync<InvalidOperationException>();

        // Bob sends request back to Alice -> auto-accepts!
        _currentUserMock.Setup(u => u.UserId).Returns(_bobId.ToString());
        var autoAccepted = await handler.Handle(new SendFriendRequestCommand { TargetUserId = _aliceId }, CancellationToken.None);
        autoAccepted.Status.Should().Be("Accepted");
    }

    [Fact]
    public async Task AcceptRejectCancelAndRemoveFriend_EnforcesOwnershipAndStateTransitions()
    {
        var handler = new FriendsHandlers(_dbContextMock.Object, _currentUserMock.Object);
        var sent = await handler.Handle(new SendFriendRequestCommand { TargetUserId = _bobId }, CancellationToken.None);

        // Alice cannot accept her own outgoing request
        await FluentActions.Invoking(() =>
                handler.Handle(new RespondFriendRequestCommand { FriendshipId = sent.FriendshipId, Accept = true }, CancellationToken.None))
            .Should().ThrowAsync<KeyNotFoundException>();

        // Bob accepts
        _currentUserMock.Setup(u => u.UserId).Returns(_bobId.ToString());
        // Hydrate navigation for GetFriendsQuery
        _friendships.First().Requester = _users.First(u => u.Id == _aliceId);
        _friendships.First().Addressee = _users.First(u => u.Id == _bobId);

        var accepted = await handler.Handle(new RespondFriendRequestCommand { FriendshipId = sent.FriendshipId, Accept = true }, CancellationToken.None);
        accepted.Status.Should().Be("Accepted");

        var bobFriends = await handler.Handle(new GetFriendsQuery(), CancellationToken.None);
        bobFriends.Should().ContainSingle(f => f.UserId == _aliceId);

        // Remove friend
        await handler.Handle(new RemoveFriendCommand { FriendUserId = _aliceId }, CancellationToken.None);
        var afterRemove = await handler.Handle(new GetFriendsQuery(), CancellationToken.None);
        afterRemove.Should().BeEmpty();
    }

    [Fact]
    public async Task BlockAndUnblock_CancelsFriendshipAndBlocksRequests()
    {
        var handler = new FriendsHandlers(_dbContextMock.Object, _currentUserMock.Object);
        _friendships.Add(new Friendship
        {
            RequesterId = _aliceId,
            AddresseeId = _bobId,
            Status = "Accepted"
        });

        await handler.Handle(new BlockUserCommand { TargetUserId = _bobId }, CancellationToken.None);
        _friendships.Single().Status.Should().Be("Cancelled");

        // Bob cannot send friend request to Alice while blocked
        _currentUserMock.Setup(u => u.UserId).Returns(_bobId.ToString());
        await FluentActions.Invoking(() =>
                handler.Handle(new SendFriendRequestCommand { TargetUserId = _aliceId }, CancellationToken.None))
            .Should().ThrowAsync<InvalidOperationException>();

        // Alice unblocks Bob
        _currentUserMock.Setup(u => u.UserId).Returns(_aliceId.ToString());
        await handler.Handle(new UnblockUserCommand { TargetUserId = _bobId }, CancellationToken.None);
        _blocks.Should().BeEmpty();
    }
}
