using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using MediatR;
using Microsoft.EntityFrameworkCore;
using MOT.Application.Common.Interfaces;
using MOT.Domain.Entities;

namespace MOT.Application.Social;

public record GroupLeaderboardEntryDto(
    int Rank,
    Guid UserId,
    string DisplayName,
    string PublicCode,
    int TotalMinutes,
    int SessionCount);

public record GroupStatsDto(
    Guid GroupId,
    string Period,
    int TotalGroupMinutes,
    int TotalSessions,
    List<GroupLeaderboardEntryDto> Leaderboard);

public record GroupStudyRoomJoinDto(
    Guid GroupId,
    string RoomCode,
    string GroupName,
    int MaxVideoParticipants);

public class GetGroupStudyStatsQuery : IRequest<GroupStatsDto>
{
    public Guid GroupId { get; set; }
    public string Period { get; set; } = "Weekly"; // Weekly, Monthly
    public int? TimeZoneOffsetMinutes { get; set; }
}

public class JoinGroupStudyRoomCommand : IRequest<GroupStudyRoomJoinDto>
{
    public Guid GroupId { get; set; }
}

public class RecordGroupSessionActivityCommand : IRequest<Unit>
{
    public Guid GroupId { get; set; }
    public int DurationMinutes { get; set; }
    public string? SubjectName { get; set; }
}

public class GroupStudyStatsHandlers :
    IRequestHandler<GetGroupStudyStatsQuery, GroupStatsDto>,
    IRequestHandler<JoinGroupStudyRoomCommand, GroupStudyRoomJoinDto>,
    IRequestHandler<RecordGroupSessionActivityCommand, Unit>
{
    private readonly IAppDbContext _context;
    private readonly ICurrentUserService _currentUserService;

    public GroupStudyStatsHandlers(IAppDbContext context, ICurrentUserService currentUserService)
    {
        _context = context;
        _currentUserService = currentUserService;
    }

    private Guid GetUserId()
    {
        var userIdStr = _currentUserService.UserId ?? throw new UnauthorizedAccessException();
        if (!Guid.TryParse(userIdStr, out var userId))
            throw new UnauthorizedAccessException();
        return userId;
    }

    public async Task<GroupStatsDto> Handle(GetGroupStudyStatsQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var group = await _context.StudyGroups
            .AsNoTracking()
            .FirstOrDefaultAsync(g => g.Id == request.GroupId, cancellationToken)
            ?? throw new KeyNotFoundException("Study group not found.");

        var activeMembers = await _context.StudyGroupMembers
            .Include(m => m.User)
            .AsNoTracking()
            .Where(m => m.GroupId == group.Id && m.Status == "Active")
            .ToListAsync(cancellationToken);

        if (group.Visibility == "Private" && !activeMembers.Any(m => m.UserId == userId))
            throw new UnauthorizedAccessException("Only active members can view private group statistics.");

        var period = string.Equals(request.Period, "Monthly", StringComparison.OrdinalIgnoreCase)
            ? "Monthly"
            : "Weekly";
        var days = period == "Monthly" ? 30 : 7;
        var offset = request.TimeZoneOffsetMinutes ?? 0;
        var localToday = DateTime.UtcNow.AddMinutes(offset).Date;
        var periodUtcStart = localToday.AddDays(-(days - 1)).AddMinutes(-offset);

        var memberIds = activeMembers.Select(m => m.UserId).ToList();
        var completedSessions = await _context.StudySessions
            .AsNoTracking()
            .Where(s =>
                memberIds.Contains(s.UserId) &&
                s.IsCompleted &&
                !s.IsCancelled &&
                s.EndTime != null &&
                s.StartTime >= periodUtcStart)
            .Select(s => new { s.UserId, s.DurationMinutes })
            .ToListAsync(cancellationToken);

        var grouped = completedSessions
            .GroupBy(s => s.UserId)
            .ToDictionary(
                g => g.Key,
                g => (Minutes: g.Sum(x => Math.Max(0, x.DurationMinutes)), Count: g.Count()));

        var ranked = activeMembers
            .Where(m => m.User != null)
            .Select(m =>
            {
                grouped.TryGetValue(m.UserId, out var stats);
                return new
                {
                    m.UserId,
                    m.User!.DisplayName,
                    m.User.PublicCode,
                    TotalMinutes = stats.Minutes,
                    SessionCount = stats.Count
                };
            })
            .OrderByDescending(x => x.TotalMinutes)
            .ThenByDescending(x => x.SessionCount)
            .ThenBy(x => x.DisplayName)
            .Select((x, idx) => new GroupLeaderboardEntryDto(
                idx + 1,
                x.UserId,
                x.DisplayName,
                x.PublicCode,
                x.TotalMinutes,
                x.SessionCount))
            .ToList();

        return new GroupStatsDto(
            group.Id,
            period,
            ranked.Sum(r => r.TotalMinutes),
            ranked.Sum(r => r.SessionCount),
            ranked);
    }

    public async Task<GroupStudyRoomJoinDto> Handle(JoinGroupStudyRoomCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var group = await _context.StudyGroups
            .AsNoTracking()
            .FirstOrDefaultAsync(g => g.Id == request.GroupId, cancellationToken)
            ?? throw new KeyNotFoundException("Study group not found.");

        var isMember = await _context.StudyGroupMembers
            .AnyAsync(m => m.GroupId == group.Id && m.UserId == userId && m.Status == "Active", cancellationToken);
        if (!isMember)
            throw new UnauthorizedAccessException("Only active group members can enter the group study room.");

        return new GroupStudyRoomJoinDto(group.Id, group.ClassroomRoomCode, group.Name, 6);
    }

    public async Task<Unit> Handle(RecordGroupSessionActivityCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var isMember = await _context.StudyGroupMembers
            .AnyAsync(m => m.GroupId == request.GroupId && m.UserId == userId && m.Status == "Active", cancellationToken);
        if (!isMember)
            throw new UnauthorizedAccessException("Only active group members can record group session activity.");

        var user = await _context.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == userId, cancellationToken);
        var mins = Math.Max(1, request.DurationMinutes);
        var subj = string.IsNullOrWhiteSpace(request.SubjectName) ? "" : $" ({request.SubjectName.Trim()})";
        _context.GroupActivityEvents.Add(new GroupActivityEvent
        {
            GroupId = request.GroupId,
            ActorUserId = userId,
            EventType = "SessionCompleted",
            Summary = $"{user?.DisplayName ?? "Scholar"} completed a {mins}m study session{subj}",
            CreatedAt = DateTime.UtcNow
        });
        await _context.SaveChangesAsync(cancellationToken);
        return Unit.Value;
    }
}
