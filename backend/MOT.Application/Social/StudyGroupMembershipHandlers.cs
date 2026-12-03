using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using MediatR;
using Microsoft.EntityFrameworkCore;
using MOT.Application.Common.Interfaces;
using MOT.Application.Notifications;
using MOT.Domain.Entities;

namespace MOT.Application.Social;

public record GroupMemberDto(
    Guid MemberId,
    Guid UserId,
    string DisplayName,
    string PublicCode,
    int Level,
    string Role,
    string Status,
    DateTime JoinedAt);

public record GroupInvitationDto(
    Guid Id,
    Guid GroupId,
    string GroupName,
    string Visibility,
    Guid InviterId,
    string InviterName,
    Guid InviteeId,
    string InviteeName,
    string Status,
    DateTime CreatedAt);

public record GroupJoinRequestDto(
    Guid Id,
    Guid GroupId,
    Guid UserId,
    string DisplayName,
    string PublicCode,
    int Level,
    string? Message,
    string Status,
    DateTime CreatedAt);

public class InviteToGroupCommand : IRequest<GroupInvitationDto>
{
    public Guid GroupId { get; set; }
    public Guid InviteeUserId { get; set; }
}

public class GetMyGroupInvitationsQuery : IRequest<List<GroupInvitationDto>> { }

public class GetGroupInvitationsQuery : IRequest<List<GroupInvitationDto>>
{
    public Guid GroupId { get; set; }
}

public class RespondGroupInvitationCommand : IRequest<GroupInvitationDto>
{
    public Guid InvitationId { get; set; }
    public bool Accept { get; set; }
}

public class CancelGroupInvitationCommand : IRequest<Unit>
{
    public Guid InvitationId { get; set; }
}

public class GetGroupJoinRequestsQuery : IRequest<List<GroupJoinRequestDto>>
{
    public Guid GroupId { get; set; }
}

public class RespondJoinRequestCommand : IRequest<GroupJoinRequestDto>
{
    public Guid RequestId { get; set; }
    public bool Approve { get; set; }
}

public class CancelMyJoinRequestCommand : IRequest<Unit>
{
    public Guid GroupId { get; set; }
}

public class GetGroupMembersQuery : IRequest<List<GroupMemberDto>>
{
    public Guid GroupId { get; set; }
    public string? Search { get; set; }
}

public class UpdateMemberRoleCommand : IRequest<GroupMemberDto>
{
    public Guid GroupId { get; set; }
    public Guid TargetUserId { get; set; }
    public string Role { get; set; } = "Member"; // Admin or Member
}

public class RemoveGroupMemberCommand : IRequest<Unit>
{
    public Guid GroupId { get; set; }
    public Guid TargetUserId { get; set; }
}

public class LeaveStudyGroupCommand : IRequest<Unit>
{
    public Guid GroupId { get; set; }
}

public class TransferGroupOwnershipCommand : IRequest<Unit>
{
    public Guid GroupId { get; set; }
    public Guid NewOwnerUserId { get; set; }
}

