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
public class StudyGroupsController : ControllerBase
{
    private readonly IMediator _mediator;
    private readonly ISocialPresenceTracker _presenceTracker;

    public StudyGroupsController(IMediator mediator, ISocialPresenceTracker presenceTracker)
    {
        _mediator = mediator;
        _presenceTracker = presenceTracker;
    }

    public record JoinGroupBody(string? Message);
    public record InviteMemberBody(Guid InviteeUserId);
    public record UpdateRoleBody(string Role);
    public record TransferOwnershipBody(Guid NewOwnerUserId);
    public record RecordGroupSessionBody(int DurationMinutes, string? SubjectName);

    [HttpGet("discover")]
    public async Task<IActionResult> Discover(
        [FromQuery] string? query,
        [FromQuery] string? subjectCategory,
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 20)
    {
        var result = await _mediator.Send(new DiscoverPublicGroupsQuery
        {
            Query = query,
            SubjectCategory = subjectCategory,
            Page = page,
            PageSize = pageSize
        });
        return Ok(result);
    }

    [HttpGet("my")]
    public async Task<IActionResult> GetMyGroups()
    {
        var result = await _mediator.Send(new GetMyStudyGroupsQuery());
        return Ok(result);
    }

    [HttpGet("{groupId}")]
    public async Task<IActionResult> GetDetails(Guid groupId)
    {
        var result = await _mediator.Send(new GetStudyGroupDetailsQuery { GroupId = groupId });
        return Ok(result);
    }

    [HttpPost]
    public async Task<IActionResult> Create([FromBody] CreateStudyGroupCommand command)
    {
        var result = await _mediator.Send(command);
        return CreatedAtAction(nameof(GetDetails), new { groupId = result.Id }, result);
    }

    [HttpPost("{groupId}/join")]
    public async Task<IActionResult> JoinPublicGroup(Guid groupId, [FromBody] JoinGroupBody? body)
    {
        var result = await _mediator.Send(new JoinPublicGroupCommand
        {
            GroupId = groupId,
            Message = body?.Message
        });
        return Ok(result);
    }

    // --- Phase 6C: Invitations, Join Requests & Member Management ---

    [HttpGet("invitations/me")]
    public async Task<IActionResult> GetMyInvitations()
        => Ok(await _mediator.Send(new GetMyGroupInvitationsQuery()));

    [HttpGet("{groupId}/invitations")]
    public async Task<IActionResult> GetGroupInvitations(Guid groupId)
        => Ok(await _mediator.Send(new GetGroupInvitationsQuery { GroupId = groupId }));

    [HttpPost("{groupId}/invitations")]
    public async Task<IActionResult> Invite(Guid groupId, [FromBody] InviteMemberBody body)
        => Ok(await _mediator.Send(new InviteToGroupCommand { GroupId = groupId, InviteeUserId = body.InviteeUserId }));

    [HttpPost("invitations/{invitationId}/accept")]
    public async Task<IActionResult> AcceptInvitation(Guid invitationId)
        => Ok(await _mediator.Send(new RespondGroupInvitationCommand { InvitationId = invitationId, Accept = true }));

    [HttpPost("invitations/{invitationId}/reject")]
    public async Task<IActionResult> RejectInvitation(Guid invitationId)
        => Ok(await _mediator.Send(new RespondGroupInvitationCommand { InvitationId = invitationId, Accept = false }));

    [HttpDelete("invitations/{invitationId}")]
    public async Task<IActionResult> CancelInvitation(Guid invitationId)
    {
        await _mediator.Send(new CancelGroupInvitationCommand { InvitationId = invitationId });
        return NoContent();
    }

    [HttpGet("{groupId}/join-requests")]
    public async Task<IActionResult> GetJoinRequests(Guid groupId)
        => Ok(await _mediator.Send(new GetGroupJoinRequestsQuery { GroupId = groupId }));

    [HttpPost("join-requests/{requestId}/approve")]
    public async Task<IActionResult> ApproveJoinRequest(Guid requestId)
        => Ok(await _mediator.Send(new RespondJoinRequestCommand { RequestId = requestId, Approve = true }));

