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

namespace MOT.Application.Syllabus;

public record SyllabusTopicDto(Guid Id, Guid ChapterId, string Title, string Status, int OrderIndex);

public record SyllabusChapterDto(
    Guid Id,
    Guid SubjectId,
    string Title,
    int OrderIndex,
    int TotalTopics,
    int CompletedTopics,
    double CompletionPercentage,
    List<SyllabusTopicDto> Topics);

public record SubjectSyllabusDto(
    Guid SubjectId,
    int TotalChapters,
    int TotalTopics,
    int CompletedTopics,
    int InProgressTopics,
    double CompletionPercentage,
    List<SyllabusChapterDto> Chapters);

public static class SyllabusProgressCalculator
{
    // Weighted progress rule: Completed = 1.0, InProgress = 0.5, NotStarted = 0.0
    public static double CalculatePercentage(IEnumerable<SyllabusTopic> topics)
    {
        var list = topics.ToList();
        if (list.Count == 0) return 0.0;
        double score = list.Sum(t => t.Status switch
        {
            "Completed" => 1.0,
            "InProgress" => 0.5,
            _ => 0.0
        });
        return Math.Round(score / list.Count * 100.0, 1);
    }
}

public class GetSubjectSyllabusQuery : IRequest<SubjectSyllabusDto>
{
    public Guid SubjectId { get; set; }
}

public class CreateChapterCommand : IRequest<SyllabusChapterDto>
{
    public Guid SubjectId { get; set; }
    public string Title { get; set; } = string.Empty;
}

public class UpdateChapterCommand : IRequest<SyllabusChapterDto>
{
    public Guid Id { get; set; }
    public string Title { get; set; } = string.Empty;
}

public class DeleteChapterCommand : IRequest<Unit>
{
    public Guid Id { get; set; }
}

public class ReorderChaptersCommand : IRequest<Unit>
{
    public Guid SubjectId { get; set; }
    public List<Guid> ChapterIds { get; set; } = new();
}

public class CreateTopicCommand : IRequest<SyllabusTopicDto>
{
    public Guid ChapterId { get; set; }
    public string Title { get; set; } = string.Empty;
    public string Status { get; set; } = "NotStarted";
}

public class UpdateTopicCommand : IRequest<SyllabusTopicDto>
{
    public Guid Id { get; set; }
    public string Title { get; set; } = string.Empty;
    public string Status { get; set; } = "NotStarted";
}

public class DeleteTopicCommand : IRequest<Unit>
{
    public Guid Id { get; set; }
}

public class CreateChapterCommandValidator : AbstractValidator<CreateChapterCommand>
{
    public CreateChapterCommandValidator()
    {
        RuleFor(x => x.SubjectId).NotEmpty();
        RuleFor(x => x.Title).NotEmpty().MaximumLength(150);
    }
}

public class CreateTopicCommandValidator : AbstractValidator<CreateTopicCommand>
{
    private static readonly string[] AllowedStatuses = { "NotStarted", "InProgress", "Completed" };
    public CreateTopicCommandValidator()
    {
        RuleFor(x => x.ChapterId).NotEmpty();
        RuleFor(x => x.Title).NotEmpty().MaximumLength(200);
        RuleFor(x => x.Status).Must(s => AllowedStatuses.Contains(s))
            .WithMessage("Status must be NotStarted, InProgress, or Completed.");
    }
}

public class UpdateTopicCommandValidator : AbstractValidator<UpdateTopicCommand>
{
    private static readonly string[] AllowedStatuses = { "NotStarted", "InProgress", "Completed" };
    public UpdateTopicCommandValidator()
    {
        RuleFor(x => x.Id).NotEmpty();
        RuleFor(x => x.Title).NotEmpty().MaximumLength(200);
        RuleFor(x => x.Status).Must(s => AllowedStatuses.Contains(s))
            .WithMessage("Status must be NotStarted, InProgress, or Completed.");
    }
}

