using System;
using System.Collections.Generic;

namespace MOT.Domain.Entities;

public class StudyGroup
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Name { get; set; } = string.Empty;
    public string? Description { get; set; }
    public string? SubjectCategory { get; set; }
    public string? AvatarUrl { get; set; }

    // Public, Private
    public string Visibility { get; set; } = "Public";

    // Open, ApprovalRequired (applies to Public groups; Private is InviteOnly)
    public string JoinPolicy { get; set; } = "Open";

    public int MaxMembers { get; set; } = 50;
    public Guid OwnerId { get; set; }
    public User? Owner { get; set; }

    public string ClassroomRoomCode { get; set; } = $"grp-{Guid.NewGuid().ToString("N")[..10]}";

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime? UpdatedAt { get; set; }

    public ICollection<StudyGroupMember> Members { get; set; } = new List<StudyGroupMember>();
}

public class StudyGroupMember
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid GroupId { get; set; }
    public StudyGroup? Group { get; set; }

    public Guid UserId { get; set; }
    public User? User { get; set; }

    // Owner, Admin, Member
    public string Role { get; set; } = "Member";

    // Active, Removed, Left, Banned
    public string Status { get; set; } = "Active";

    public DateTime JoinedAt { get; set; } = DateTime.UtcNow;
    public DateTime? UpdatedAt { get; set; }
}

public class GroupInvitation
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid GroupId { get; set; }
    public StudyGroup? Group { get; set; }

    public Guid InviterId { get; set; }
    public User? Inviter { get; set; }

    public Guid InviteeId { get; set; }
    public User? Invitee { get; set; }

    // Pending, Accepted, Rejected, Cancelled, Expired
    public string Status { get; set; } = "Pending";

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime? RespondedAt { get; set; }
    public DateTime? ExpiresAt { get; set; }
}

public class GroupJoinRequest
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid GroupId { get; set; }
    public StudyGroup? Group { get; set; }

    public Guid UserId { get; set; }
    public User? User { get; set; }

    public string? Message { get; set; }

    // Pending, Approved, Rejected, Cancelled
    public string Status { get; set; } = "Pending";

    public Guid? ReviewedByUserId { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime? ReviewedAt { get; set; }
}

public class GroupActivityEvent
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid GroupId { get; set; }
    public StudyGroup? Group { get; set; }

    public Guid? ActorUserId { get; set; }
    public User? ActorUser { get; set; }

    // GroupCreated, MemberJoined, MemberLeft, MemberRemoved, RoleChanged, OwnershipTransferred, SessionCompleted, GoalAchieved
    public string EventType { get; set; } = string.Empty;
    public string Summary { get; set; } = string.Empty;
    public string? MetadataJson { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
