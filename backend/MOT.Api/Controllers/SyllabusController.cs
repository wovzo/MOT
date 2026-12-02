using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Cors;
using Microsoft.AspNetCore.Mvc;
using MOT.Application.Common.Exceptions;
using MOT.Application.Syllabus;

namespace MOT.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize]
[EnableCors("AllowAll")]
public class SyllabusController : ControllerBase
{
    private readonly IMediator _mediator;

    public SyllabusController(IMediator mediator)
    {
        _mediator = mediator;
    }

    [HttpGet("subject/{subjectId}")]
    public async Task<IActionResult> GetSubjectSyllabus(Guid subjectId)
    {
        try
        {
            return Ok(await _mediator.Send(new GetSubjectSyllabusQuery { SubjectId = subjectId }));
        }
        catch (SubjectNotFoundException ex)
        {
            return NotFound(new { error = ex.Message });
        }
    }

    [HttpPost("chapters")]
    public async Task<IActionResult> CreateChapter([FromBody] CreateChapterCommand command)
    {
        try
        {
            return Ok(await _mediator.Send(command));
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

    [HttpPut("chapters/{id}")]
    public async Task<IActionResult> UpdateChapter(Guid id, [FromBody] UpdateChapterCommand command)
    {
        try
        {
            command.Id = id;
            return Ok(await _mediator.Send(command));
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { error = ex.Message });
        }
    }

    [HttpDelete("chapters/{id}")]
    public async Task<IActionResult> DeleteChapter(Guid id)
    {
        try
        {
            await _mediator.Send(new DeleteChapterCommand { Id = id });
            return NoContent();
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { error = ex.Message });
        }
    }

    [HttpPost("chapters/reorder")]
    public async Task<IActionResult> ReorderChapters([FromBody] ReorderChaptersCommand command)
    {
        await _mediator.Send(command);
        return Ok();
    }

    [HttpPost("topics")]
    public async Task<IActionResult> CreateTopic([FromBody] CreateTopicCommand command)
    {
        try
        {
            return Ok(await _mediator.Send(command));
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { error = ex.Message });
        }
        catch (FluentValidation.ValidationException ex)
        {
            return BadRequest(new { error = ex.Errors.FirstOrDefault()?.ErrorMessage ?? "Validation failed." });
        }
    }

    [HttpPut("topics/{id}")]
    public async Task<IActionResult> UpdateTopic(Guid id, [FromBody] UpdateTopicCommand command)
    {
        try
        {
            command.Id = id;
            return Ok(await _mediator.Send(command));
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { error = ex.Message });
        }
        catch (FluentValidation.ValidationException ex)
        {
            return BadRequest(new { error = ex.Errors.FirstOrDefault()?.ErrorMessage ?? "Validation failed." });
        }
    }

    [HttpDelete("topics/{id}")]
    public async Task<IActionResult> DeleteTopic(Guid id)
    {
        try
        {
            await _mediator.Send(new DeleteTopicCommand { Id = id });
            return NoContent();
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { error = ex.Message });
        }
    }
}
