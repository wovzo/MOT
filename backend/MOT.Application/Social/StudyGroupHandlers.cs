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

public record StudyGroupSummaryDto(
    Guid Id,
    string Name,
    string? Description,
    string? SubjectCategory,
    string? AvatarUrl,
    string Visibility,
    string JoinPolicy,
    int MemberCount,
    int MaxMembers,
    Guid OwnerId,
    string OwnerDisplayName,
    string ClassroomRoomCode,
    string MyMembershipStatus, // None, Active, PendingRequest, Invited
    string? MyRole,
    DateTime CreatedAt);

public record PagedStudyGroupsDto(
    List<StudyGroupSummaryDto> Items,
    int Page,
    int PageSize,
    int TotalCount,
    bool HasMore);

public record JoinPublicGroupResultDto(
    Guid GroupId,
    string Outcome, // Joined, RequestSubmitted
    StudyGroupSummaryDto Group);

public class CreateStudyGroupCommand : IRequest<StudyGroupSummaryDto>
{
    public string Name { get; set; } = string.Empty;
    public string? Description { get; set; }
    public string? SubjectCategory { get; set; }
    public string? AvatarUrl { get; set; }
    public string Visibility { get; set; } = "Public"; // Public, Private
    public string JoinPolicy { get; set; } = "Open"; // Open, ApprovalRequired
    public int MaxMembers { get; set; } = 50;
}

public class DiscoverPublicGroupsQuery : IRequest<PagedStudyGroupsDto>
{
    public string? Query { get; set; }
    public string? SubjectCategory { get; set; }
    public int Page { get; set; } = 1;
    public int PageSize { get; set; } = 20;
}

public class GetMyStudyGroupsQuery : IRequest<List<StudyGroupSummaryDto>> { }

public class GetStudyGroupDetailsQuery : IRequest<StudyGroupSummaryDto>
{
    public Guid GroupId { get; set; }
}

public class JoinPublicGroupCommand : IRequest<JoinPublicGroupResultDto>
{
    public Guid GroupId { get; set; }
    public string? Message { get; set; }
}

public class CreateStudyGroupCommandValidator : AbstractValidator<CreateStudyGroupCommand>
{
    public CreateStudyGroupCommandValidator()
    {
        RuleFor(x => x.Name).NotEmpty().MaximumLength(120);
        RuleFor(x => x.Description).MaximumLength(600);
        RuleFor(x => x.SubjectCategory).MaximumLength(80);
        RuleFor(x => x.Visibility).Must(v => v == "Public" || v == "Private")
            .WithMessage("Visibility must be Public or Private.");
        RuleFor(x => x.JoinPolicy).Must(p => p == "Open" || p == "ApprovalRequired")
            .WithMessage("JoinPolicy must be Open or ApprovalRequired.");
        RuleFor(x => x.MaxMembers).InclusiveBetween(2, 500);
    }
}

