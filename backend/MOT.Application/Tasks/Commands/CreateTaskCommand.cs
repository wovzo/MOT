using System;
using System.Threading;
using System.Threading.Tasks;
using MediatR;
using Microsoft.EntityFrameworkCore;
using MOT.Application.Common.Exceptions;
using MOT.Application.Common.Interfaces;
using MOT.Domain.Entities;

namespace MOT.Application.Tasks.Commands
{
    public class CreateTaskCommand : IRequest<Guid>
    {
        public string Title { get; set; } = string.Empty;
        public string? Description { get; set; }
        public Guid? SubjectId { get; set; }
        public string Priority { get; set; } = "Medium";
        public DateTime? DueDate { get; set; }
        public string RecurrenceType { get; set; } = "None";
        public string? RecurrenceDays { get; set; }
        public DateTime? RecurrenceEndDate { get; set; }
        public string? ClientTaskId { get; set; }
    }

    public class CreateTaskCommandHandler : IRequestHandler<CreateTaskCommand, Guid>
    {
        private readonly IAppDbContext _context;
        private readonly ICurrentUserService _currentUserService;

        public CreateTaskCommandHandler(IAppDbContext context, ICurrentUserService currentUserService)
        {
            _context = context;
            _currentUserService = currentUserService;
        }

        public async Task<Guid> Handle(CreateTaskCommand request, CancellationToken cancellationToken)
        {
            var userIdStr = _currentUserService.UserId ?? throw new UnauthorizedAccessException();
            if (!Guid.TryParse(userIdStr, out var userId))
                throw new UnauthorizedAccessException();

            if (!string.IsNullOrWhiteSpace(request.ClientTaskId))
            {
                var existing = await _context.Tasks
                    .FirstOrDefaultAsync(t => t.UserId == userId && t.ClientTaskId == request.ClientTaskId, cancellationToken);
                if (existing != null)
                {
                    return existing.Id;
                }
            }

            if (request.SubjectId.HasValue)
            {
                var subjectExists = await _context.Subjects
                    .AnyAsync(s => s.Id == request.SubjectId.Value && s.UserId == userId, cancellationToken);
                if (!subjectExists)
                    throw new SubjectNotFoundException(request.SubjectId.Value);
            }

            var task = new DailyTask
            {
                UserId = userId,
                Title = request.Title,
                Description = request.Description,
                SubjectId = request.SubjectId,
                Priority = string.IsNullOrWhiteSpace(request.Priority) ? "Medium" : request.Priority.Trim(),
                DueDate = request.DueDate?.ToUniversalTime(),
                RecurrenceType = string.IsNullOrWhiteSpace(request.RecurrenceType) ? "None" : request.RecurrenceType.Trim(),
                RecurrenceDays = string.IsNullOrWhiteSpace(request.RecurrenceDays) ? null : request.RecurrenceDays.Trim(),
                RecurrenceEndDate = request.RecurrenceEndDate?.ToUniversalTime(),
                ClientTaskId = string.IsNullOrWhiteSpace(request.ClientTaskId) ? null : request.ClientTaskId.Trim(),
                CreatedAt = DateTime.UtcNow,
                IsCompleted = false
            };

            _context.Tasks.Add(task);
            await _context.SaveChangesAsync(cancellationToken);

            return task.Id;
        }
    }
}
