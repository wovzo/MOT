using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Cors;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using MOT.Application.Common.Exceptions;
using MOT.Application.StudySessions;
using System;
using System.Linq;
using System.Threading.Tasks;

namespace MOT.Api.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    [Authorize]
    [EnableCors("AllowAll")]
    public class StudySessionsController : ControllerBase
    {
        private readonly IMediator _mediator;
        private readonly ILogger<StudySessionsController> _logger;

        public StudySessionsController(IMediator mediator, ILogger<StudySessionsController> logger)
        {
            _mediator = mediator;
            _logger = logger;
        }

        [HttpGet]
        public async Task<IActionResult> GetStudySessions()
        {
            try
            {
                var sessions = await _mediator.Send(new GetStudySessionsQuery());
                return Ok(sessions);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "An unexpected error occurred while retrieving study sessions.");
                return StatusCode(500, new { Error = "An unexpected error occurred while retrieving study sessions." });
            }
        }

        [HttpGet("active")]
        public async Task<IActionResult> GetActiveStudySession()
        {
            try
            {
                var session = await _mediator.Send(new GetActiveStudySessionQuery());
                if (session == null)
                {
                    return NoContent();
                }
                return Ok(session);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "An unexpected error occurred while retrieving active study session.");
                return StatusCode(500, new { Error = "An unexpected error occurred while retrieving active study session." });
            }
        }

        [HttpPost("start")]
        public async Task<IActionResult> StartSession([FromBody] StartStudySessionCommand command)
        {
            try
            {
                var session = await _mediator.Send(command);
                return Ok(session);
            }
            catch (ActiveStudySessionAlreadyExistsException ex)
            {
                return Conflict(new { Error = ex.Message });
            }
            catch (DbUpdateException ex) when (IsActiveSessionUniqueConstraintViolation(ex))
            {
                return Conflict(new { Error = "You already have an active study session." });
            }
            catch (FluentValidation.ValidationException ex)
            {
                var errors = ex.Errors.Select(e => e.ErrorMessage).ToList();
                return BadRequest(new { Error = errors.FirstOrDefault() ?? "Validation failed.", Errors = errors });
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "An unexpected error occurred while starting study session.");
                return StatusCode(500, new { Error = "An unexpected error occurred while starting study session." });
            }
        }

        private static bool IsActiveSessionUniqueConstraintViolation(DbUpdateException ex)
        {
            var message = ex.InnerException?.Message ?? ex.Message;
            return message.Contains("ActiveUserId", StringComparison.OrdinalIgnoreCase) ||
                   message.Contains("IX_StudySessions_ActiveUserId", StringComparison.OrdinalIgnoreCase) ||
                   message.Contains("1062");
        }

        [HttpPost("{id}/pause")]
        public async Task<IActionResult> PauseSession(Guid id)
        {
            try
            {
                var session = await _mediator.Send(new PauseStudySessionCommand { SessionId = id });
                return Ok(session);
            }
            catch (StudySessionNotFoundException ex)
            {
                return NotFound(new { Error = ex.Message });
            }
            catch (InvalidStudySessionStateException ex)
            {
                return BadRequest(new { Error = ex.Message });
            }
            catch (FluentValidation.ValidationException ex)
            {
                var errors = ex.Errors.Select(e => e.ErrorMessage).ToList();
                return BadRequest(new { Error = errors.FirstOrDefault() ?? "Validation failed.", Errors = errors });
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "An unexpected error occurred while pausing study session {SessionId}.", id);
                return StatusCode(500, new { Error = "An unexpected error occurred while pausing study session." });
            }
        }

        [HttpPost("{id}/resume")]
        public async Task<IActionResult> ResumeSession(Guid id)
        {
            try
            {
                var session = await _mediator.Send(new ResumeStudySessionCommand { SessionId = id });
                return Ok(session);
            }
            catch (StudySessionNotFoundException ex)
            {
                return NotFound(new { Error = ex.Message });
            }
            catch (InvalidStudySessionStateException ex)
            {
                return BadRequest(new { Error = ex.Message });
            }
            catch (FluentValidation.ValidationException ex)
            {
                var errors = ex.Errors.Select(e => e.ErrorMessage).ToList();
                return BadRequest(new { Error = errors.FirstOrDefault() ?? "Validation failed.", Errors = errors });
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "An unexpected error occurred while resuming study session {SessionId}.", id);
                return StatusCode(500, new { Error = "An unexpected error occurred while resuming study session." });
            }
        }

        [HttpPost("{id}/end")]
        public async Task<IActionResult> EndSession(Guid id, [FromBody] EndSessionRequest? request = null)
        {
            try
            {
                var session = await _mediator.Send(new EndStudySessionCommand
                {
                    SessionId = id,
                    AccumulatedBreakSeconds = request?.AccumulatedBreakSeconds,
                    WasCameraEnabled = request?.WasCameraEnabled,
                    CameraEnabledSeconds = request?.CameraEnabledSeconds
                });
                return Ok(session);
            }
            catch (StudySessionNotFoundException ex)
            {
                return NotFound(new { Error = ex.Message });
            }
            catch (InvalidStudySessionStateException ex)
            {
                return BadRequest(new { Error = ex.Message });
            }
            catch (FluentValidation.ValidationException ex)
            {
                var errors = ex.Errors.Select(e => e.ErrorMessage).ToList();
                return BadRequest(new { Error = errors.FirstOrDefault() ?? "Validation failed.", Errors = errors });
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "An unexpected error occurred while ending study session {SessionId}.", id);
                return StatusCode(500, new { Error = "An unexpected error occurred while ending study session." });
            }
        }

        [HttpPost("{id}/cancel")]
        public async Task<IActionResult> CancelSession(Guid id)
        {
            try
            {
                var session = await _mediator.Send(new CancelStudySessionCommand { SessionId = id });
                return Ok(session);
            }
            catch (StudySessionNotFoundException ex)
            {
                return NotFound(new { Error = ex.Message });
            }
            catch (InvalidStudySessionStateException ex)
            {
                return BadRequest(new { Error = ex.Message });
            }
            catch (FluentValidation.ValidationException ex)
            {
                var errors = ex.Errors.Select(e => e.ErrorMessage).ToList();
                return BadRequest(new { Error = errors.FirstOrDefault() ?? "Validation failed.", Errors = errors });
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "An unexpected error occurred while cancelling study session {SessionId}.", id);
                return StatusCode(500, new { Error = "An unexpected error occurred while cancelling study session." });
            }
        }

        [HttpPost("sync")]
        public async Task<IActionResult> SyncOfflineSession([FromBody] SyncOfflineStudySessionCommand command)
        {
            try
            {
                var session = await _mediator.Send(command);
                return Ok(session);
            }
            catch (ActiveStudySessionAlreadyExistsException ex)
            {
                return Conflict(new { Error = ex.Message });
            }
            catch (SubjectNotFoundException ex)
            {
                return NotFound(new { Error = ex.Message });
            }
            catch (FluentValidation.ValidationException ex)
            {
                var errors = ex.Errors.Select(e => e.ErrorMessage).ToList();
                return BadRequest(new { Error = errors.FirstOrDefault() ?? "Validation failed.", Errors = errors });
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "An unexpected error occurred while syncing offline study session.");
                return StatusCode(500, new { Error = "An unexpected error occurred while syncing offline study session." });
            }
        }

        [HttpGet("subject-totals")]
        public async Task<IActionResult> GetSubjectTotals([FromQuery] int? timeZoneOffsetMinutes = null)
        {
            try
            {
                var totals = await _mediator.Send(new GetSubjectStudyTotalsQuery
                {
                    TimeZoneOffsetMinutes = timeZoneOffsetMinutes
                });
                return Ok(totals);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "An unexpected error occurred while retrieving subject study totals.");
                return StatusCode(500, new { Error = "An unexpected error occurred while retrieving subject study totals." });
            }
        }
    }

    public class EndSessionRequest
    {
        public int? AccumulatedBreakSeconds { get; set; }
        public bool? WasCameraEnabled { get; set; }
        public int? CameraEnabledSeconds { get; set; }
    }
}
