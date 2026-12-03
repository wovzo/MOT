using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using FluentValidation;
using MediatR;
using Microsoft.EntityFrameworkCore;
using MOT.Application.Common.Exceptions;
using MOT.Application.Common.Interfaces;
using MOT.Application.Notifications;
using MOT.Domain.Entities;

namespace MOT.Application.Revisions;

public record RevisionDto(
    Guid Id,
    string Title,
    Guid? SubjectId,
    string? SubjectName,
    Guid? ChapterId,
    Guid? TopicId,
    DateTime ScheduledAt,
    bool IsCompleted,
    DateTime? CompletedAt,
    bool IsOverdue,
    string? ClientRevisionId,
    DateTime CreatedAt);

public static class RevisionExtensions
{
    public static RevisionDto ToDto(this RevisionSchedule rev, DateTime? nowUtc = null)
    {
        var now = nowUtc ?? DateTime.UtcNow;
        return new RevisionDto(
            rev.Id,
            rev.Title,
            rev.SubjectId,
            rev.Subject?.Name,
            rev.ChapterId,
            rev.TopicId,
            rev.ScheduledAt,
            rev.IsCompleted,
            rev.CompletedAt,
            !rev.IsCompleted && rev.ScheduledAt < now,
            rev.ClientRevisionId,
            rev.CreatedAt);
    }
}

public class GetRevisionsQuery : IRequest<List<RevisionDto>> { }

public class CreateRevisionCommand : IRequest<RevisionDto>
{
    public string Title { get; set; } = string.Empty;
    public Guid? SubjectId { get; set; }
    public Guid? ChapterId { get; set; }
    public Guid? TopicId { get; set; }
    public DateTime ScheduledAt { get; set; }
    public string? ClientRevisionId { get; set; }
}

public class UpdateRevisionCommand : IRequest<RevisionDto>
{
    public Guid Id { get; set; }
    public string Title { get; set; } = string.Empty;
    public DateTime ScheduledAt { get; set; }
    public bool? IsCompleted { get; set; }
}

public class ToggleRevisionCommand : IRequest<RevisionDto>
{
    public Guid Id { get; set; }
}

public class DeleteRevisionCommand : IRequest<Unit>
{
    public Guid Id { get; set; }
}

public class CreateRevisionCommandValidator : AbstractValidator<CreateRevisionCommand>
{
    public CreateRevisionCommandValidator()
    {
        RuleFor(x => x.Title).NotEmpty().MaximumLength(200);
        RuleFor(x => x.ClientRevisionId).MaximumLength(64);
    }
}

public class RevisionHandlers :
    IRequestHandler<GetRevisionsQuery, List<RevisionDto>>,
    IRequestHandler<CreateRevisionCommand, RevisionDto>,
    IRequestHandler<UpdateRevisionCommand, RevisionDto>,
    IRequestHandler<ToggleRevisionCommand, RevisionDto>,
    IRequestHandler<DeleteRevisionCommand, Unit>
{
    private readonly IAppDbContext _context;
    private readonly ICurrentUserService _currentUserService;
    private readonly INotificationService? _notifications;

    public RevisionHandlers(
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

    public async Task<List<RevisionDto>> Handle(GetRevisionsQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var list = await _context.RevisionSchedules
            .Include(r => r.Subject)
            .AsNoTracking()
            .Where(r => r.UserId == userId)
            .OrderBy(r => r.IsCompleted)
            .ThenBy(r => r.ScheduledAt)
            .ToListAsync(cancellationToken);

        return list.Select(r => r.ToDto()).ToList();
    }

    public async Task<RevisionDto> Handle(CreateRevisionCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        if (!string.IsNullOrWhiteSpace(request.ClientRevisionId))
        {
            var existing = await _context.RevisionSchedules.Include(r => r.Subject)
                .FirstOrDefaultAsync(r => r.UserId == userId && r.ClientRevisionId == request.ClientRevisionId, cancellationToken);
            if (existing != null) return existing.ToDto();
        }

        if (request.SubjectId.HasValue)
        {
            var exists = await _context.Subjects.AnyAsync(s => s.Id == request.SubjectId.Value && s.UserId == userId, cancellationToken);
            if (!exists) throw new SubjectNotFoundException(request.SubjectId.Value);
        }

        var rev = new RevisionSchedule
        {
            UserId = userId,
            SubjectId = request.SubjectId,
            ChapterId = request.ChapterId,
            TopicId = request.TopicId,
            Title = request.Title.Trim(),
            ScheduledAt = request.ScheduledAt.ToUniversalTime(),
            ClientRevisionId = string.IsNullOrWhiteSpace(request.ClientRevisionId) ? null : request.ClientRevisionId.Trim(),
            CreatedAt = DateTime.UtcNow
        };
        _context.RevisionSchedules.Add(rev);
        await _context.SaveChangesAsync(cancellationToken);

        if (_notifications != null)
        {
            await _notifications.TryCreateNotificationAsync(new CreateNotificationRequest(
                RecipientUserId: userId,
                Category: "Revisions",
                NotificationType: "RevisionScheduled",
                Title: "Revision Scheduled",
                Message: $"\"{rev.Title}\" scheduled for {rev.ScheduledAt:yyyy-MM-dd HH:mm} UTC.",
                RelatedEntityId: rev.Id,
                RelatedEntityType: "RevisionSchedule",
                DeduplicationKey: $"rev_sched_{rev.Id}"), cancellationToken);
        }

        return rev.ToDto();
    }

    public async Task<RevisionDto> Handle(UpdateRevisionCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var rev = await _context.RevisionSchedules.Include(r => r.Subject)
            .FirstOrDefaultAsync(r => r.Id == request.Id && r.UserId == userId, cancellationToken)
            ?? throw new KeyNotFoundException($"Revision {request.Id} not found.");

        rev.Title = request.Title.Trim();
        rev.ScheduledAt = request.ScheduledAt.ToUniversalTime();
        if (request.IsCompleted.HasValue)
        {
            rev.IsCompleted = request.IsCompleted.Value;
            rev.CompletedAt = rev.IsCompleted ? DateTime.UtcNow : null;
        }
        await _context.SaveChangesAsync(cancellationToken);
        return rev.ToDto();
    }

    public async Task<RevisionDto> Handle(ToggleRevisionCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var rev = await _context.RevisionSchedules.Include(r => r.Subject)
            .FirstOrDefaultAsync(r => r.Id == request.Id && r.UserId == userId, cancellationToken)
            ?? throw new KeyNotFoundException($"Revision {request.Id} not found.");

        rev.IsCompleted = !rev.IsCompleted;
        rev.CompletedAt = rev.IsCompleted ? DateTime.UtcNow : null;
        await _context.SaveChangesAsync(cancellationToken);
        return rev.ToDto();
    }

    public async Task<Unit> Handle(DeleteRevisionCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var rev = await _context.RevisionSchedules
            .FirstOrDefaultAsync(r => r.Id == request.Id && r.UserId == userId, cancellationToken)
            ?? throw new KeyNotFoundException($"Revision {request.Id} not found.");

        _context.RevisionSchedules.Remove(rev);
        await _context.SaveChangesAsync(cancellationToken);
        return Unit.Value;
    }
}
