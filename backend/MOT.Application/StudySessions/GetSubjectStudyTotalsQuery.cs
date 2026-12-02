using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using MediatR;
using Microsoft.EntityFrameworkCore;
using MOT.Application.Common.Interfaces;

namespace MOT.Application.StudySessions;

public record SubjectStudyTotalDto(
    Guid? SubjectId,
    string SubjectName,
    string ColorHex,
    int TotalSeconds,
    int TotalMinutes,
    int TodaySeconds,
    int TodayMinutes,
    int SessionCount);

public class GetSubjectStudyTotalsQuery : IRequest<List<SubjectStudyTotalDto>>
{
    public int? TimeZoneOffsetMinutes { get; set; }
}

public class GetSubjectStudyTotalsQueryHandler : IRequestHandler<GetSubjectStudyTotalsQuery, List<SubjectStudyTotalDto>>
{
    private readonly IAppDbContext _context;
    private readonly ICurrentUserService _currentUserService;

    public GetSubjectStudyTotalsQueryHandler(IAppDbContext context, ICurrentUserService currentUserService)
    {
        _context = context;
        _currentUserService = currentUserService;
    }

    public async Task<List<SubjectStudyTotalDto>> Handle(GetSubjectStudyTotalsQuery request, CancellationToken cancellationToken)
    {
        var userIdStr = _currentUserService.UserId ?? throw new UnauthorizedAccessException();
        if (!Guid.TryParse(userIdStr, out var userId))
            throw new UnauthorizedAccessException();

        var offset = request.TimeZoneOffsetMinutes ?? 0;
        var todayLocal = DateTime.UtcNow.AddMinutes(offset).Date;
        var todayUtcStart = todayLocal.AddMinutes(-offset);
        var todayUtcEnd = todayUtcStart.AddDays(1);

        var sessions = await _context.StudySessions
            .Include(s => s.Subject)
            .AsNoTracking()
            .Where(s => s.UserId == userId && s.IsCompleted && !s.IsCancelled)
            .ToListAsync(cancellationToken);

        return sessions
            .GroupBy(s => new
            {
                s.SubjectId,
                Name = s.Subject?.Name ?? "General",
                ColorHex = s.Subject?.ColorHex ?? "#6C5CE7"
            })
            .Select(g =>
            {
                var totalSec = g.Sum(x => x.AccumulatedSeconds > 0 ? x.AccumulatedSeconds : x.DurationMinutes * 60);
                var todaySec = g.Where(x => x.StartTime >= todayUtcStart && x.StartTime < todayUtcEnd)
                                .Sum(x => x.AccumulatedSeconds > 0 ? x.AccumulatedSeconds : x.DurationMinutes * 60);

                return new SubjectStudyTotalDto(
                    SubjectId: g.Key.SubjectId,
                    SubjectName: g.Key.Name,
                    ColorHex: g.Key.ColorHex,
                    TotalSeconds: totalSec,
                    TotalMinutes: totalSec / 60,
                    TodaySeconds: todaySec,
                    TodayMinutes: todaySec / 60,
                    SessionCount: g.Count());
            })
            .OrderByDescending(x => x.TotalSeconds)
            .ToList();
    }
}
