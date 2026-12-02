using FluentValidation;

namespace MOT.Application.StudySessions;

public class EndStudySessionCommandValidator : AbstractValidator<EndStudySessionCommand>
{
    public EndStudySessionCommandValidator()
    {
        RuleFor(x => x.SessionId).NotEmpty().WithMessage("SessionId is required.");
        RuleFor(x => x.AccumulatedBreakSeconds)
            .GreaterThanOrEqualTo(0)
            .When(x => x.AccumulatedBreakSeconds.HasValue);
    }
}

public class CancelStudySessionCommandValidator : AbstractValidator<CancelStudySessionCommand>
{
    public CancelStudySessionCommandValidator()
    {
        RuleFor(x => x.SessionId).NotEmpty().WithMessage("SessionId is required.");
    }
}

public class SyncOfflineStudySessionCommandValidator : AbstractValidator<SyncOfflineStudySessionCommand>
{
    private static readonly string[] AllowedModes = { "Normal", "Pomodoro", "DeepFocus", "Exam" };

    public SyncOfflineStudySessionCommandValidator()
    {
        RuleFor(x => x.ClientSessionId)
            .NotEmpty().WithMessage("ClientSessionId is required.")
            .MaximumLength(64);
        RuleFor(x => x.Title)
            .NotEmpty().WithMessage("Title is required.")
            .MaximumLength(200);
        RuleFor(x => x.StudyMode)
            .Must(m => string.IsNullOrWhiteSpace(m) || AllowedModes.Contains(m))
            .WithMessage("StudyMode must be Normal, Pomodoro, DeepFocus, or Exam.");
        RuleFor(x => x.AccumulatedSeconds).GreaterThanOrEqualTo(0);
        RuleFor(x => x.AccumulatedBreakSeconds).GreaterThanOrEqualTo(0);
        RuleFor(x => x.PausedDurationSeconds).GreaterThanOrEqualTo(0);
    }
}
