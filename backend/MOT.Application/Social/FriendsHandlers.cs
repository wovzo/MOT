using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using MOT.Application.Common.Interfaces;
using MOT.Application.Notifications;
using MOT.Domain.Entities;

namespace MOT.Application.Social;

public record PublicUserDto(
    Guid UserId,
    string DisplayName,
    string PublicCode,
    int Level,
    int XP,
    int CurrentStreak,
    string RelationshipStatus,
    Guid? FriendshipId);

public record PagedUsersDto(
    List<PublicUserDto> Items,
    int Page,
    int PageSize,
    int TotalCount,
    bool HasMore);

public record FriendRequestDto(
    Guid FriendshipId,
    Guid UserId,
    string DisplayName,
    string PublicCode,
    int Level,
    string Status,
    DateTime CreatedAt);

public record FriendDto(
    Guid FriendshipId,
    Guid UserId,
    string DisplayName,
    string PublicCode,
    int Level,
    int XP,
    int CurrentStreak,
    DateTime FriendsSince);

public class DiscoverUsersQuery : IRequest<PagedUsersDto>
{
    public string? Query { get; set; }
    public int Page { get; set; } = 1;
    public int PageSize { get; set; } = 20;
}

public class GetPublicUserProfileQuery : IRequest<PublicUserDto>
{
    public Guid TargetUserId { get; set; }
}

public class GetFriendsQuery : IRequest<List<FriendDto>>
{
    public string? Search { get; set; }
}

public class GetIncomingFriendRequestsQuery : IRequest<List<FriendRequestDto>> { }
public class GetOutgoingFriendRequestsQuery : IRequest<List<FriendRequestDto>> { }
public class GetBlockedUsersQuery : IRequest<List<PublicUserDto>> { }

public class SendFriendRequestCommand : IRequest<FriendRequestDto>
{
    public Guid TargetUserId { get; set; }
}

public class RespondFriendRequestCommand : IRequest<FriendRequestDto>
{
    public Guid FriendshipId { get; set; }
    public bool Accept { get; set; }
}

public class CancelFriendRequestCommand : IRequest<Unit>
{
    public Guid FriendshipId { get; set; }
}

public class RemoveFriendCommand : IRequest<Unit>
{
    public Guid FriendUserId { get; set; }
}

public class BlockUserCommand : IRequest<Unit>
{
    public Guid TargetUserId { get; set; }
}

public class UnblockUserCommand : IRequest<Unit>
{
    public Guid TargetUserId { get; set; }
}

public class SendFriendRequestCommandValidator : AbstractValidator<SendFriendRequestCommand>
{
    public SendFriendRequestCommandValidator()
    {
        RuleFor(x => x.TargetUserId).NotEmpty();
    }
}

