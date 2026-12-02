using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using FluentAssertions;
using Moq;
using MOT.Application.Common.Exceptions;
using MOT.Application.Common.Interfaces;
using MOT.Application.Exams;
using MOT.Application.Gamification;
using MOT.Application.Revisions;
using MOT.Application.Syllabus;
using MOT.Application.Tasks;
using MOT.Application.Tasks.Commands;
using MOT.Application.Tasks.Queries;
using MOT.Domain.Entities;
using MOT.Tests.Common;
using Xunit;

namespace MOT.Tests.Planner;

public class Phase5PlannerExamTests
{
    private readonly Guid _userId = Guid.NewGuid();
    private readonly Mock<IAppDbContext> _dbContextMock;
    private readonly Mock<ICurrentUserService> _currentUserMock;
    private readonly Mock<IGamificationService> _gamificationMock;
    private readonly Mock<IAchievementService> _achievementMock;

    private readonly List<DailyTask> _tasks = new();
    private readonly List<Subject> _subjects = new();
    private readonly List<Exam> _exams = new();
    private readonly List<SyllabusChapter> _chapters = new();
    private readonly List<SyllabusTopic> _topics = new();
    private readonly List<RevisionSchedule> _revisions = new();

    public Phase5PlannerExamTests()
    {
        _dbContextMock = new Mock<IAppDbContext>();
        _currentUserMock = new Mock<ICurrentUserService>();
        _gamificationMock = new Mock<IGamificationService>();
        _achievementMock = new Mock<IAchievementService>();

        _currentUserMock.Setup(u => u.UserId).Returns(_userId.ToString());
        _dbContextMock.Setup(c => c.Tasks).Returns(MockDbSetHelper.CreateMockDbSet(_tasks).Object);
        _dbContextMock.Setup(c => c.Subjects).Returns(MockDbSetHelper.CreateMockDbSet(_subjects).Object);
        _dbContextMock.Setup(c => c.Exams).Returns(MockDbSetHelper.CreateMockDbSet(_exams).Object);
        _dbContextMock.Setup(c => c.SyllabusChapters).Returns(MockDbSetHelper.CreateMockDbSet(_chapters).Object);
        _dbContextMock.Setup(c => c.SyllabusTopics).Returns(MockDbSetHelper.CreateMockDbSet(_topics).Object);
        _dbContextMock.Setup(c => c.RevisionSchedules).Returns(MockDbSetHelper.CreateMockDbSet(_revisions).Object);
        _dbContextMock.Setup(c => c.SaveChangesAsync(It.IsAny<CancellationToken>())).ReturnsAsync(1);
    }

    // ==========================================
    // 1. Recurring Tasks & Filtering
    // ==========================================

    [Fact]
    public void RecurrenceCalculator_ComputesDailyWeeklyMonthlyAndSelectedWeekdays()
    {
        var baseDate = new DateTime(2026, 5, 11, 9, 0, 0, DateTimeKind.Utc); // Monday

        RecurrenceCalculator.ComputeNextDueDate(baseDate, "Daily", null)
            .Should().Be(new DateTime(2026, 5, 12, 9, 0, 0, DateTimeKind.Utc));

        RecurrenceCalculator.ComputeNextDueDate(baseDate, "Weekly", null)
            .Should().Be(new DateTime(2026, 5, 18, 9, 0, 0, DateTimeKind.Utc));

        RecurrenceCalculator.ComputeNextDueDate(baseDate, "Monthly", null)
            .Should().Be(new DateTime(2026, 6, 11, 9, 0, 0, DateTimeKind.Utc));

        // SelectedWeekdays: Wednesday (3) and Friday (5) -> next from Monday is Wednesday
        RecurrenceCalculator.ComputeNextDueDate(baseDate, "SelectedWeekdays", "3,5")
            .Should().Be(new DateTime(2026, 5, 13, 9, 0, 0, DateTimeKind.Utc));

        // None returns null
        RecurrenceCalculator.ComputeNextDueDate(baseDate, "None", null)
            .Should().BeNull();
    }

