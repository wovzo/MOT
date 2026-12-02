using System;
using System.Collections.Generic;
using System.Linq;

namespace MOT.Application.Tasks;

public static class RecurrenceCalculator
{
    public static DateTime? ComputeNextDueDate(
        DateTime currentDueUtc,
        string recurrenceType,
        string? recurrenceDays)
    {
        var type = (recurrenceType ?? "None").Trim();
        return type switch
        {
            "Daily" => currentDueUtc.AddDays(1),
            "Weekly" => currentDueUtc.AddDays(7),
            "Monthly" => currentDueUtc.AddMonths(1),
            "SelectedWeekdays" => ComputeNextSelectedWeekday(currentDueUtc, recurrenceDays),
            _ => null
        };
    }

    private static DateTime? ComputeNextSelectedWeekday(DateTime currentDueUtc, string? recurrenceDays)
    {
        if (string.IsNullOrWhiteSpace(recurrenceDays))
            return currentDueUtc.AddDays(7);

        var allowed = recurrenceDays
            .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
            .Select(s => int.TryParse(s, out var d) ? d : -1)
            .Where(d => d >= 1 && d <= 7)
            .ToHashSet();

        if (allowed.Count == 0)
            return currentDueUtc.AddDays(7);

        for (int offset = 1; offset <= 7; offset++)
        {
            var candidate = currentDueUtc.AddDays(offset);
            // Convert .NET DayOfWeek (Sun=0..Sat=6) to ISO (Mon=1..Sun=7)
            int isoDay = candidate.DayOfWeek == DayOfWeek.Sunday ? 7 : (int)candidate.DayOfWeek;
            if (allowed.Contains(isoDay))
                return candidate;
        }
        return currentDueUtc.AddDays(7);
    }
}