public class StudyGroupHandlers :
    IRequestHandler<CreateStudyGroupCommand, StudyGroupSummaryDto>,
    IRequestHandler<DiscoverPublicGroupsQuery, PagedStudyGroupsDto>,
    IRequestHandler<GetMyStudyGroupsQuery, List<StudyGroupSummaryDto>>,
    IRequestHandler<GetStudyGroupDetailsQuery, StudyGroupSummaryDto>,
    IRequestHandler<JoinPublicGroupCommand, JoinPublicGroupResultDto>
{
    private readonly IAppDbContext _context;
    private readonly ICurrentUserService _currentUserService;
    private readonly INotificationService? _notifications;

    public StudyGroupHandlers(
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

    internal static StudyGroupSummaryDto MapGroupSummary(
        StudyGroup g,
        Guid currentUserId,
        List<StudyGroupMember> members,
        List<GroupJoinRequest> requests,
        List<GroupInvitation> invitations)
    {
        var activeMembers = members.Where(m => m.GroupId == g.Id && m.Status == "Active").ToList();
        var myMember = activeMembers.FirstOrDefault(m => m.UserId == currentUserId);
        var hasPendingReq = requests.Any(r => r.GroupId == g.Id && r.UserId == currentUserId && r.Status == "Pending");
        var hasPendingInv = invitations.Any(i => i.GroupId == g.Id && i.InviteeId == currentUserId && i.Status == "Pending");

        var myStatus = myMember != null
            ? "Active"
            : hasPendingReq
                ? "PendingRequest"
                : hasPendingInv
                    ? "Invited"
                    : "None";

        return new StudyGroupSummaryDto(
            g.Id,
            g.Name,
            g.Description,
            g.SubjectCategory,
            g.AvatarUrl,
            g.Visibility,
            g.JoinPolicy,
            activeMembers.Count,
            g.MaxMembers,
            g.OwnerId,
            g.Owner?.DisplayName ?? string.Empty,
            g.ClassroomRoomCode,
            myStatus,
            myMember?.Role,
            g.CreatedAt);
    }

    public async Task<StudyGroupSummaryDto> Handle(CreateStudyGroupCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var owner = await _context.Users.FirstOrDefaultAsync(u => u.Id == userId, cancellationToken)
            ?? throw new UnauthorizedAccessException();

        var group = new StudyGroup
        {
            Name = request.Name.Trim(),
            Description = request.Description?.Trim(),
            SubjectCategory = request.SubjectCategory?.Trim(),
            AvatarUrl = request.AvatarUrl?.Trim(),
            Visibility = request.Visibility,
            JoinPolicy = request.Visibility == "Private" ? "ApprovalRequired" : request.JoinPolicy,
            MaxMembers = request.MaxMembers,
            OwnerId = userId,
            Owner = owner,
            CreatedAt = DateTime.UtcNow
        };

        var ownerMember = new StudyGroupMember
        {
            GroupId = group.Id,
            UserId = userId,
            Role = "Owner",
            Status = "Active",
            JoinedAt = DateTime.UtcNow
        };

        _context.StudyGroups.Add(group);
        _context.StudyGroupMembers.Add(ownerMember);
        _context.GroupActivityEvents.Add(new GroupActivityEvent
        {
            GroupId = group.Id,
            ActorUserId = userId,
            EventType = "GroupCreated",
            Summary = $"{owner.DisplayName} created {group.Name}",
            CreatedAt = DateTime.UtcNow
        });

        await _context.SaveChangesAsync(cancellationToken);

        return MapGroupSummary(
            group,
            userId,
            new List<StudyGroupMember> { ownerMember },
            new List<GroupJoinRequest>(),
            new List<GroupInvitation>());
    }

    public async Task<PagedStudyGroupsDto> Handle(DiscoverPublicGroupsQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var page = Math.Max(1, request.Page);
        var pageSize = Math.Clamp(request.PageSize, 1, 50);

        // Strict privacy: only Public groups appear in discovery
        var query = _context.StudyGroups
            .Include(g => g.Owner)
            .AsNoTracking()
            .Where(g => g.Visibility == "Public");

        if (!string.IsNullOrWhiteSpace(request.Query))
        {
            var term = request.Query.Trim().ToLowerInvariant();
            query = query.Where(g =>
                g.Name.ToLower().Contains(term) ||
                (g.Description != null && g.Description.ToLower().Contains(term)));
        }

        if (!string.IsNullOrWhiteSpace(request.SubjectCategory))
        {
            var cat = request.SubjectCategory.Trim().ToLowerInvariant();
            query = query.Where(g => g.SubjectCategory != null && g.SubjectCategory.ToLower() == cat);
        }

        var totalCount = await query.CountAsync(cancellationToken);
        var groups = await query
            .OrderByDescending(g => g.CreatedAt)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .ToListAsync(cancellationToken);

        var groupIds = groups.Select(g => g.Id).ToList();
        var members = await _context.StudyGroupMembers
            .AsNoTracking()
            .Where(m => groupIds.Contains(m.GroupId) && m.Status == "Active")
            .ToListAsync(cancellationToken);
        var requests = await _context.GroupJoinRequests
            .AsNoTracking()
            .Where(r => groupIds.Contains(r.GroupId) && r.UserId == userId && r.Status == "Pending")
            .ToListAsync(cancellationToken);
        var invitations = await _context.GroupInvitations
            .AsNoTracking()
            .Where(i => groupIds.Contains(i.GroupId) && i.InviteeId == userId && i.Status == "Pending")
            .ToListAsync(cancellationToken);

        var items = groups
            .Select(g => MapGroupSummary(g, userId, members, requests, invitations))
            .ToList();

        return new PagedStudyGroupsDto(items, page, pageSize, totalCount, page * pageSize < totalCount);
    }

    public async Task<List<StudyGroupSummaryDto>> Handle(GetMyStudyGroupsQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var myGroupIds = await _context.StudyGroupMembers
            .AsNoTracking()
            .Where(m => m.UserId == userId && m.Status == "Active")
            .Select(m => m.GroupId)
            .ToListAsync(cancellationToken);

        if (myGroupIds.Count == 0)
            return new List<StudyGroupSummaryDto>();

        var groups = await _context.StudyGroups
            .Include(g => g.Owner)
            .AsNoTracking()
            .Where(g => myGroupIds.Contains(g.Id))
            .OrderByDescending(g => g.CreatedAt)
            .ToListAsync(cancellationToken);

        var members = await _context.StudyGroupMembers
            .AsNoTracking()
            .Where(m => myGroupIds.Contains(m.GroupId) && m.Status == "Active")
            .ToListAsync(cancellationToken);

        return groups
            .Select(g => MapGroupSummary(g, userId, members, new List<GroupJoinRequest>(), new List<GroupInvitation>()))
            .ToList();
    }

    public async Task<StudyGroupSummaryDto> Handle(GetStudyGroupDetailsQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var group = await _context.StudyGroups
            .Include(g => g.Owner)
            .AsNoTracking()
            .FirstOrDefaultAsync(g => g.Id == request.GroupId, cancellationToken)
            ?? throw new KeyNotFoundException("Study group not found.");

        var members = await _context.StudyGroupMembers
            .AsNoTracking()
            .Where(m => m.GroupId == group.Id && m.Status == "Active")
            .ToListAsync(cancellationToken);
        var requests = await _context.GroupJoinRequests
            .AsNoTracking()
            .Where(r => r.GroupId == group.Id && r.UserId == userId && r.Status == "Pending")
            .ToListAsync(cancellationToken);
        var invitations = await _context.GroupInvitations
            .AsNoTracking()
            .Where(i => i.GroupId == group.Id && i.InviteeId == userId && i.Status == "Pending")
            .ToListAsync(cancellationToken);

        if (group.Visibility == "Private")
        {
            var isMember = members.Any(m => m.UserId == userId);
            var isInvited = invitations.Any();
            if (!isMember && !isInvited)
                throw new UnauthorizedAccessException("You do not have access to this private study group.");
        }

        return MapGroupSummary(group, userId, members, requests, invitations);
    }

    public async Task<JoinPublicGroupResultDto> Handle(JoinPublicGroupCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var user = await _context.Users.FirstOrDefaultAsync(u => u.Id == userId, cancellationToken)
            ?? throw new UnauthorizedAccessException();

        var group = await _context.StudyGroups
            .Include(g => g.Owner)
            .FirstOrDefaultAsync(g => g.Id == request.GroupId, cancellationToken)
            ?? throw new KeyNotFoundException("Study group not found.");

        if (group.Visibility != "Public")
            throw new UnauthorizedAccessException("Private groups can only be joined via invitation.");

        var allMembers = await _context.StudyGroupMembers
            .Where(m => m.GroupId == group.Id)
            .ToListAsync(cancellationToken);

        var existingMember = allMembers.FirstOrDefault(m => m.UserId == userId);
        if (existingMember?.Status == "Active")
            throw new InvalidOperationException("You are already a member of this group.");
        if (existingMember?.Status == "Banned")
            throw new UnauthorizedAccessException("You are not permitted to join this group.");

        var activeCount = allMembers.Count(m => m.Status == "Active");
        if (activeCount >= group.MaxMembers)
            throw new InvalidOperationException("This study group has reached its maximum member capacity.");

        if (group.JoinPolicy == "Open")
        {
            if (existingMember != null)
            {
                existingMember.Status = "Active";
                existingMember.Role = "Member";
                existingMember.JoinedAt = DateTime.UtcNow;
                existingMember.UpdatedAt = DateTime.UtcNow;
            }
            else
            {
                existingMember = new StudyGroupMember
                {
                    GroupId = group.Id,
                    UserId = userId,
                    Role = "Member",
                    Status = "Active",
                    JoinedAt = DateTime.UtcNow
                };
                _context.StudyGroupMembers.Add(existingMember);
                allMembers.Add(existingMember);
            }

            _context.GroupActivityEvents.Add(new GroupActivityEvent
            {
                GroupId = group.Id,
                ActorUserId = userId,
                EventType = "MemberJoined",
                Summary = $"{user.DisplayName} joined {group.Name}",
                CreatedAt = DateTime.UtcNow
            });

            await _context.SaveChangesAsync(cancellationToken);

            if (_notifications != null && group.OwnerId != userId)
            {
                await _notifications.TryCreateNotificationAsync(new CreateNotificationRequest(
                    RecipientUserId: group.OwnerId,
                    Category: "Groups",
                    NotificationType: "GroupMemberAdded",
                    Title: "New Group Member",
                    Message: $"{user.DisplayName} joined {group.Name}.",
                    RelatedEntityId: group.Id,
                    RelatedEntityType: "StudyGroup",
                    DeduplicationKey: $"grp_join_{group.Id}_{userId}_{existingMember.JoinedAt:yyyyMMddHHmm}"), cancellationToken);
            }

            var summary = MapGroupSummary(
                group,
                userId,
                allMembers,
                new List<GroupJoinRequest>(),
                new List<GroupInvitation>());
            return new JoinPublicGroupResultDto(group.Id, "Joined", summary);
        }

        // ApprovalRequired
        var hasPending = await _context.GroupJoinRequests
            .AnyAsync(r => r.GroupId == group.Id && r.UserId == userId && r.Status == "Pending", cancellationToken);
        if (hasPending)
            throw new InvalidOperationException("You already have a pending join request for this group.");

        var joinReq = new GroupJoinRequest
        {
            GroupId = group.Id,
            UserId = userId,
            Message = request.Message?.Trim(),
            Status = "Pending",
            CreatedAt = DateTime.UtcNow
        };
        _context.GroupJoinRequests.Add(joinReq);
        await _context.SaveChangesAsync(cancellationToken);

        if (_notifications != null)
        {
            var adminIds = allMembers
                .Where(m => m.Status == "Active" && (m.Role == "Owner" || m.Role == "Admin"))
                .Select(m => m.UserId)
                .Distinct();
            foreach (var adminId in adminIds)
            {
                await _notifications.TryCreateNotificationAsync(new CreateNotificationRequest(
                    RecipientUserId: adminId,
                    Category: "Groups",
                    NotificationType: "GroupJoinRequestReceived",
                    Title: "Group Join Request",
                    Message: $"{user.DisplayName} requested to join {group.Name}.",
                    RelatedEntityId: group.Id,
                    RelatedEntityType: "StudyGroup",
                    DeduplicationKey: $"grp_req_{joinReq.Id}"), cancellationToken);
            }
        }

        var reqSummary = MapGroupSummary(
            group,
            userId,
            allMembers,
            new List<GroupJoinRequest> { joinReq },
            new List<GroupInvitation>());
        return new JoinPublicGroupResultDto(group.Id, "RequestSubmitted", reqSummary);
    }
}
