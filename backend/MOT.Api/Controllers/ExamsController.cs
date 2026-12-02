using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Cors;
using Microsoft.AspNetCore.Mvc;
using MOT.Application.Common.Exceptions;
using MOT.Application.Exams;

namespace MOT.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize]
[EnableCors("AllowAll")]
public class ExamsController : ControllerBase
{
    private readonly IMediator _mediator;

    public ExamsController(IMediator mediator)
    {
        _mediator = mediator;
    }

    [HttpGet]
    public async Task<IActionResult> GetExams([FromQuery] int? timeZoneOffsetMinutes = null)
    {
        var exams = await _mediator.Send(new GetExamsQuery { TimeZoneOffsetMinutes = timeZoneOffsetMinutes });
        return Ok(exams);
    }

    [HttpPost]
    public async Task<IActionResult> CreateExam([FromBody] CreateExamCommand command)
    {
        try
        {
            var created = await _mediator.Send(command);
            return CreatedAtAction(nameof(GetExams), new { id = created.Id }, created);
        }
        catch (SubjectNotFoundException ex)
        {
            return NotFound(new { error = ex.Message });
        }
        catch (FluentValidation.ValidationException ex)
        {
            return BadRequest(new { error = ex.Errors.FirstOrDefault()?.ErrorMessage ?? "Validation failed." });
        }
    }

    [HttpPut("{id}")]
    public async Task<IActionResult> UpdateExam(Guid id, [FromBody] UpdateExamCommand command)
    {
        try
        {
            command.Id = id;
            var updated = await _mediator.Send(command);
            return Ok(updated);
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { error = ex.Message });
        }
        catch (SubjectNotFoundException ex)
        {
            return NotFound(new { error = ex.Message });
        }
        catch (FluentValidation.ValidationException ex)
        {
            return BadRequest(new { error = ex.Errors.FirstOrDefault()?.ErrorMessage ?? "Validation failed." });
        }
    }

    [HttpPatch("{id}/toggle")]
    public async Task<IActionResult> ToggleExam(Guid id, [FromQuery] int? timeZoneOffsetMinutes = null)
    {
        try
        {
            var updated = await _mediator.Send(new ToggleExamCommand { Id = id, TimeZoneOffsetMinutes = timeZoneOffsetMinutes });
            return Ok(updated);
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { error = ex.Message });
        }
    }

    [HttpDelete("{id}")]
    public async Task<IActionResult> DeleteExam(Guid id)
    {
        try
        {
            await _mediator.Send(new DeleteExamCommand { Id = id });
            return NoContent();
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { error = ex.Message });
        }
    }
}