public class StudyGroupMembershipHandlers :
    IRequestHandler<InviteToGroupCommand, GroupInvitationDto>,
    IRequestHandler<GetMyGroupInvitationsQuery, List<GroupInvitationDto>>,
    IRequestHandler<GetGroupInvitationsQuery, List<GroupInvitationDto>>,
    IRequestHandler<RespondGroupInvitationCommand, GroupInvitationDto>,
    IRequestHandler<CancelGroupInvitationCommand, Unit>,
    IRequestHandler<GetGroupJoinRequestsQuery, List<GroupJoinRequestDto>>,
    IRequestHandler<RespondJoinRequestCommand, GroupJoinRequestDto>,
    IRequestHandler<CancelMyJoinRequestCommand, Unit>,
    IRequestHandler<GetGroupMembersQuery, List<GroupMemberDto>>,
    IRequestHandler<UpdateMemberRoleCommand, GroupMemberDto>,
    IRequestHandler<RemoveGroupMemberCommand, Unit>,
    IRequestHandler<LeaveStudyGroupCommand, Unit>,
    IRequestHandler<TransferGroupOwnershipCommand, Unit>
{
    private readonly IAppDbContext _context;
    private readonly ICurrentUserService _currentUserService;
    private readonly INotificationService? _notifications;

    public StudyGroupMembershipHandlers(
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

    private async Task<StudyGroupMember> RequireActiveAdminOrOwner(Guid groupId, Guid userId, CancellationToken ct)
    {
        var member = await _context.StudyGroupMembers
            .FirstOrDefaultAsync(m => m.GroupId == groupId && m.UserId == userId && m.Status == "Active", ct);
        if (member == null || (member.Role != "Owner" && member.Role != "Admin"))
            throw new UnauthorizedAccessException("Only group owners or administrators can perform this action.");
        return member;
    }

    public async Task<GroupInvitationDto> Handle(InviteToGroupCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var group = await _context.StudyGroups.FirstOrDefaultAsync(g => g.Id == request.GroupId, cancellationToken)
            ?? throw new KeyNotFoundException("Study group not found.");

        await RequireActiveAdminOrOwner(group.Id, userId, cancellationToken);

        if (request.InviteeUserId == userId)
            throw new InvalidOperationException("You cannot invite yourself.");

        var inviter = await _context.Users.FirstOrDefaultAsync(u => u.Id == userId, cancellationToken)
            ?? throw new UnauthorizedAccessException();
        var invitee = await _context.Users.FirstOrDefaultAsync(u => u.Id == request.InviteeUserId, cancellationToken)
            ?? throw new KeyNotFoundException("Invitee user not found.");

        var isBlocked = await _context.UserBlocks.AnyAsync(b =>
            (b.BlockerId == userId && b.BlockedUserId == invitee.Id) ||
            (b.BlockerId == invitee.Id && b.BlockedUserId == userId) ||
            (b.BlockerId == group.OwnerId && b.BlockedUserId == invitee.Id) ||
            (b.BlockerId == invitee.Id && b.BlockedUserId == group.OwnerId),
            cancellationToken);
        if (isBlocked)
            throw new InvalidOperationException("Cannot invite this user due to a block between users.");

        var activeMembers = await _context.StudyGroupMembers
            .Where(m => m.GroupId == group.Id && m.Status == "Active")
            .ToListAsync(cancellationToken);

        if (activeMembers.Any(m => m.UserId == invitee.Id))
            throw new InvalidOperationException("User is already an active member of this group.");

        if (activeMembers.Count >= group.MaxMembers)
            throw new InvalidOperationException("Study group has reached its maximum capacity.");

        var existingInvite = await _context.GroupInvitations
            .AnyAsync(i => i.GroupId == group.Id && i.InviteeId == invitee.Id && i.Status == "Pending", cancellationToken);
        if (existingInvite)
            throw new InvalidOperationException("An active invitation is already pending for this user.");

        var invitation = new GroupInvitation
        {
            GroupId = group.Id,
            InviterId = userId,
            InviteeId = invitee.Id,
            Status = "Pending",
            CreatedAt = DateTime.UtcNow,
            ExpiresAt = DateTime.UtcNow.AddDays(14)
        };
        _context.GroupInvitations.Add(invitation);
        await _context.SaveChangesAsync(cancellationToken);

        if (_notifications != null)
        {
            await _notifications.TryCreateNotificationAsync(new CreateNotificationRequest(
                RecipientUserId: invitee.Id,
                Category: "Groups",
                NotificationType: "GroupInvitationReceived",
                Title: "Group Invitation",
                Message: $"{inviter.DisplayName} invited you to join {group.Name}.",
                RelatedEntityId: group.Id,
                RelatedEntityType: "StudyGroup",
                DeduplicationKey: $"grp_inv_{invitation.Id}"), cancellationToken);
        }

        return new GroupInvitationDto(
            invitation.Id,
            group.Id,
            group.Name,
            group.Visibility,
            inviter.Id,
            inviter.DisplayName,
            invitee.Id,
            invitee.DisplayName,
            invitation.Status,
            invitation.CreatedAt);
    }

    public async Task<List<GroupInvitationDto>> Handle(GetMyGroupInvitationsQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var items = await _context.GroupInvitations
            .Include(i => i.Group)
            .Include(i => i.Inviter)
            .Include(i => i.Invitee)
            .AsNoTracking()
            .Where(i => i.InviteeId == userId && i.Status == "Pending")
            .OrderByDescending(i => i.CreatedAt)
            .ToListAsync(cancellationToken);

        return items.Select(i => new GroupInvitationDto(
            i.Id,
            i.GroupId,
            i.Group?.Name ?? string.Empty,
            i.Group?.Visibility ?? "Private",
            i.InviterId,
            i.Inviter?.DisplayName ?? string.Empty,
            i.InviteeId,
            i.Invitee?.DisplayName ?? string.Empty,
            i.Status,
            i.CreatedAt)).ToList();
    }

    public async Task<List<GroupInvitationDto>> Handle(GetGroupInvitationsQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        await RequireActiveAdminOrOwner(request.GroupId, userId, cancellationToken);

        var items = await _context.GroupInvitations
            .Include(i => i.Group)
            .Include(i => i.Inviter)
            .Include(i => i.Invitee)
            .AsNoTracking()
            .Where(i => i.GroupId == request.GroupId && i.Status == "Pending")
            .OrderByDescending(i => i.CreatedAt)
            .ToListAsync(cancellationToken);

        return items.Select(i => new GroupInvitationDto(
            i.Id,
            i.GroupId,
            i.Group?.Name ?? string.Empty,
            i.Group?.Visibility ?? "Private",
            i.InviterId,
            i.Inviter?.DisplayName ?? string.Empty,
            i.InviteeId,
            i.Invitee?.DisplayName ?? string.Empty,
            i.Status,
            i.CreatedAt)).ToList();
    }

    public async Task<GroupInvitationDto> Handle(RespondGroupInvitationCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var inv = await _context.GroupInvitations
            .Include(i => i.Group)
            .Include(i => i.Inviter)
            .Include(i => i.Invitee)
            .FirstOrDefaultAsync(i => i.Id == request.InvitationId && i.InviteeId == userId, cancellationToken)
            ?? throw new KeyNotFoundException("Invitation not found.");

        if (inv.Status != "Pending")
            throw new InvalidOperationException("Invitation is no longer pending.");

        if (inv.ExpiresAt.HasValue && inv.ExpiresAt.Value < DateTime.UtcNow)
        {
            inv.Status = "Expired";
            await _context.SaveChangesAsync(cancellationToken);
            throw new InvalidOperationException("This invitation has expired.");
        }

        if (!request.Accept)
        {
            inv.Status = "Rejected";
            inv.RespondedAt = DateTime.UtcNow;
            await _context.SaveChangesAsync(cancellationToken);
        }
        else
        {
            var group = inv.Group ?? await _context.StudyGroups.FirstOrDefaultAsync(g => g.Id == inv.GroupId, cancellationToken)
                ?? throw new KeyNotFoundException("Study group not found.");

            var allMembers = await _context.StudyGroupMembers
                .Where(m => m.GroupId == group.Id)
                .ToListAsync(cancellationToken);

            var existing = allMembers.FirstOrDefault(m => m.UserId == userId);
            if (existing?.Status != "Active")
            {
                if (allMembers.Count(m => m.Status == "Active") >= group.MaxMembers)
                    throw new InvalidOperationException("Study group has reached its maximum capacity.");

                if (existing != null)
                {
                    existing.Status = "Active";
                    existing.Role = "Member";
                    existing.JoinedAt = DateTime.UtcNow;
                    existing.UpdatedAt = DateTime.UtcNow;
                }
                else
                {
                    _context.StudyGroupMembers.Add(new StudyGroupMember
                    {
                        GroupId = group.Id,
                        UserId = userId,
                        Role = "Member",
                        Status = "Active",
                        JoinedAt = DateTime.UtcNow
                    });
                }

                _context.GroupActivityEvents.Add(new GroupActivityEvent
                {
                    GroupId = group.Id,
                    ActorUserId = userId,
                    EventType = "MemberJoined",
                    Summary = $"{inv.Invitee?.DisplayName ?? "Scholar"} joined {group.Name}",
                    CreatedAt = DateTime.UtcNow
                });
            }

            inv.Status = "Accepted";
            inv.RespondedAt = DateTime.UtcNow;
            await _context.SaveChangesAsync(cancellationToken);
        }

        if (_notifications != null)
        {
            var type = request.Accept ? "GroupInvitationAccepted" : "GroupInvitationRejected";
            var verb = request.Accept ? "accepted" : "rejected";
            await _notifications.TryCreateNotificationAsync(new CreateNotificationRequest(
                RecipientUserId: inv.InviterId,
                Category: "Groups",
                NotificationType: type,
                Title: request.Accept ? "Invitation Accepted" : "Invitation Rejected",
                Message: $"{inv.Invitee?.DisplayName ?? "Scholar"} {verb} your invitation to {inv.Group?.Name ?? "the group"}.",
                RelatedEntityId: inv.GroupId,
                RelatedEntityType: "StudyGroup",
                DeduplicationKey: $"grp_inv_resp_{inv.Id}"), cancellationToken);
        }

        return new GroupInvitationDto(
            inv.Id,
            inv.GroupId,
            inv.Group?.Name ?? string.Empty,
            inv.Group?.Visibility ?? "Private",
            inv.InviterId,
            inv.Inviter?.DisplayName ?? string.Empty,
            inv.InviteeId,
            inv.Invitee?.DisplayName ?? string.Empty,
            inv.Status,
            inv.CreatedAt);
    }

    public async Task<Unit> Handle(CancelGroupInvitationCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var inv = await _context.GroupInvitations
            .FirstOrDefaultAsync(i => i.Id == request.InvitationId, cancellationToken)
            ?? throw new KeyNotFoundException("Invitation not found.");

        if (inv.InviterId != userId)
            await RequireActiveAdminOrOwner(inv.GroupId, userId, cancellationToken);

        if (inv.Status != "Pending")
            throw new InvalidOperationException("Only pending invitations can be cancelled.");

        inv.Status = "Cancelled";
        inv.RespondedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(cancellationToken);
        return Unit.Value;
    }

    public async Task<List<GroupJoinRequestDto>> Handle(GetGroupJoinRequestsQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        await RequireActiveAdminOrOwner(request.GroupId, userId, cancellationToken);

        var items = await _context.GroupJoinRequests
            .Include(r => r.User)
            .AsNoTracking()
            .Where(r => r.GroupId == request.GroupId && r.Status == "Pending")
            .OrderBy(r => r.CreatedAt)
            .ToListAsync(cancellationToken);

        return items
            .Where(r => r.User != null)
            .Select(r => new GroupJoinRequestDto(
                r.Id,
                r.GroupId,
                r.UserId,
                r.User!.DisplayName,
                r.User.PublicCode,
                r.User.Level,
                r.Message,
                r.Status,
                r.CreatedAt))
            .ToList();
    }

    public async Task<GroupJoinRequestDto> Handle(RespondJoinRequestCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var joinReq = await _context.GroupJoinRequests
            .Include(r => r.User)
            .Include(r => r.Group)
            .FirstOrDefaultAsync(r => r.Id == request.RequestId, cancellationToken)
            ?? throw new KeyNotFoundException("Join request not found.");

        await RequireActiveAdminOrOwner(joinReq.GroupId, userId, cancellationToken);

        if (joinReq.Status != "Pending")
            throw new InvalidOperationException("Join request is no longer pending.");

        if (!request.Approve)
        {
            joinReq.Status = "Rejected";
            joinReq.ReviewedByUserId = userId;
            joinReq.ReviewedAt = DateTime.UtcNow;
            await _context.SaveChangesAsync(cancellationToken);
        }
        else
        {
            var group = joinReq.Group ?? await _context.StudyGroups.FirstOrDefaultAsync(g => g.Id == joinReq.GroupId, cancellationToken)
                ?? throw new KeyNotFoundException("Study group not found.");

            var allMembers = await _context.StudyGroupMembers
                .Where(m => m.GroupId == group.Id)
                .ToListAsync(cancellationToken);

            var existing = allMembers.FirstOrDefault(m => m.UserId == joinReq.UserId);
            if (existing?.Status != "Active")
            {
                if (allMembers.Count(m => m.Status == "Active") >= group.MaxMembers)
                    throw new InvalidOperationException("Study group has reached its maximum capacity.");

                if (existing != null)
                {
                    existing.Status = "Active";
                    existing.Role = "Member";
                    existing.JoinedAt = DateTime.UtcNow;
                    existing.UpdatedAt = DateTime.UtcNow;
                }
                else
                {
                    _context.StudyGroupMembers.Add(new StudyGroupMember
                    {
                        GroupId = group.Id,
                        UserId = joinReq.UserId,
                        Role = "Member",
                        Status = "Active",
                        JoinedAt = DateTime.UtcNow
                    });
                }

                _context.GroupActivityEvents.Add(new GroupActivityEvent
                {
                    GroupId = group.Id,
                    ActorUserId = joinReq.UserId,
                    EventType = "MemberJoined",
                    Summary = $"{joinReq.User?.DisplayName ?? "Scholar"} joined {group.Name}",
                    CreatedAt = DateTime.UtcNow
                });
            }

            joinReq.Status = "Approved";
            joinReq.ReviewedByUserId = userId;
            joinReq.ReviewedAt = DateTime.UtcNow;
            await _context.SaveChangesAsync(cancellationToken);
        }

        if (_notifications != null)
        {
            var type = request.Approve ? "GroupJoinRequestApproved" : "GroupJoinRequestRejected";
            var verb = request.Approve ? "approved" : "rejected";
            await _notifications.TryCreateNotificationAsync(new CreateNotificationRequest(
                RecipientUserId: joinReq.UserId,
                Category: "Groups",
                NotificationType: type,
                Title: request.Approve ? "Join Request Approved" : "Join Request Rejected",
                Message: $"Your request to join {joinReq.Group?.Name ?? "the group"} was {verb}.",
                RelatedEntityId: joinReq.GroupId,
                RelatedEntityType: "StudyGroup",
                DeduplicationKey: $"grp_req_resp_{joinReq.Id}"), cancellationToken);
        }

        return new GroupJoinRequestDto(
            joinReq.Id,
            joinReq.GroupId,
            joinReq.UserId,
            joinReq.User?.DisplayName ?? string.Empty,
            joinReq.User?.PublicCode ?? string.Empty,
            joinReq.User?.Level ?? 1,
            joinReq.Message,
            joinReq.Status,
            joinReq.CreatedAt);
    }

    public async Task<Unit> Handle(CancelMyJoinRequestCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var req = await _context.GroupJoinRequests
            .FirstOrDefaultAsync(r => r.GroupId == request.GroupId && r.UserId == userId && r.Status == "Pending", cancellationToken)
            ?? throw new KeyNotFoundException("Pending join request not found.");

        req.Status = "Cancelled";
        req.ReviewedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(cancellationToken);
        return Unit.Value;
    }

    public async Task<List<GroupMemberDto>> Handle(GetGroupMembersQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var group = await _context.StudyGroups.AsNoTracking().FirstOrDefaultAsync(g => g.Id == request.GroupId, cancellationToken)
            ?? throw new KeyNotFoundException("Study group not found.");

        var members = await _context.StudyGroupMembers
            .Include(m => m.User)
            .AsNoTracking()
            .Where(m => m.GroupId == request.GroupId && m.Status == "Active")
            .ToListAsync(cancellationToken);

        if (group.Visibility == "Private" && !members.Any(m => m.UserId == userId))
            throw new UnauthorizedAccessException("Only members can view private group members.");

        var query = members.Where(m => m.User != null);
        if (!string.IsNullOrWhiteSpace(request.Search))
        {
            var term = request.Search.Trim().ToLowerInvariant();
            query = query.Where(m =>
                m.User!.DisplayName.ToLowerInvariant().Contains(term) ||
                m.User.PublicCode.ToLowerInvariant().Contains(term));
        }

        return query
            .OrderBy(m => m.Role == "Owner" ? 0 : m.Role == "Admin" ? 1 : 2)
            .ThenBy(m => m.User!.DisplayName)
            .Select(m => new GroupMemberDto(
                m.Id,
                m.UserId,
                m.User!.DisplayName,
                m.User.PublicCode,
                m.User.Level,
                m.Role,
                m.Status,
                m.JoinedAt))
            .ToList();
    }

    public async Task<GroupMemberDto> Handle(UpdateMemberRoleCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        if (request.Role != "Admin" && request.Role != "Member")
            throw new InvalidOperationException("Role must be Admin or Member.");

        var actor = await _context.StudyGroupMembers
            .FirstOrDefaultAsync(m => m.GroupId == request.GroupId && m.UserId == userId && m.Status == "Active", cancellationToken);
        if (actor?.Role != "Owner")
            throw new UnauthorizedAccessException("Only the group owner can promote or demote administrators.");

        var target = await _context.StudyGroupMembers
            .Include(m => m.User)
            .FirstOrDefaultAsync(m => m.GroupId == request.GroupId && m.UserId == request.TargetUserId && m.Status == "Active", cancellationToken)
            ?? throw new KeyNotFoundException("Group member not found.");

        if (target.Role == "Owner")
            throw new InvalidOperationException("Cannot change the owner's role. Transfer ownership first.");

        target.Role = request.Role;
        target.UpdatedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(cancellationToken);

        return new GroupMemberDto(
            target.Id,
            target.UserId,
            target.User?.DisplayName ?? string.Empty,
            target.User?.PublicCode ?? string.Empty,
            target.User?.Level ?? 1,
            target.Role,
            target.Status,
            target.JoinedAt);
    }

    public async Task<Unit> Handle(RemoveGroupMemberCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var actor = await RequireActiveAdminOrOwner(request.GroupId, userId, cancellationToken);

        var target = await _context.StudyGroupMembers
            .Include(m => m.User)
            .FirstOrDefaultAsync(m => m.GroupId == request.GroupId && m.UserId == request.TargetUserId && m.Status == "Active", cancellationToken)
            ?? throw new KeyNotFoundException("Group member not found.");

        if (target.Role == "Owner")
            throw new InvalidOperationException("Cannot remove the group owner.");

        if (actor.Role == "Admin" && target.Role == "Admin")
            throw new UnauthorizedAccessException("Administrators cannot remove other administrators.");

        target.Status = "Removed";
        target.UpdatedAt = DateTime.UtcNow;

        _context.GroupActivityEvents.Add(new GroupActivityEvent
        {
            GroupId = request.GroupId,
            ActorUserId = userId,
            EventType = "MemberRemoved",
            Summary = $"{target.User?.DisplayName ?? "Member"} was removed from the group",
            CreatedAt = DateTime.UtcNow
        });

        await _context.SaveChangesAsync(cancellationToken);

        if (_notifications != null)
        {
            await _notifications.TryCreateNotificationAsync(new CreateNotificationRequest(
                RecipientUserId: target.UserId,
                Category: "Groups",
                NotificationType: "GroupMemberRemoved",
                Title: "Removed from Group",
                Message: "You were removed from a study group by an administrator.",
                RelatedEntityId: request.GroupId,
                RelatedEntityType: "StudyGroup",
                DeduplicationKey: $"grp_rem_{request.GroupId}_{target.UserId}_{DateTime.UtcNow:yyyyMMddHHmm}"), cancellationToken);
        }

        return Unit.Value;
    }

    public async Task<Unit> Handle(LeaveStudyGroupCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var member = await _context.StudyGroupMembers
            .Include(m => m.User)
            .FirstOrDefaultAsync(m => m.GroupId == request.GroupId && m.UserId == userId && m.Status == "Active", cancellationToken)
            ?? throw new KeyNotFoundException("You are not an active member of this group.");

        if (member.Role == "Owner")
            throw new InvalidOperationException("Group owner must transfer ownership before leaving the group.");

        member.Status = "Left";
        member.UpdatedAt = DateTime.UtcNow;

        _context.GroupActivityEvents.Add(new GroupActivityEvent
        {
            GroupId = request.GroupId,
            ActorUserId = userId,
            EventType = "MemberLeft",
            Summary = $"{member.User?.DisplayName ?? "Member"} left the group",
            CreatedAt = DateTime.UtcNow
        });

        await _context.SaveChangesAsync(cancellationToken);
        return Unit.Value;
    }

    public async Task<Unit> Handle(TransferGroupOwnershipCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var group = await _context.StudyGroups.FirstOrDefaultAsync(g => g.Id == request.GroupId, cancellationToken)
            ?? throw new KeyNotFoundException("Study group not found.");

        if (group.OwnerId != userId)
            throw new UnauthorizedAccessException("Only the current owner can transfer group ownership.");

        if (request.NewOwnerUserId == userId)
            throw new InvalidOperationException("You are already the owner.");

        var currentOwnerMember = await _context.StudyGroupMembers
            .FirstOrDefaultAsync(m => m.GroupId == group.Id && m.UserId == userId && m.Status == "Active", cancellationToken)
            ?? throw new InvalidOperationException("Owner membership record missing.");

        var newOwnerMember = await _context.StudyGroupMembers
            .Include(m => m.User)
            .FirstOrDefaultAsync(m => m.GroupId == group.Id && m.UserId == request.NewOwnerUserId && m.Status == "Active", cancellationToken)
            ?? throw new KeyNotFoundException("Target user must be an active member of the group.");

        currentOwnerMember.Role = "Admin";
        currentOwnerMember.UpdatedAt = DateTime.UtcNow;

        newOwnerMember.Role = "Owner";
        newOwnerMember.UpdatedAt = DateTime.UtcNow;

        group.OwnerId = request.NewOwnerUserId;
        group.UpdatedAt = DateTime.UtcNow;

        _context.GroupActivityEvents.Add(new GroupActivityEvent
        {
            GroupId = group.Id,
            ActorUserId = userId,
            EventType = "OwnershipTransferred",
            Summary = $"Group ownership transferred to {newOwnerMember.User?.DisplayName ?? "new owner"}",
            CreatedAt = DateTime.UtcNow
        });

        await _context.SaveChangesAsync(cancellationToken);

        if (_notifications != null)
        {
            await _notifications.TryCreateNotificationAsync(new CreateNotificationRequest(
                RecipientUserId: request.NewOwnerUserId,
                Category: "Groups",
                NotificationType: "GroupOwnershipTransferred",
                Title: "Group Ownership Transferred",
                Message: $"You are now the owner of {group.Name}.",
                RelatedEntityId: group.Id,
                RelatedEntityType: "StudyGroup",
                DeduplicationKey: $"grp_own_{group.Id}_{request.NewOwnerUserId}_{DateTime.UtcNow:yyyyMMddHHmm}"), cancellationToken);
        }

        return Unit.Value;
    }
}
