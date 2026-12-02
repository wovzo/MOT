using FluentValidation;
using MOT.Application.Dashboard.Queries;
using MOT.Application.Users.Commands;

namespace MOT.Application.Validators;

public class GetDashboardSummaryQueryValidator : AbstractValidator<GetDashboardSummaryQuery>
{
    public GetDashboardSummaryQueryValidator()
    {
        RuleFor(x => x.TimeZoneOffsetMinutes)
            .InclusiveBetween(-720, 840)
            .When(x => x.TimeZoneOffsetMinutes.HasValue)
            .WithMessage("TimeZoneOffsetMinutes must be between -720 and 840.");
    }
}

public class SendPasswordResetOtpCommandValidator : AbstractValidator<SendPasswordResetOtpCommand>
{
    public SendPasswordResetOtpCommandValidator()
    {
        RuleFor(x => x.Email)
            .NotEmpty().WithMessage("Email is required.")
            .EmailAddress().WithMessage("A valid email address is required.");
    }
}

public class ResetPasswordWithOtpCommandValidator : AbstractValidator<ResetPasswordWithOtpCommand>
{
    public ResetPasswordWithOtpCommandValidator()
    {
        RuleFor(x => x.Email)
            .NotEmpty().WithMessage("Email is required.")
            .EmailAddress().WithMessage("A valid email address is required.");

        RuleFor(x => x.Otp)
            .NotEmpty().WithMessage("OTP is required.")
            .Length(6).WithMessage("OTP must be 6 digits.");

        RuleFor(x => x.NewPassword)
            .NotEmpty().WithMessage("New password is required.")
            .MinimumLength(6).WithMessage("Password must be at least 6 characters.");
    }
}