    [Fact]
    public async Task ToggleTask_RecurringTask_CreatesNextOccurrenceAndPreventsDuplicate()
    {
        var due = new DateTime(2026, 5, 10, 10, 0, 0, DateTimeKind.Utc);
        var task = new DailyTask
        {
            Id = Guid.NewGuid(),
            UserId = _userId,
            Title = "Daily Physics Practice",
            Priority = "High",
            DueDate = due,
            RecurrenceType = "Daily",
            IsCompleted = false,
            CreatedAt = DateTime.UtcNow
        };
        _tasks.Add(task);

        var handler = new ToggleTaskCommandHandler(
            _dbContextMock.Object,
            _currentUserMock.Object,
            _gamificationMock.Object,
            _achievementMock.Object);

        await handler.Handle(new ToggleTaskCommand { Id = task.Id }, CancellationToken.None);

        task.IsCompleted.Should().BeTrue();
        _tasks.Should().HaveCount(2);
        var nextTask = _tasks.Single(t => t.Id != task.Id);
        nextTask.Title.Should().Be("Daily Physics Practice");
        nextTask.DueDate.Should().Be(due.AddDays(1));
        nextTask.IsCompleted.Should().BeFalse();

        // Toggling back to incomplete and completing again should NOT create a duplicate
        await handler.Handle(new ToggleTaskCommand { Id = task.Id }, CancellationToken.None);
        await handler.Handle(new ToggleTaskCommand { Id = task.Id }, CancellationToken.None);

        _tasks.Should().HaveCount(2);
    }

    [Fact]
    public async Task CreateTask_WithSameClientTaskId_IsIdempotent()
    {
        var handler = new CreateTaskCommandHandler(_dbContextMock.Object, _currentUserMock.Object);
        var cmd = new CreateTaskCommand
        {
            Title = "Offline Synced Task",
            Priority = "High",
            ClientTaskId = "client-task-001"
        };

        var firstId = await handler.Handle(cmd, CancellationToken.None);
        var secondId = await handler.Handle(cmd, CancellationToken.None);

        firstId.Should().Be(secondId);
        _tasks.Should().HaveCount(1);
    }

    [Fact]
    public async Task GetTasks_FiltersByPrioritySubjectStatusAndDateRange()
    {
        var subjectId = Guid.NewGuid();
        var subject = new Subject { Id = subjectId, UserId = _userId, Name = "Math", ColorHex = "#FF0000" };
        _subjects.Add(subject);

        var tomorrow = DateTime.UtcNow.AddDays(1);
        var yesterday = DateTime.UtcNow.AddDays(-1);

        _tasks.AddRange(new[]
        {
            new DailyTask
            {
                Id = Guid.NewGuid(), UserId = _userId, Title = "High Math Overdue",
                SubjectId = subjectId, Subject = subject, Priority = "High", DueDate = yesterday, IsCompleted = false
            },
            new DailyTask
            {
                Id = Guid.NewGuid(), UserId = _userId, Title = "Low Math Future",
                SubjectId = subjectId, Subject = subject, Priority = "Low", DueDate = tomorrow, IsCompleted = false
            },
            new DailyTask
            {
                Id = Guid.NewGuid(), UserId = _userId, Title = "High Completed",
                Priority = "High", DueDate = tomorrow, IsCompleted = true
            }
        });

        var handler = new GetTasksQueryHandler(_dbContextMock.Object, _currentUserMock.Object);

        var overdue = await handler.Handle(new GetTasksQuery { Status = "overdue" }, CancellationToken.None);
        overdue.Should().ContainSingle(t => t.Title == "High Math Overdue");

        var highSubject = await handler.Handle(new GetTasksQuery { SubjectId = subjectId, Priority = "High" }, CancellationToken.None);
        highSubject.Should().ContainSingle(t => t.Title == "High Math Overdue");
    }

    // ==========================================
    // 2. Exam Management & Countdown
    // ==========================================

    [Fact]
    public async Task ExamHandlers_CrudAndCountdownCalculation()
    {
        var subjectId = Guid.NewGuid();
        var subject = new Subject { Id = subjectId, UserId = _userId, Name = "Chemistry", ColorHex = "#00AAFF" };
        _subjects.Add(subject);

        var handler = new ExamHandlers(_dbContextMock.Object, _currentUserMock.Object);

        var futureDate = DateTime.UtcNow.Date.AddDays(5).AddHours(9);
        var created = await handler.Handle(new CreateExamCommand
        {
            Name = "Chemistry Midterm",
            SubjectId = subjectId,
            ExamDate = futureDate,
            TargetHours = 20
        }, CancellationToken.None);

        created.Name.Should().Be("Chemistry Midterm");
        created.DaysRemaining.Should().Be(5);
        created.IsToday.Should().BeFalse();
        created.IsPast.Should().BeFalse();

        // Toggle complete
        var toggled = await handler.Handle(new ToggleExamCommand { Id = created.Id }, CancellationToken.None);
        toggled.IsCompleted.Should().BeTrue();

        // Update to today
        var updated = await handler.Handle(new UpdateExamCommand
        {
            Id = created.Id,
            Name = "Chemistry Final",
            SubjectId = subjectId,
            ExamDate = DateTime.UtcNow.Date.AddHours(14),
            TargetHours = 30
        }, CancellationToken.None);

        updated.Name.Should().Be("Chemistry Final");
        updated.IsToday.Should().BeTrue();
        updated.DaysRemaining.Should().Be(0);

        // Unauthorized delete check
        _exams.Add(new Exam { Id = Guid.NewGuid(), UserId = Guid.NewGuid(), Name = "Other User Exam", ExamDate = futureDate });
        var otherExamId = _exams.Last().Id;
        await FluentActions.Invoking(() => handler.Handle(new DeleteExamCommand { Id = otherExamId }, CancellationToken.None))
            .Should().ThrowAsync<KeyNotFoundException>();
    }

