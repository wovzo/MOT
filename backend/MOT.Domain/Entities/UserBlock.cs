using System;

namespace MOT.Domain.Entities;

public class UserBlock
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BlockerId { get; set; }
    public User? Blocker { get; set; }

    public Guid BlockedUserId { get; set; }
    public User? BlockedUser { get; set; }

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
