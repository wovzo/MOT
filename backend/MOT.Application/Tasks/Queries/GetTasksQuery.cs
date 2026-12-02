using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using MediatR;
using Microsoft.EntityFrameworkCore;
using MOT.Application.Common.Interfaces;

namespace MOT.Application.Tasks.Queries
{
    public class GetTasksQuery : IRequest<List<DailyTaskDto>>
    {
        public Guid? SubjectId { get; set; }
        public string? Status { get; set; } // pending, completed, overdue
        public string? Priority { get; set; } // Low, Medium, High
        public DateTime? DueFrom { get; set; }
        public DateTime? DueTo { get; set; }
        public int? Page { get; set; }
        public int? PageSize { get; set; }
    }

    public record DailyTaskDto(
        Guid Id,
        string Title,
        string? Description,
        bool IsCompleted,
        DateTime CreatedAt,
        Guid? SubjectId = null,
        string? SubjectName = null,
        string Priority = "Medium",
        DateTime? DueDate = null,
        string RecurrenceType = "None",
        string? RecurrenceDays = null,
        DateTime? RecurrenceEndDate = null,
        string? ClientTaskId = null);

    public class GetTasksQueryHandler : IRequestHandler<GetTasksQuery, List<DailyTaskDto>>
    {
        private readonly IAppDbContext _context;
        private readonly ICurrentUserService _currentUserService;

        public GetTasksQueryHandler(IAppDbContext context, ICurrentUserService currentUserService)
        {
            _context = context;
            _currentUserService = currentUserService;
        }

        public async Task<List<DailyTaskDto>> Handle(GetTasksQuery request, CancellationToken cancellationToken)
        {
            var userIdStr = _currentUserService.UserId ?? throw new UnauthorizedAccessException();
            if (!Guid.TryParse(userIdStr, out var userId))
                throw new UnauthorizedAccessException();

            var query = _context.Tasks
                .Include(t => t.Subject)
                .AsNoTracking()
                .Where(t => t.UserId == userId);

            if (request.SubjectId.HasValue)
            {
                query = query.Where(t => t.SubjectId == request.SubjectId.Value);
            }
            if (!string.IsNullOrWhiteSpace(request.Priority))
            {
                query = query.Where(t => t.Priority == request.Priority);
            }
            if (!string.IsNullOrWhiteSpace(request.Status))
            {
                var status = request.Status.Trim().ToLowerInvariant();
                var now = DateTime.UtcNow;
                if (status == "pending")
                    query = query.Where(t => !t.IsCompleted);
                else if (status == "completed")
                    query = query.Where(t => t.IsCompleted);
                else if (status == "overdue")
                    query = query.Where(t => !t.IsCompleted && t.DueDate.HasValue && t.DueDate.Value < now);
            }
            if (request.DueFrom.HasValue)
            {
                query = query.Where(t => t.DueDate.HasValue && t.DueDate.Value >= request.DueFrom.Value);
            }
            if (request.DueTo.HasValue)
            {
                query = query.Where(t => t.DueDate.HasValue && t.DueDate.Value <= request.DueTo.Value);
            }

            query = (request.DueFrom.HasValue || request.DueTo.HasValue)
                ? query.OrderBy(t => t.IsCompleted).ThenBy(t => t.DueDate ?? DateTime.MaxValue).ThenByDescending(t => t.CreatedAt)
                : query.OrderByDescending(t => t.CreatedAt);

            if (request.Page.HasValue && request.PageSize.HasValue && request.Page.Value > 0 && request.PageSize.Value > 0)
            {
                query = query.Skip((request.Page.Value - 1) * request.PageSize.Value).Take(request.PageSize.Value);
            }

            return await query
                .Select(t => new DailyTaskDto(
                    t.Id,
                    t.Title,
                    t.Description,
                    t.IsCompleted,
                    t.CreatedAt,
                    t.SubjectId,
                    t.Subject != null ? t.Subject.Name : null,
                    t.Priority,
                    t.DueDate,
                    t.RecurrenceType,
                    t.RecurrenceDays,
                    t.RecurrenceEndDate,
                    t.ClientTaskId))
                .ToListAsync(cancellationToken);
        }
    }
}