    [HttpPost("join-requests/{requestId}/reject")]
    public async Task<IActionResult> RejectJoinRequest(Guid requestId)
        => Ok(await _mediator.Send(new RespondJoinRequestCommand { RequestId = requestId, Approve = false }));

    [HttpDelete("{groupId}/join-requests/me")]
    public async Task<IActionResult> CancelMyJoinRequest(Guid groupId)
    {
        await _mediator.Send(new CancelMyJoinRequestCommand { GroupId = groupId });
        return NoContent();
    }

    [HttpGet("{groupId}/members")]
    public async Task<IActionResult> GetMembers(Guid groupId, [FromQuery] string? search)
        => Ok(await _mediator.Send(new GetGroupMembersQuery { GroupId = groupId, Search = search }));

    [HttpPut("{groupId}/members/{targetUserId}/role")]
    public async Task<IActionResult> UpdateMemberRole(Guid groupId, Guid targetUserId, [FromBody] UpdateRoleBody body)
        => Ok(await _mediator.Send(new UpdateMemberRoleCommand { GroupId = groupId, TargetUserId = targetUserId, Role = body.Role }));

    [HttpDelete("{groupId}/members/{targetUserId}")]
    public async Task<IActionResult> RemoveMember(Guid groupId, Guid targetUserId)
    {
        await _mediator.Send(new RemoveGroupMemberCommand { GroupId = groupId, TargetUserId = targetUserId });
        return NoContent();
    }

    [HttpPost("{groupId}/leave")]
    public async Task<IActionResult> LeaveGroup(Guid groupId)
    {
        await _mediator.Send(new LeaveStudyGroupCommand { GroupId = groupId });
        return NoContent();
    }

    [HttpPost("{groupId}/transfer-ownership")]
    public async Task<IActionResult> TransferOwnership(Guid groupId, [FromBody] TransferOwnershipBody body)
    {
        await _mediator.Send(new TransferGroupOwnershipCommand { GroupId = groupId, NewOwnerUserId = body.NewOwnerUserId });
        return NoContent();
    }

    // --- Phase 6D: Presence & Group Activity ---

    [HttpGet("{groupId}/presence")]
    public async Task<IActionResult> GetGroupPresence(Guid groupId)
    {
        var members = await _mediator.Send(new GetGroupMembersQuery { GroupId = groupId });
        var presences = _presenceTracker.GetPresences(members.Select(m => m.UserId));
        return Ok(presences);
    }

    [HttpGet("{groupId}/activity")]
    public async Task<IActionResult> GetActivity(Guid groupId, [FromQuery] int page = 1, [FromQuery] int pageSize = 20)
        => Ok(await _mediator.Send(new GetGroupActivityQuery { GroupId = groupId, Page = page, PageSize = pageSize }));

    // --- Phase 6E: Group Study Room & Leaderboards ---

    [HttpGet("{groupId}/stats")]
    public async Task<IActionResult> GetStats(
        Guid groupId,
        [FromQuery] string period = "Weekly",
        [FromQuery] int? timeZoneOffsetMinutes = null)
        => Ok(await _mediator.Send(new GetGroupStudyStatsQuery
        {
            GroupId = groupId,
            Period = period,
            TimeZoneOffsetMinutes = timeZoneOffsetMinutes
        }));

    [HttpPost("{groupId}/study-room/join")]
    public async Task<IActionResult> JoinStudyRoom(Guid groupId)
        => Ok(await _mediator.Send(new JoinGroupStudyRoomCommand { GroupId = groupId }));

    [HttpPost("{groupId}/activity/session-completed")]
    public async Task<IActionResult> RecordSessionActivity(Guid groupId, [FromBody] RecordGroupSessionBody body)
    {
        await _mediator.Send(new RecordGroupSessionActivityCommand
        {
            GroupId = groupId,
            DurationMinutes = body.DurationMinutes,
            SubjectName = body.SubjectName
        });
        return NoContent();
    }
}
