using MediatR;
using Microsoft.EntityFrameworkCore;
using MOT.Application.Common.Exceptions;
using MOT.Application.Common.Interfaces;
using MOT.Domain.Entities;
using System;
using System.Threading;
using System.Threading.Tasks;

namespace MOT.Application.StudySessions
{
    public class StartStudySessionCommand : IRequest<StudySessionDto>
    {
        public string Title { get; set; } = "Focus Session";
        public Guid? SubjectId { get; set; }
        public string StudyMode { get; set; } = "Normal";
        public int? TargetDurationSeconds { get; set; }
        public int? BreakDurationSeconds { get; set; }
        public string? ClientSessionId { get; set; }
        public DateTime? StartTimeUtc { get; set; }
    }

    public class StartStudySessionCommandHandler : IRequestHandler<StartStudySessionCommand, StudySessionDto>
    {
        private readonly IAppDbContext _context;
        private readonly ICurrentUserService _currentUserService;

        public StartStudySessionCommandHandler(IAppDbContext context, ICurrentUserService currentUserService)
        {
            _context = context;
            _currentUserService = currentUserService;
        }

        public async Task<StudySessionDto> Handle(StartStudySessionCommand request, CancellationToken cancellationToken)
        {
            var userIdStr = _currentUserService.UserId ?? throw new UnauthorizedAccessException();
            if (!Guid.TryParse(userIdStr, out var userId))
                throw new UnauthorizedAccessException();

            if (!string.IsNullOrWhiteSpace(request.ClientSessionId))
            {
                var existingByClient = await _context.StudySessions
                    .Include(s => s.Subject)
                    .FirstOrDefaultAsync(s => s.UserId == userId && s.ClientSessionId == request.ClientSessionId, cancellationToken);
                if (existingByClient != null)
                {
                    return existingByClient.ToDto();
                }
            }

            var hasActiveSession = await _context.StudySessions
                .AnyAsync(s => s.UserId == userId && !s.IsCompleted && !s.IsCancelled && s.EndTime == null, cancellationToken);

            if (hasActiveSession)
            {
                throw new ActiveStudySessionAlreadyExistsException();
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

            var now = DateTime.UtcNow;
            var startTime = request.StartTimeUtc.HasValue && request.StartTimeUtc.Value <= now.AddMinutes(2)
                ? request.StartTimeUtc.Value.ToUniversalTime()
                : now;

            var session = new StudySession
            {
                UserId = userId,
                ActiveUserId = userId,
                Title = request.Title,
                SubjectId = request.SubjectId,
                StudyMode = string.IsNullOrWhiteSpace(request.StudyMode) ? "Normal" : request.StudyMode.Trim(),
                TargetDurationSeconds = request.TargetDurationSeconds,
                BreakDurationSeconds = request.BreakDurationSeconds,
                ClientSessionId = string.IsNullOrWhiteSpace(request.ClientSessionId) ? null : request.ClientSessionId.Trim(),
                StartTime = startTime,
                LastResumedAt = startTime,
                IsPaused = false,
                AccumulatedSeconds = 0,
                AccumulatedBreakSeconds = 0,
                PausedDurationSeconds = 0,
                IsCompleted = false,
                IsCancelled = false
            };

            _context.StudySessions.Add(session);
            await _context.SaveChangesAsync(cancellationToken);

            return session.ToDto(now);
        }
    }
}
