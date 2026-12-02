using System;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using MediatR;
using Microsoft.EntityFrameworkCore;
using MOT.Application.Common;
using MOT.Application.Common.Exceptions;
using MOT.Application.Common.Interfaces;
using MOT.Application.Gamification;
using MOT.Domain.Entities;
using MOT.Domain.Gamification;

namespace MOT.Application.StudySessions;

public class SyncOfflineStudySessionCommand : IRequest<StudySessionDto>
{
    public string ClientSessionId { get; set; } = string.Empty;
    public string Title { get; set; } = "Focus Session";
    public Guid? SubjectId { get; set; }
    public string StudyMode { get; set; } = "Normal";
    public int? TargetDurationSeconds { get; set; }
    public int? BreakDurationSeconds { get; set; }
    public DateTime StartTimeUtc { get; set; }
    public DateTime? EndTimeUtc { get; set; }
    public int AccumulatedSeconds { get; set; }
    public int AccumulatedBreakSeconds { get; set; }
    public int PausedDurationSeconds { get; set; }
    public bool IsPaused { get; set; }
    public DateTime? LastPausedAtUtc { get; set; }
    public DateTime? LastResumedAtUtc { get; set; }
    public bool IsCompleted { get; set; }
    public bool IsCancelled { get; set; }
    public bool WasCameraEnabled { get; set; }
    public int CameraEnabledSeconds { get; set; }
}

public class SyncOfflineStudySessionCommandHandler : IRequestHandler<SyncOfflineStudySessionCommand, StudySessionDto>
{
    private const int MaxSessionSeconds = 24 * 3600;
    private readonly IAppDbContext _context;
    private readonly ICurrentUserService _currentUserService;
    private readonly IGamificationService _gamificationService;
    private readonly IAchievementService _achievementService;

    public SyncOfflineStudySessionCommandHandler(
        IAppDbContext context,
        ICurrentUserService currentUserService,
        IGamificationService gamificationService,
        IAchievementService achievementService)
    {
        _context = context;
        _currentUserService = currentUserService;
        _gamificationService = gamificationService;
        _achievementService = achievementService;
    }

    public async Task<StudySessionDto> Handle(SyncOfflineStudySessionCommand request, CancellationToken cancellationToken)
    {
        var userIdStr = _currentUserService.UserId ?? throw new UnauthorizedAccessException();
        if (!Guid.TryParse(userIdStr, out var userId))
            throw new UnauthorizedAccessException();

        var clientId = request.ClientSessionId.Trim();

        using (await UserConcurrencyLock.LockAsync(userId, cancellationToken))
        {
            var existing = await _context.StudySessions
                .Include(s => s.Subject)
                .FirstOrDefaultAsync(s => s.UserId == userId && s.ClientSessionId == clientId, cancellationToken);

            if (existing != null)
            {
                return existing.ToDto();
            }

            if (request.SubjectId.HasValue)
            {
                var subjectExists = await _context.Subjects
                    .AnyAsync(s => s.Id == request.SubjectId.Value && s.UserId == userId, cancellationToken);
                if (!subjectExists)
                {
                    throw new SubjectNotFoundException(request.SubjectId.Value);
                }
            }

            var isFinalized = request.IsCompleted || request.IsCancelled;
            if (!isFinalized)
            {
                var hasOtherActive = await _context.StudySessions
                    .AnyAsync(s => s.UserId == userId && !s.IsCompleted && !s.IsCancelled && s.EndTime == null, cancellationToken);
                if (hasOtherActive)
                {
                    throw new ActiveStudySessionAlreadyExistsException();
                }
            }

            var now = DateTime.UtcNow;
            var startUtc = request.StartTimeUtc.ToUniversalTime();
            if (startUtc > now.AddMinutes(5))
            {
                startUtc = now;
            }

            DateTime? endUtc = request.EndTimeUtc?.ToUniversalTime();
            if (isFinalized && (!endUtc.HasValue || endUtc.Value < startUtc))
            {
                endUtc = now;
            }

            var clampedSeconds = Math.Clamp(request.AccumulatedSeconds, 0, MaxSessionSeconds);
            if (endUtc.HasValue)
            {
                var wallSeconds = Math.Max(0, (int)(endUtc.Value - startUtc).TotalSeconds);
                if (wallSeconds > 0)
                {
                    clampedSeconds = Math.Min(clampedSeconds, wallSeconds + 60);
                }
            }

            var session = new StudySession
            {
                UserId = userId,
                ActiveUserId = isFinalized ? null : userId,
                ClientSessionId = clientId,
                Title = string.IsNullOrWhiteSpace(request.Title) ? "Focus Session" : request.Title.Trim(),
                SubjectId = request.SubjectId,
                StudyMode = string.IsNullOrWhiteSpace(request.StudyMode) ? "Normal" : request.StudyMode.Trim(),
                TargetDurationSeconds = request.TargetDurationSeconds,
                BreakDurationSeconds = request.BreakDurationSeconds,
                StartTime = startUtc,
                EndTime = isFinalized ? endUtc : null,
                AccumulatedSeconds = clampedSeconds,
                AccumulatedBreakSeconds = Math.Max(0, request.AccumulatedBreakSeconds),
                PausedDurationSeconds = Math.Max(0, request.PausedDurationSeconds),
                DurationMinutes = request.IsCancelled ? 0 : Math.Max(0, clampedSeconds / 60),
                IsPaused = !isFinalized && request.IsPaused,
                LastPausedAt = !isFinalized && request.IsPaused ? request.LastPausedAtUtc?.ToUniversalTime() : null,
                LastResumedAt = !isFinalized && !request.IsPaused ? (request.LastResumedAtUtc?.ToUniversalTime() ?? startUtc) : null,
                IsCompleted = !request.IsCancelled && request.IsCompleted,
                IsCancelled = request.IsCancelled,
                WasCameraEnabled = request.WasCameraEnabled,
                CameraEnabledSeconds = Math.Max(0, request.CameraEnabledSeconds)
            };

            _context.StudySessions.Add(session);

            if (session.IsCompleted && !session.IsCancelled)
            {
                await _gamificationService.AwardStudySessionXpAsync(userId, session, cancellationToken);
                await _achievementService.EvaluateStudySessionAchievementsAsync(userId, session, cancellationToken);
            }

            try
            {
                await _context.SaveChangesAsync(cancellationToken);
            }
            catch (DbUpdateException ex) when (_gamificationService.IsXpDuplicateCollision(ex) || _achievementService.IsAchievementDuplicateCollision(ex))
            {
                _gamificationService.HandleDuplicateCollision(userId, XpSourceTypes.StudySession, session.Id.ToString());
                if (_context is DbContext dbContext)
                {
                    var entry = dbContext.ChangeTracker.Entries<StudySession>().FirstOrDefault(e => e.Entity.Id == session.Id);
                    entry?.Reload();
                }
            }

            return session.ToDto();
        }
    }
}
