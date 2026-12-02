using System;
using System.Threading;
using System.Threading.Tasks;
using MediatR;
using Microsoft.EntityFrameworkCore;
using MOT.Application.Common;
using MOT.Application.Common.Exceptions;
using MOT.Application.Common.Interfaces;
using MOT.Application.Gamification;
using MOT.Application.Tasks.Queries;
using MOT.Domain.Entities;
using MOT.Domain.Gamification;

namespace MOT.Application.Tasks.Commands
{
    public class UpdateTaskCommand : IRequest<DailyTaskDto>
    {
        public Guid Id { get; set; }
        public string Title { get; set; } = string.Empty;
        public string? Description { get; set; }
        public bool? IsCompleted { get; set; }
        public Guid? SubjectId { get; set; }
        public string? Priority { get; set; }
        public DateTime? DueDate { get; set; }
        public string? RecurrenceType { get; set; }
        public string? RecurrenceDays { get; set; }
        public DateTime? RecurrenceEndDate { get; set; }
    }

    public class UpdateTaskCommandHandler : IRequestHandler<UpdateTaskCommand, DailyTaskDto>
    {
        private readonly IAppDbContext _context;
        private readonly ICurrentUserService _currentUserService;
        private readonly IGamificationService? _gamificationService;
        private readonly IAchievementService? _achievementService;

        public UpdateTaskCommandHandler(
            IAppDbContext context,
            ICurrentUserService currentUserService,
            IGamificationService? gamificationService = null,
            IAchievementService? achievementService = null)
        {
            _context = context;
            _currentUserService = currentUserService;
            _gamificationService = gamificationService;
            _achievementService = achievementService;
        }

        public async Task<DailyTaskDto> Handle(UpdateTaskCommand request, CancellationToken cancellationToken)
        {
            var userIdStr = _currentUserService.UserId ?? throw new UnauthorizedAccessException();
            if (!Guid.TryParse(userIdStr, out var userId))
                throw new UnauthorizedAccessException();

            using (await UserConcurrencyLock.LockAsync(userId, cancellationToken))
            {
                var task = await _context.Tasks
                    .FirstOrDefaultAsync(t => t.Id == request.Id && t.UserId == userId, cancellationToken);

                if (task == null)
                {
                    throw new TaskNotFoundException(request.Id);
                }

                var wasCompleted = task.IsCompleted;
                task.Title = request.Title;
                task.Description = request.Description;
                task.SubjectId = request.SubjectId;
                if (!string.IsNullOrWhiteSpace(request.Priority))
                    task.Priority = request.Priority.Trim();
                if (request.DueDate.HasValue)
                    task.DueDate = request.DueDate.Value.ToUniversalTime();
                if (!string.IsNullOrWhiteSpace(request.RecurrenceType))
                    task.RecurrenceType = request.RecurrenceType.Trim();
                task.RecurrenceDays = request.RecurrenceDays;
                task.RecurrenceEndDate = request.RecurrenceEndDate?.ToUniversalTime();

                if (request.IsCompleted.HasValue)
                {
                    task.IsCompleted = request.IsCompleted.Value;
                }

                if (!wasCompleted && task.IsCompleted && _gamificationService != null && _achievementService != null)
                {
                    await _gamificationService.AwardTaskXpAsync(userId, task, cancellationToken);
                    await _achievementService.EvaluateTaskAchievementsAsync(userId, cancellationToken);
                }

                try
                {
                    await _context.SaveChangesAsync(cancellationToken);
                }
                catch (DbUpdateException ex) when (_gamificationService != null && _achievementService != null &&
                                                   (_gamificationService.IsXpDuplicateCollision(ex) || _achievementService.IsAchievementDuplicateCollision(ex)))
                {
                    _gamificationService.HandleDuplicateCollision(userId, XpSourceTypes.Task, task.Id.ToString());
                    if (_context is DbContext dbContext)
                    {
                        var taskEntry = dbContext.ChangeTracker.Entries<DailyTask>().FirstOrDefault(e => e.Entity.Id == task.Id);
                        taskEntry?.Reload();
                    }
                }

                return new DailyTaskDto(
                    task.Id,
                    task.Title,
                    task.Description,
                    task.IsCompleted,
                    task.CreatedAt,
                    task.SubjectId,
                    task.Subject?.Name,
                    task.Priority,
                    task.DueDate,
                    task.RecurrenceType,
                    task.RecurrenceDays,
                    task.RecurrenceEndDate,
                    task.ClientTaskId);
            }
        }
    }
}