public class FriendsHandlers :
    IRequestHandler<DiscoverUsersQuery, PagedUsersDto>,
    IRequestHandler<GetPublicUserProfileQuery, PublicUserDto>,
    IRequestHandler<GetFriendsQuery, List<FriendDto>>,
    IRequestHandler<GetIncomingFriendRequestsQuery, List<FriendRequestDto>>,
    IRequestHandler<GetOutgoingFriendRequestsQuery, List<FriendRequestDto>>,
    IRequestHandler<GetBlockedUsersQuery, List<PublicUserDto>>,
    IRequestHandler<SendFriendRequestCommand, FriendRequestDto>,
    IRequestHandler<RespondFriendRequestCommand, FriendRequestDto>,
    IRequestHandler<CancelFriendRequestCommand, Unit>,
    IRequestHandler<RemoveFriendCommand, Unit>,
    IRequestHandler<BlockUserCommand, Unit>,
    IRequestHandler<UnblockUserCommand, Unit>
{
    private readonly IAppDbContext _context;
    private readonly ICurrentUserService _currentUserService;
    private readonly INotificationService? _notifications;

    public FriendsHandlers(
        IAppDbContext context,
        ICurrentUserService currentUserService,
        INotificationService? notifications = null)
    {
        _context = context;
        _currentUserService = currentUserService;
        _notifications = notifications;
    }

    private Guid GetUserId()
    {
        var userIdStr = _currentUserService.UserId ?? throw new UnauthorizedAccessException();
        if (!Guid.TryParse(userIdStr, out var userId))
            throw new UnauthorizedAccessException();
        return userId;
    }

    private static (string Status, Guid? FriendshipId) ResolveRelationship(
        Guid currentUserId,
        Guid targetUserId,
        IEnumerable<Friendship> friendships,
        IEnumerable<UserBlock> blocks)
    {
        if (blocks.Any(b => b.BlockerId == currentUserId && b.BlockedUserId == targetUserId))
            return ("Blocked", null);
        if (blocks.Any(b => b.BlockerId == targetUserId && b.BlockedUserId == currentUserId))
            return ("BlockedBy", null);

        var rel = friendships.FirstOrDefault(f =>
            (f.RequesterId == currentUserId && f.AddresseeId == targetUserId) ||
            (f.RequesterId == targetUserId && f.AddresseeId == currentUserId));

        if (rel == null) return ("None", null);
        if (rel.Status == "Accepted") return ("Friends", rel.Id);
        if (rel.Status == "Pending")
        {
            return rel.RequesterId == currentUserId
                ? ("RequestSent", rel.Id)
                : ("RequestReceived", rel.Id);
        }
        return ("None", null);
    }

    public async Task<PagedUsersDto> Handle(DiscoverUsersQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var page = Math.Max(1, request.Page);
        var pageSize = Math.Clamp(request.PageSize, 1, 50);

        var blocks = await _context.UserBlocks
            .AsNoTracking()
            .Where(b => b.BlockerId == userId || b.BlockedUserId == userId)
            .ToListAsync(cancellationToken);

        var blockedIds = blocks
            .Select(b => b.BlockerId == userId ? b.BlockedUserId : b.BlockerId)
            .ToHashSet();

        var usersQuery = _context.Users
            .AsNoTracking()
            .Where(u => u.Id != userId && !blockedIds.Contains(u.Id));

        if (!string.IsNullOrWhiteSpace(request.Query))
        {
            var term = request.Query.Trim().ToLowerInvariant();
            usersQuery = usersQuery.Where(u =>
                u.DisplayName.ToLower().Contains(term) ||
                u.PublicCode.ToLower().Contains(term));
        }

        var totalCount = await usersQuery.CountAsync(cancellationToken);
        var pageUsers = await usersQuery
            .OrderByDescending(u => u.XP)
            .ThenBy(u => u.DisplayName)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .ToListAsync(cancellationToken);

        var targetIds = pageUsers.Select(u => u.Id).ToList();
        var friendships = await _context.Friendships
            .AsNoTracking()
            .Where(f =>
                (f.RequesterId == userId && targetIds.Contains(f.AddresseeId)) ||
                (f.AddresseeId == userId && targetIds.Contains(f.RequesterId)))
            .ToListAsync(cancellationToken);

        var items = pageUsers.Select(u =>
        {
            var (status, friendshipId) = ResolveRelationship(userId, u.Id, friendships, blocks);
            return new PublicUserDto(
                u.Id,
                u.DisplayName,
                u.PublicCode,
                u.Level,
                u.XP,
                u.CurrentStreak,
                status,
                friendshipId);
        }).ToList();

        return new PagedUsersDto(items, page, pageSize, totalCount, page * pageSize < totalCount);
    }

    public async Task<PublicUserDto> Handle(GetPublicUserProfileQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var target = await _context.Users
            .AsNoTracking()
            .FirstOrDefaultAsync(u => u.Id == request.TargetUserId, cancellationToken)
            ?? throw new KeyNotFoundException("User not found.");

        var blocks = await _context.UserBlocks
            .AsNoTracking()
            .Where(b =>
                (b.BlockerId == userId && b.BlockedUserId == target.Id) ||
                (b.BlockerId == target.Id && b.BlockedUserId == userId))
            .ToListAsync(cancellationToken);

        if (blocks.Any(b => b.BlockerId == target.Id && b.BlockedUserId == userId))
            throw new KeyNotFoundException("User not found.");

        var friendships = await _context.Friendships
            .AsNoTracking()
            .Where(f =>
                (f.RequesterId == userId && f.AddresseeId == target.Id) ||
                (f.RequesterId == target.Id && f.AddresseeId == userId))
            .ToListAsync(cancellationToken);

        var (status, friendshipId) = ResolveRelationship(userId, target.Id, friendships, blocks);
        return new PublicUserDto(
            target.Id,
            target.DisplayName,
            target.PublicCode,
            target.Level,
            target.XP,
            target.CurrentStreak,
            status,
            friendshipId);
    }

    public async Task<List<FriendDto>> Handle(GetFriendsQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var accepted = await _context.Friendships
            .Include(f => f.Requester)
            .Include(f => f.Addressee)
            .AsNoTracking()
            .Where(f => f.Status == "Accepted" && (f.RequesterId == userId || f.AddresseeId == userId))
            .ToListAsync(cancellationToken);

        var friends = accepted
            .Select(f =>
            {
                var other = f.RequesterId == userId ? f.Addressee : f.Requester;
                if (other == null) return null;
                return new FriendDto(
                    f.Id,
                    other.Id,
                    other.DisplayName,
                    other.PublicCode,
                    other.Level,
                    other.XP,
                    other.CurrentStreak,
                    f.RespondedAt ?? f.CreatedAt);
            })
            .Where(f => f != null)
            .Cast<FriendDto>();

        if (!string.IsNullOrWhiteSpace(request.Search))
        {
            var term = request.Search.Trim().ToLowerInvariant();
            friends = friends.Where(f =>
                f.DisplayName.ToLowerInvariant().Contains(term) ||
                f.PublicCode.ToLowerInvariant().Contains(term));
        }

        return friends.OrderBy(f => f.DisplayName).ToList();
    }

    public async Task<List<FriendRequestDto>> Handle(GetIncomingFriendRequestsQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var incoming = await _context.Friendships
            .Include(f => f.Requester)
            .AsNoTracking()
            .Where(f => f.AddresseeId == userId && f.Status == "Pending")
            .OrderByDescending(f => f.CreatedAt)
            .ToListAsync(cancellationToken);

        return incoming
            .Where(f => f.Requester != null)
            .Select(f => new FriendRequestDto(
                f.Id,
                f.RequesterId,
                f.Requester!.DisplayName,
                f.Requester.PublicCode,
                f.Requester.Level,
                f.Status,
                f.CreatedAt))
            .ToList();
    }

    public async Task<List<FriendRequestDto>> Handle(GetOutgoingFriendRequestsQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var outgoing = await _context.Friendships
            .Include(f => f.Addressee)
            .AsNoTracking()
            .Where(f => f.RequesterId == userId && f.Status == "Pending")
            .OrderByDescending(f => f.CreatedAt)
            .ToListAsync(cancellationToken);

        return outgoing
            .Where(f => f.Addressee != null)
            .Select(f => new FriendRequestDto(
                f.Id,
                f.AddresseeId,
                f.Addressee!.DisplayName,
                f.Addressee.PublicCode,
                f.Addressee.Level,
                f.Status,
                f.CreatedAt))
            .ToList();
    }

    public async Task<List<PublicUserDto>> Handle(GetBlockedUsersQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var blocks = await _context.UserBlocks
            .Include(b => b.BlockedUser)
            .AsNoTracking()
            .Where(b => b.BlockerId == userId)
            .OrderByDescending(b => b.CreatedAt)
            .ToListAsync(cancellationToken);

        return blocks
            .Where(b => b.BlockedUser != null)
            .Select(b => new PublicUserDto(
                b.BlockedUser!.Id,
                b.BlockedUser.DisplayName,
                b.BlockedUser.PublicCode,
                b.BlockedUser.Level,
                b.BlockedUser.XP,
                b.BlockedUser.CurrentStreak,
                "Blocked",
                null))
            .ToList();
    }

    public async Task<FriendRequestDto> Handle(SendFriendRequestCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        if (request.TargetUserId == userId)
            throw new InvalidOperationException("You cannot send a friend request to yourself.");

        var target = await _context.Users
            .FirstOrDefaultAsync(u => u.Id == request.TargetUserId, cancellationToken)
            ?? throw new KeyNotFoundException("Target user not found.");

        var isBlocked = await _context.UserBlocks.AnyAsync(b =>
            (b.BlockerId == userId && b.BlockedUserId == target.Id) ||
            (b.BlockerId == target.Id && b.BlockedUserId == userId),
            cancellationToken);
        if (isBlocked)
            throw new InvalidOperationException("Cannot send a friend request due to a block between users.");

        var existingForward = await _context.Friendships
            .FirstOrDefaultAsync(f => f.RequesterId == userId && f.AddresseeId == target.Id, cancellationToken);
        var existingReverse = await _context.Friendships
            .FirstOrDefaultAsync(f => f.RequesterId == target.Id && f.AddresseeId == userId, cancellationToken);

        if ((existingForward?.Status == "Accepted") || (existingReverse?.Status == "Accepted"))
            throw new InvalidOperationException("You are already friends with this user.");

        if (existingForward?.Status == "Pending")
            throw new InvalidOperationException("A friend request is already pending.");

        // Auto-accept opposite-direction pending request
        if (existingReverse?.Status == "Pending")
        {
            existingReverse.Status = "Accepted";
            existingReverse.RespondedAt = DateTime.UtcNow;
            existingReverse.UpdatedAt = DateTime.UtcNow;
            await _context.SaveChangesAsync(cancellationToken);
            return new FriendRequestDto(
                existingReverse.Id,
                target.Id,
                target.DisplayName,
                target.PublicCode,
                target.Level,
                existingReverse.Status,
                existingReverse.CreatedAt);
        }

        if (existingForward != null)
        {
            existingForward.Status = "Pending";
            existingForward.UpdatedAt = DateTime.UtcNow;
            existingForward.RespondedAt = null;
            await _context.SaveChangesAsync(cancellationToken);
            return new FriendRequestDto(
                existingForward.Id,
                target.Id,
                target.DisplayName,
                target.PublicCode,
                target.Level,
                existingForward.Status,
                existingForward.CreatedAt);
        }

        var friendship = new Friendship
        {
            RequesterId = userId,
            AddresseeId = target.Id,
            Status = "Pending",
            CreatedAt = DateTime.UtcNow
        };
        _context.Friendships.Add(friendship);
        await _context.SaveChangesAsync(cancellationToken);

        if (_notifications != null)
        {
            var sender = await _context.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == userId, cancellationToken);
            await _notifications.TryCreateNotificationAsync(new CreateNotificationRequest(
                RecipientUserId: target.Id,
                Category: "Friends",
                NotificationType: "FriendRequestReceived",
                Title: "New Friend Request",
                Message: $"{sender?.DisplayName ?? "A scholar"} sent you a friend request.",
                RelatedEntityId: friendship.Id,
                RelatedEntityType: "Friendship",
                DeduplicationKey: $"friend_req_{friendship.Id}"), cancellationToken);
        }

        return new FriendRequestDto(
            friendship.Id,
            target.Id,
            target.DisplayName,
            target.PublicCode,
            target.Level,
            friendship.Status,
            friendship.CreatedAt);
    }

    public async Task<FriendRequestDto> Handle(RespondFriendRequestCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var friendship = await _context.Friendships
            .Include(f => f.Requester)
            .FirstOrDefaultAsync(f => f.Id == request.FriendshipId && f.AddresseeId == userId, cancellationToken)
            ?? throw new KeyNotFoundException("Friend request not found.");

        if (friendship.Status != "Pending")
            throw new InvalidOperationException("Only pending friend requests can be responded to.");

        friendship.Status = request.Accept ? "Accepted" : "Rejected";
        friendship.RespondedAt = DateTime.UtcNow;
        friendship.UpdatedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(cancellationToken);

        if (request.Accept && _notifications != null)
        {
            var accepter = await _context.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == userId, cancellationToken);
            await _notifications.TryCreateNotificationAsync(new CreateNotificationRequest(
                RecipientUserId: friendship.RequesterId,
                Category: "Friends",
                NotificationType: "FriendRequestAccepted",
                Title: "Friend Request Accepted",
                Message: $"{accepter?.DisplayName ?? "A scholar"} accepted your friend request.",
                RelatedEntityId: friendship.Id,
                RelatedEntityType: "Friendship",
                DeduplicationKey: $"friend_acc_{friendship.Id}_{userId}"), cancellationToken);
        }

        var reqUser = friendship.Requester;
        return new FriendRequestDto(
            friendship.Id,
            friendship.RequesterId,
            reqUser?.DisplayName ?? string.Empty,
            reqUser?.PublicCode ?? string.Empty,
            reqUser?.Level ?? 1,
            friendship.Status,
            friendship.CreatedAt);
    }

    public async Task<Unit> Handle(CancelFriendRequestCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var friendship = await _context.Friendships
            .FirstOrDefaultAsync(f => f.Id == request.FriendshipId && f.RequesterId == userId, cancellationToken)
            ?? throw new KeyNotFoundException("Friend request not found.");

        if (friendship.Status != "Pending")
            throw new InvalidOperationException("Only pending friend requests can be cancelled.");

        friendship.Status = "Cancelled";
        friendship.UpdatedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(cancellationToken);
        return Unit.Value;
    }

    public async Task<Unit> Handle(RemoveFriendCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var friendship = await _context.Friendships
            .FirstOrDefaultAsync(f =>
                f.Status == "Accepted" &&
                ((f.RequesterId == userId && f.AddresseeId == request.FriendUserId) ||
                 (f.RequesterId == request.FriendUserId && f.AddresseeId == userId)),
                cancellationToken)
            ?? throw new KeyNotFoundException("Friendship not found.");

        friendship.Status = "Cancelled";
        friendship.UpdatedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(cancellationToken);
        return Unit.Value;
    }

    public async Task<Unit> Handle(BlockUserCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        if (request.TargetUserId == userId)
            throw new InvalidOperationException("You cannot block yourself.");

        var exists = await _context.Users.AnyAsync(u => u.Id == request.TargetUserId, cancellationToken);
        if (!exists)
            throw new KeyNotFoundException("User not found.");

        var alreadyBlocked = await _context.UserBlocks
            .AnyAsync(b => b.BlockerId == userId && b.BlockedUserId == request.TargetUserId, cancellationToken);

        if (!alreadyBlocked)
        {
            _context.UserBlocks.Add(new UserBlock
            {
                BlockerId = userId,
                BlockedUserId = request.TargetUserId,
                CreatedAt = DateTime.UtcNow
            });
        }

        // Cancel any active or pending friendships between the two users
        var relatedFriendships = await _context.Friendships
            .Where(f =>
                (f.Status == "Pending" || f.Status == "Accepted") &&
                ((f.RequesterId == userId && f.AddresseeId == request.TargetUserId) ||
                 (f.RequesterId == request.TargetUserId && f.AddresseeId == userId)))
            .ToListAsync(cancellationToken);

        foreach (var f in relatedFriendships)
        {
            f.Status = "Cancelled";
            f.UpdatedAt = DateTime.UtcNow;
        }

        await _context.SaveChangesAsync(cancellationToken);
        return Unit.Value;
    }

    public async Task<Unit> Handle(UnblockUserCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var block = await _context.UserBlocks
            .FirstOrDefaultAsync(b => b.BlockerId == userId && b.BlockedUserId == request.TargetUserId, cancellationToken)
            ?? throw new KeyNotFoundException("Block record not found.");

        _context.UserBlocks.Remove(block);
        await _context.SaveChangesAsync(cancellationToken);
        return Unit.Value;
    }
}
