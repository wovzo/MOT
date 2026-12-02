using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using MediatR;
using Microsoft.EntityFrameworkCore;
using MOT.Application.Common.Interfaces;

namespace MOT.Application.Social;

public record GroupActivityEventDto(
    Guid Id,
    Guid GroupId,
    Guid? ActorUserId,
    string? ActorDisplayName,
    string EventType,
    string Summary,
    DateTime CreatedAt);

public record PagedGroupActivityDto(
    List<GroupActivityEventDto> Items,
    int Page,
    int PageSize,
    int TotalCount,
    bool HasMore);

public class GetGroupActivityQuery : IRequest<PagedGroupActivityDto>
{
    public Guid GroupId { get; set; }
    public int Page { get; set; } = 1;
    public int PageSize { get; set; } = 20;
}

public class GroupActivityHandlers : IRequestHandler<GetGroupActivityQuery, PagedGroupActivityDto>
{
    private readonly IAppDbContext _context;
    private readonly ICurrentUserService _currentUserService;

    public GroupActivityHandlers(IAppDbContext context, ICurrentUserService currentUserService)
    {
        _context = context;
        _currentUserService = currentUserService;
    }

    public async Task<PagedGroupActivityDto> Handle(GetGroupActivityQuery request, CancellationToken cancellationToken)
    {
        var userIdStr = _currentUserService.UserId ?? throw new UnauthorizedAccessException();
        if (!Guid.TryParse(userIdStr, out var userId))
            throw new UnauthorizedAccessException();

        var group = await _context.StudyGroups
            .AsNoTracking()
            .FirstOrDefaultAsync(g => g.Id == request.GroupId, cancellationToken)
            ?? throw new KeyNotFoundException("Study group not found.");

        if (group.Visibility == "Private")
        {
            var isMember = await _context.StudyGroupMembers
                .AnyAsync(m => m.GroupId == group.Id && m.UserId == userId && m.Status == "Active", cancellationToken);
            if (!isMember)
                throw new UnauthorizedAccessException("Only active members can view private group activity.");
        }

        var page = Math.Max(1, request.Page);
        var pageSize = Math.Clamp(request.PageSize, 1, 50);

        var query = _context.GroupActivityEvents
            .Include(a => a.ActorUser)
            .AsNoTracking()
            .Where(a => a.GroupId == group.Id);

        var totalCount = await query.CountAsync(cancellationToken);
        var items = await query
            .OrderByDescending(a => a.CreatedAt)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .Select(a => new GroupActivityEventDto(
                a.Id,
                a.GroupId,
                a.ActorUserId,
                a.ActorUser != null ? a.ActorUser.DisplayName : null,
                a.EventType,
                a.Summary,
                a.CreatedAt))
            .ToListAsync(cancellationToken);

        return new PagedGroupActivityDto(items, page, pageSize, totalCount, page * pageSize < totalCount);
    }
}
