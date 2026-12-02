using System;
using System.Linq;
using System.Threading.Tasks;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using MOT.Api.Hubs;
using MOT.Application.Social;

namespace MOT.Api.Controllers;

[Authorize]
[ApiController]
[Route("api/[controller]")]
public class FriendsController : ControllerBase
{
    private readonly IMediator _mediator;
    private readonly ISocialPresenceTracker _presenceTracker;

    public FriendsController(IMediator mediator, ISocialPresenceTracker presenceTracker)
    {
        _mediator = mediator;
        _presenceTracker = presenceTracker;
    }

    public record SendFriendRequestBody(Guid TargetUserId);

    [HttpGet("discover")]
    public async Task<IActionResult> Discover(
        [FromQuery] string? query,
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 20)
    {
        var result = await _mediator.Send(new DiscoverUsersQuery
        {
            Query = query,
            Page = page,
            PageSize = pageSize
        });
        return Ok(result);
    }

    [HttpGet("users/{userId}")]
    public async Task<IActionResult> GetPublicProfile(Guid userId)
    {
        var result = await _mediator.Send(new GetPublicUserProfileQuery { TargetUserId = userId });
        return Ok(result);
    }

    [HttpGet]
    public async Task<IActionResult> GetFriends([FromQuery] string? search)
    {
        var result = await _mediator.Send(new GetFriendsQuery { Search = search });
        return Ok(result);
    }

    [HttpGet("requests/incoming")]
    public async Task<IActionResult> GetIncoming()
    {
        var result = await _mediator.Send(new GetIncomingFriendRequestsQuery());
        return Ok(result);
    }

    [HttpGet("requests/outgoing")]
    public async Task<IActionResult> GetOutgoing()
    {
        var result = await _mediator.Send(new GetOutgoingFriendRequestsQuery());
        return Ok(result);
    }

    [HttpPost("requests")]
    public async Task<IActionResult> SendRequest([FromBody] SendFriendRequestBody body)
    {
        var result = await _mediator.Send(new SendFriendRequestCommand { TargetUserId = body.TargetUserId });
        return Ok(result);
    }

    [HttpPost("requests/{friendshipId}/accept")]
    public async Task<IActionResult> Accept(Guid friendshipId)
    {
        var result = await _mediator.Send(new RespondFriendRequestCommand
        {
            FriendshipId = friendshipId,
            Accept = true
        });
        return Ok(result);
    }

    [HttpPost("requests/{friendshipId}/reject")]
    public async Task<IActionResult> Reject(Guid friendshipId)
    {
        var result = await _mediator.Send(new RespondFriendRequestCommand
        {
            FriendshipId = friendshipId,
            Accept = false
        });
        return Ok(result);
    }

    [HttpDelete("requests/{friendshipId}")]
    public async Task<IActionResult> Cancel(Guid friendshipId)
    {
        await _mediator.Send(new CancelFriendRequestCommand { FriendshipId = friendshipId });
        return NoContent();
    }

    [HttpDelete("{friendUserId}")]
    public async Task<IActionResult> RemoveFriend(Guid friendUserId)
    {
        await _mediator.Send(new RemoveFriendCommand { FriendUserId = friendUserId });
        return NoContent();
    }

    [HttpGet("blocked")]
    public async Task<IActionResult> GetBlocked()
    {
        var result = await _mediator.Send(new GetBlockedUsersQuery());
        return Ok(result);
    }

    [HttpPost("block/{targetUserId}")]
    public async Task<IActionResult> Block(Guid targetUserId)
    {
        await _mediator.Send(new BlockUserCommand { TargetUserId = targetUserId });
        return NoContent();
    }

    [HttpDelete("block/{targetUserId}")]
    public async Task<IActionResult> Unblock(Guid targetUserId)
    {
        await _mediator.Send(new UnblockUserCommand { TargetUserId = targetUserId });
        return NoContent();
    }

    [HttpGet("presence")]
    public async Task<IActionResult> GetFriendsPresence()
    {
        var friends = await _mediator.Send(new GetFriendsQuery());
        var presences = _presenceTracker.GetPresences(friends.Select(f => f.UserId));
        return Ok(presences);
    }
}
