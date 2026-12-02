using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Cors;
using Microsoft.AspNetCore.Mvc;
using MOT.Application.Common.Exceptions;
using MOT.Application.Revisions;

namespace MOT.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize]
[EnableCors("AllowAll")]
public class RevisionsController : ControllerBase
{
    private readonly IMediator _mediator;

    public RevisionsController(IMediator mediator)
    {
        _mediator = mediator;
    }

    [HttpGet]
    public async Task<IActionResult> GetRevisions()
    {
        return Ok(await _mediator.Send(new GetRevisionsQuery()));
    }

    [HttpPost]
    public async Task<IActionResult> CreateRevision([FromBody] CreateRevisionCommand command)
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

    [HttpPut("{id}")]
    public async Task<IActionResult> UpdateRevision(Guid id, [FromBody] UpdateRevisionCommand command)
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

    [HttpPatch("{id}/toggle")]
    public async Task<IActionResult> ToggleRevision(Guid id)
    {
        try
        {
            return Ok(await _mediator.Send(new ToggleRevisionCommand { Id = id }));
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { error = ex.Message });
        }
    }

    [HttpDelete("{id}")]
    public async Task<IActionResult> DeleteRevision(Guid id)
    {
        try
        {
            await _mediator.Send(new DeleteRevisionCommand { Id = id });
            return NoContent();
        }
        catch (KeyNotFoundException ex)
        {
            return NotFound(new { error = ex.Message });
        }
    }
}
