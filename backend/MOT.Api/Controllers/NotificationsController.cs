using System;
using System.Threading.Tasks;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using MOT.Application.Notifications;

namespace MOT.Api.Controllers;

[Authorize]
[ApiController]
[Route("api/[controller]")]
public class NotificationsController : ControllerBase
{
    private readonly IMediator _mediator;

    public NotificationsController(IMediator mediator)
    {
        _mediator = mediator;
    }

    [HttpGet]
    public async Task<IActionResult> GetNotifications(
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 20,
        [FromQuery] bool unreadOnly = false)
        => Ok(await _mediator.Send(new GetNotificationsQuery
        {
            Page = page,
            PageSize = pageSize,
            UnreadOnly = unreadOnly
        }));

    [HttpGet("unread-count")]
    public async Task<IActionResult> GetUnreadCount()
    {
        var count = await _mediator.Send(new GetUnreadNotificationCountQuery());
        return Ok(new { unreadCount = count });
    }

    [HttpPost("{id}/read")]
    public async Task<IActionResult> MarkRead(Guid id)
        => Ok(await _mediator.Send(new MarkNotificationReadCommand { NotificationId = id }));

    [HttpPost("read-all")]
    public async Task<IActionResult> MarkAllRead()
    {
        var updated = await _mediator.Send(new MarkAllNotificationsReadCommand());
        return Ok(new { markedCount = updated });
    }

    [HttpDelete("{id}")]
    public async Task<IActionResult> Delete(Guid id)
    {
        await _mediator.Send(new DeleteNotificationCommand { NotificationId = id });
        return NoContent();
    }

    [HttpDelete]
    public async Task<IActionResult> DeleteAll()
    {
        await _mediator.Send(new DeleteAllNotificationsCommand());
        return NoContent();
    }

    [HttpGet("preferences")]
    public async Task<IActionResult> GetPreferences()
        => Ok(await _mediator.Send(new GetNotificationPreferencesQuery()));

    [HttpPut("preferences")]
    public async Task<IActionResult> UpdatePreferences([FromBody] UpdateNotificationPreferencesCommand command)
        => Ok(await _mediator.Send(command));
}