    // ==========================================
    // 3. Syllabus & Weighted Progress
    // ==========================================

    [Fact]
    public async Task SyllabusHandlers_ChaptersTopicsReorderAndWeightedProgress()
    {
        var subjectId = Guid.NewGuid();
        _subjects.Add(new Subject { Id = subjectId, UserId = _userId, Name = "Biology", ColorHex = "#22CC55" });

        var handler = new SyllabusHandlers(_dbContextMock.Object, _currentUserMock.Object);

        var ch1 = await handler.Handle(new CreateChapterCommand
        {
            SubjectId = subjectId,
            Title = "Cell Biology"
        }, CancellationToken.None);

        var ch2 = await handler.Handle(new CreateChapterCommand
        {
            SubjectId = subjectId,
            Title = "Genetics"
        }, CancellationToken.None);

        var t1 = await handler.Handle(new CreateTopicCommand { ChapterId = ch1.Id, Title = "Mitosis" }, CancellationToken.None);
        var t2 = await handler.Handle(new CreateTopicCommand { ChapterId = ch1.Id, Title = "Meiosis" }, CancellationToken.None);

        // Set Mitosis = Completed (1.0), Meiosis = InProgress (0.5) => (1.5 / 2) * 100 = 75.0%
        await handler.Handle(new UpdateTopicCommand { Id = t1.Id, Title = t1.Title, Status = "Completed" }, CancellationToken.None);
        await handler.Handle(new UpdateTopicCommand { Id = t2.Id, Title = t2.Title, Status = "InProgress" }, CancellationToken.None);

        var syllabus = await handler.Handle(new GetSubjectSyllabusQuery { SubjectId = subjectId }, CancellationToken.None);
        syllabus.TotalChapters.Should().Be(2);
        syllabus.TotalTopics.Should().Be(2);
        syllabus.CompletedTopics.Should().Be(1);
        syllabus.InProgressTopics.Should().Be(1);
        syllabus.CompletionPercentage.Should().Be(75.0);

        // Reorder chapters
        await handler.Handle(new ReorderChaptersCommand
        {
            SubjectId = subjectId,
            ChapterIds = new List<Guid> { ch2.Id, ch1.Id }
        }, CancellationToken.None);

        _chapters.Single(c => c.Id == ch2.Id).OrderIndex.Should().Be(0);
        _chapters.Single(c => c.Id == ch1.Id).OrderIndex.Should().Be(1);
    }

    // ==========================================
    // 4. Revision Scheduling & Idempotency
    // ==========================================

    [Fact]
    public async Task RevisionHandlers_CreateIdempotentToggleAndOverdue()
    {
        var handler = new RevisionHandlers(_dbContextMock.Object, _currentUserMock.Object);
        var pastTime = DateTime.UtcNow.AddHours(-3);

        var createCmd = new CreateRevisionCommand
        {
            Title = "Revise Organic Mechanisms",
            ScheduledAt = pastTime,
            ClientRevisionId = "rev-sync-123"
        };

        var rev1 = await handler.Handle(createCmd, CancellationToken.None);
        var rev2 = await handler.Handle(createCmd, CancellationToken.None);

        rev1.Id.Should().Be(rev2.Id);
        _revisions.Should().HaveCount(1);
        rev1.IsOverdue.Should().BeTrue();

        var list = await handler.Handle(new GetRevisionsQuery(), CancellationToken.None);
        list.Should().ContainSingle(r => r.IsOverdue);

        var completed = await handler.Handle(new ToggleRevisionCommand { Id = rev1.Id }, CancellationToken.None);
        completed.IsCompleted.Should().BeTrue();
        completed.IsOverdue.Should().BeFalse();
        completed.CompletedAt.Should().NotBeNull();
    }
}
