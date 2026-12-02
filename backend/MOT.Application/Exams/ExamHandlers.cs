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
using MOT.Domain.Entities;

namespace MOT.Application.Exams;

public record ExamDto(
    Guid Id,
    string Name,
    string? Description,
    Guid? SubjectId,
    string? SubjectName,
    DateTime ExamDate,
    int TargetHours,
    bool IsCompleted,
    int DaysRemaining,
    bool IsToday,
    bool IsPast,
    DateTime CreatedAt);

public static class ExamExtensions
{
    public static ExamDto ToDto(this Exam exam, int timeZoneOffsetMinutes = 0, DateTime? nowUtc = null)
    {
        var now = nowUtc ?? DateTime.UtcNow;
        var localToday = now.AddMinutes(timeZoneOffsetMinutes).Date;
        var examLocalDate = exam.ExamDate.AddMinutes(timeZoneOffsetMinutes).Date;
        var daysRemaining = (examLocalDate - localToday).Days;

        return new ExamDto(
            exam.Id,
            exam.Name,
            exam.Description,
            exam.SubjectId,
            exam.Subject?.Name,
            exam.ExamDate,
            exam.TargetHours,
            exam.IsCompleted,
            daysRemaining,
            daysRemaining == 0,
            daysRemaining < 0,
            exam.CreatedAt);
    }
}

public class GetExamsQuery : IRequest<List<ExamDto>>
{
    public int? TimeZoneOffsetMinutes { get; set; }
}

public class CreateExamCommand : IRequest<ExamDto>
{
    public string Name { get; set; } = string.Empty;
    public string? Description { get; set; }
    public Guid? SubjectId { get; set; }
    public DateTime ExamDate { get; set; }
    public int TargetHours { get; set; } = 0;
    public int? TimeZoneOffsetMinutes { get; set; }
}

public class UpdateExamCommand : IRequest<ExamDto>
{
    public Guid Id { get; set; }
    public string Name { get; set; } = string.Empty;
    public string? Description { get; set; }
    public Guid? SubjectId { get; set; }
    public DateTime ExamDate { get; set; }
    public int TargetHours { get; set; } = 0;
    public bool? IsCompleted { get; set; }
    public int? TimeZoneOffsetMinutes { get; set; }
}

public class ToggleExamCommand : IRequest<ExamDto>
{
    public Guid Id { get; set; }
    public int? TimeZoneOffsetMinutes { get; set; }
}

public class DeleteExamCommand : IRequest<Unit>
{
    public Guid Id { get; set; }
}

public class CreateExamCommandValidator : AbstractValidator<CreateExamCommand>
{
    public CreateExamCommandValidator()
    {
        RuleFor(x => x.Name).NotEmpty().MaximumLength(150);
        RuleFor(x => x.Description).MaximumLength(500);
        RuleFor(x => x.TargetHours).GreaterThanOrEqualTo(0);
    }
}

public class UpdateExamCommandValidator : AbstractValidator<UpdateExamCommand>
{
    public UpdateExamCommandValidator()
    {
        RuleFor(x => x.Id).NotEmpty();
        RuleFor(x => x.Name).NotEmpty().MaximumLength(150);
        RuleFor(x => x.Description).MaximumLength(500);
        RuleFor(x => x.TargetHours).GreaterThanOrEqualTo(0);
    }
}

public class ExamHandlers :
    IRequestHandler<GetExamsQuery, List<ExamDto>>,
    IRequestHandler<CreateExamCommand, ExamDto>,
    IRequestHandler<UpdateExamCommand, ExamDto>,
    IRequestHandler<ToggleExamCommand, ExamDto>,
    IRequestHandler<DeleteExamCommand, Unit>
{
    private readonly IAppDbContext _context;
    private readonly ICurrentUserService _currentUserService;

    public ExamHandlers(IAppDbContext context, ICurrentUserService currentUserService)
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

    public async Task<List<ExamDto>> Handle(GetExamsQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var offset = request.TimeZoneOffsetMinutes ?? 0;
        var exams = await _context.Exams
            .Include(e => e.Subject)
            .AsNoTracking()
            .Where(e => e.UserId == userId)
            .OrderBy(e => e.IsCompleted)
            .ThenBy(e => e.ExamDate)
            .ToListAsync(cancellationToken);

        return exams.Select(e => e.ToDto(offset)).ToList();
    }

    public async Task<ExamDto> Handle(CreateExamCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        if (request.SubjectId.HasValue)
        {
            var exists = await _context.Subjects.AnyAsync(s => s.Id == request.SubjectId.Value && s.UserId == userId, cancellationToken);
            if (!exists) throw new SubjectNotFoundException(request.SubjectId.Value);
        }

        var exam = new Exam
        {
            UserId = userId,
            SubjectId = request.SubjectId,
            Name = request.Name.Trim(),
            Description = request.Description?.Trim(),
            ExamDate = request.ExamDate.ToUniversalTime(),
            TargetHours = request.TargetHours,
            CreatedAt = DateTime.UtcNow
        };

        _context.Exams.Add(exam);
        await _context.SaveChangesAsync(cancellationToken);
        return exam.ToDto(request.TimeZoneOffsetMinutes ?? 0);
    }

    public async Task<ExamDto> Handle(UpdateExamCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var exam = await _context.Exams.Include(e => e.Subject)
            .FirstOrDefaultAsync(e => e.Id == request.Id && e.UserId == userId, cancellationToken)
            ?? throw new KeyNotFoundException($"Exam {request.Id} not found.");

        if (request.SubjectId.HasValue)
        {
            var exists = await _context.Subjects.AnyAsync(s => s.Id == request.SubjectId.Value && s.UserId == userId, cancellationToken);
            if (!exists) throw new SubjectNotFoundException(request.SubjectId.Value);
        }

        exam.Name = request.Name.Trim();
        exam.Description = request.Description?.Trim();
        exam.SubjectId = request.SubjectId;
        exam.ExamDate = request.ExamDate.ToUniversalTime();
        exam.TargetHours = request.TargetHours;
        if (request.IsCompleted.HasValue) exam.IsCompleted = request.IsCompleted.Value;
        exam.UpdatedAt = DateTime.UtcNow;

        await _context.SaveChangesAsync(cancellationToken);
        return exam.ToDto(request.TimeZoneOffsetMinutes ?? 0);
    }

    public async Task<ExamDto> Handle(ToggleExamCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var exam = await _context.Exams.Include(e => e.Subject)
            .FirstOrDefaultAsync(e => e.Id == request.Id && e.UserId == userId, cancellationToken)
            ?? throw new KeyNotFoundException($"Exam {request.Id} not found.");

        exam.IsCompleted = !exam.IsCompleted;
        exam.UpdatedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(cancellationToken);
        return exam.ToDto(request.TimeZoneOffsetMinutes ?? 0);
    }

    public async Task<Unit> Handle(DeleteExamCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var exam = await _context.Exams
            .FirstOrDefaultAsync(e => e.Id == request.Id && e.UserId == userId, cancellationToken)
            ?? throw new KeyNotFoundException($"Exam {request.Id} not found.");

        _context.Exams.Remove(exam);
        await _context.SaveChangesAsync(cancellationToken);
        return Unit.Value;
    }
}