public class SyllabusHandlers :
    IRequestHandler<GetSubjectSyllabusQuery, SubjectSyllabusDto>,
    IRequestHandler<CreateChapterCommand, SyllabusChapterDto>,
    IRequestHandler<UpdateChapterCommand, SyllabusChapterDto>,
    IRequestHandler<DeleteChapterCommand, Unit>,
    IRequestHandler<ReorderChaptersCommand, Unit>,
    IRequestHandler<CreateTopicCommand, SyllabusTopicDto>,
    IRequestHandler<UpdateTopicCommand, SyllabusTopicDto>,
    IRequestHandler<DeleteTopicCommand, Unit>
{
    private readonly IAppDbContext _context;
    private readonly ICurrentUserService _currentUserService;

    public SyllabusHandlers(IAppDbContext context, ICurrentUserService currentUserService)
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

    public async Task<SubjectSyllabusDto> Handle(GetSubjectSyllabusQuery request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var subjectExists = await _context.Subjects.AnyAsync(s => s.Id == request.SubjectId && s.UserId == userId, cancellationToken);
        if (!subjectExists) throw new SubjectNotFoundException(request.SubjectId);

        var chapters = await _context.SyllabusChapters
            .AsNoTracking()
            .Where(c => c.UserId == userId && c.SubjectId == request.SubjectId)
            .OrderBy(c => c.OrderIndex)
            .ThenBy(c => c.CreatedAt)
            .ToListAsync(cancellationToken);

        var chapterIds = chapters.Select(c => c.Id).ToList();
        var allTopics = chapterIds.Count == 0
            ? new List<SyllabusTopic>()
            : await _context.SyllabusTopics
                .AsNoTracking()
                .Where(t => t.UserId == userId && chapterIds.Contains(t.ChapterId))
                .OrderBy(t => t.OrderIndex)
                .ToListAsync(cancellationToken);

        var topicsByChapter = allTopics.GroupBy(t => t.ChapterId).ToDictionary(g => g.Key, g => g.ToList());
        var chapterDtos = chapters.Select(c =>
        {
            var topics = topicsByChapter.TryGetValue(c.Id, out var list) ? list : new List<SyllabusTopic>();
            return new SyllabusChapterDto(
                c.Id,
                c.SubjectId,
                c.Title,
                c.OrderIndex,
                topics.Count,
                topics.Count(t => t.Status == "Completed"),
                SyllabusProgressCalculator.CalculatePercentage(topics),
                topics.Select(t => new SyllabusTopicDto(t.Id, t.ChapterId, t.Title, t.Status, t.OrderIndex)).ToList());
        }).ToList();

        return new SubjectSyllabusDto(
            request.SubjectId,
            chapterDtos.Count,
            allTopics.Count,
            allTopics.Count(t => t.Status == "Completed"),
            allTopics.Count(t => t.Status == "InProgress"),
            SyllabusProgressCalculator.CalculatePercentage(allTopics),
            chapterDtos);
    }

    public async Task<SyllabusChapterDto> Handle(CreateChapterCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var subjectExists = await _context.Subjects.AnyAsync(s => s.Id == request.SubjectId && s.UserId == userId, cancellationToken);
        if (!subjectExists) throw new SubjectNotFoundException(request.SubjectId);

        var maxOrder = await _context.SyllabusChapters
            .Where(c => c.UserId == userId && c.SubjectId == request.SubjectId)
            .Select(c => (int?)c.OrderIndex)
            .MaxAsync(cancellationToken) ?? -1;

        var chapter = new SyllabusChapter
        {
            UserId = userId,
            SubjectId = request.SubjectId,
            Title = request.Title.Trim(),
            OrderIndex = maxOrder + 1,
            CreatedAt = DateTime.UtcNow
        };
        _context.SyllabusChapters.Add(chapter);
        await _context.SaveChangesAsync(cancellationToken);

        return new SyllabusChapterDto(chapter.Id, chapter.SubjectId, chapter.Title, chapter.OrderIndex, 0, 0, 0.0, new List<SyllabusTopicDto>());
    }

    public async Task<SyllabusChapterDto> Handle(UpdateChapterCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var chapter = await _context.SyllabusChapters.Include(c => c.Topics)
            .FirstOrDefaultAsync(c => c.Id == request.Id && c.UserId == userId, cancellationToken)
            ?? throw new KeyNotFoundException($"Chapter {request.Id} not found.");

        chapter.Title = request.Title.Trim();
        await _context.SaveChangesAsync(cancellationToken);

        var topics = chapter.Topics.OrderBy(t => t.OrderIndex).ToList();
        return new SyllabusChapterDto(
            chapter.Id, chapter.SubjectId, chapter.Title, chapter.OrderIndex,
            topics.Count, topics.Count(t => t.Status == "Completed"),
            SyllabusProgressCalculator.CalculatePercentage(topics),
            topics.Select(t => new SyllabusTopicDto(t.Id, t.ChapterId, t.Title, t.Status, t.OrderIndex)).ToList());
    }

    public async Task<Unit> Handle(DeleteChapterCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var chapter = await _context.SyllabusChapters
            .FirstOrDefaultAsync(c => c.Id == request.Id && c.UserId == userId, cancellationToken)
            ?? throw new KeyNotFoundException($"Chapter {request.Id} not found.");

        _context.SyllabusChapters.Remove(chapter);
        await _context.SaveChangesAsync(cancellationToken);
        return Unit.Value;
    }

    public async Task<Unit> Handle(ReorderChaptersCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var chapters = await _context.SyllabusChapters
            .Where(c => c.UserId == userId && c.SubjectId == request.SubjectId)
            .ToListAsync(cancellationToken);

        for (int i = 0; i < request.ChapterIds.Count; i++)
        {
            var ch = chapters.FirstOrDefault(c => c.Id == request.ChapterIds[i]);
            if (ch != null) ch.OrderIndex = i;
        }
        await _context.SaveChangesAsync(cancellationToken);
        return Unit.Value;
    }

    public async Task<SyllabusTopicDto> Handle(CreateTopicCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var chapter = await _context.SyllabusChapters
            .FirstOrDefaultAsync(c => c.Id == request.ChapterId && c.UserId == userId, cancellationToken)
            ?? throw new KeyNotFoundException($"Chapter {request.ChapterId} not found.");

        var maxOrder = await _context.SyllabusTopics
            .Where(t => t.ChapterId == chapter.Id)
            .Select(t => (int?)t.OrderIndex)
            .MaxAsync(cancellationToken) ?? -1;

        var topic = new SyllabusTopic
        {
            UserId = userId,
            ChapterId = chapter.Id,
            Title = request.Title.Trim(),
            Status = request.Status,
            OrderIndex = maxOrder + 1,
            UpdatedAt = DateTime.UtcNow
        };
        _context.SyllabusTopics.Add(topic);
        await _context.SaveChangesAsync(cancellationToken);
        return new SyllabusTopicDto(topic.Id, topic.ChapterId, topic.Title, topic.Status, topic.OrderIndex);
    }

    public async Task<SyllabusTopicDto> Handle(UpdateTopicCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var topic = await _context.SyllabusTopics
            .FirstOrDefaultAsync(t => t.Id == request.Id && t.UserId == userId, cancellationToken)
            ?? throw new KeyNotFoundException($"Topic {request.Id} not found.");

        topic.Title = request.Title.Trim();
        topic.Status = request.Status;
        topic.UpdatedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync(cancellationToken);
        return new SyllabusTopicDto(topic.Id, topic.ChapterId, topic.Title, topic.Status, topic.OrderIndex);
    }

    public async Task<Unit> Handle(DeleteTopicCommand request, CancellationToken cancellationToken)
    {
        var userId = GetUserId();
        var topic = await _context.SyllabusTopics
            .FirstOrDefaultAsync(t => t.Id == request.Id && t.UserId == userId, cancellationToken)
            ?? throw new KeyNotFoundException($"Topic {request.Id} not found.");

        _context.SyllabusTopics.Remove(topic);
        await _context.SaveChangesAsync(cancellationToken);
        return Unit.Value;
    }
}
