using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace MOT.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddStudySessionModesAndOfflineSync : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<int>(
                name: "AccumulatedBreakSeconds",
                table: "StudySessions",
                type: "int",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<int>(
                name: "BreakDurationSeconds",
                table: "StudySessions",
                type: "int",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "ClientSessionId",
                table: "StudySessions",
                type: "varchar(64)",
                maxLength: 64,
                nullable: true)
                .Annotation("MySql:CharSet", "utf8mb4");

            migrationBuilder.AddColumn<bool>(
                name: "IsCancelled",
                table: "StudySessions",
                type: "tinyint(1)",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<int>(
                name: "PausedDurationSeconds",
                table: "StudySessions",
                type: "int",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<string>(
                name: "StudyMode",
                table: "StudySessions",
                type: "varchar(32)",
                maxLength: 32,
                nullable: false,
                defaultValue: "Normal")
                .Annotation("MySql:CharSet", "utf8mb4");

            migrationBuilder.AddColumn<int>(
                name: "TargetDurationSeconds",
                table: "StudySessions",
                type: "int",
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_StudySessions_UserId_ClientSessionId",
                table: "StudySessions",
                columns: new[] { "UserId", "ClientSessionId" },
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_StudySessions_UserId_ClientSessionId",
                table: "StudySessions");

            migrationBuilder.DropColumn(
                name: "AccumulatedBreakSeconds",
                table: "StudySessions");

            migrationBuilder.DropColumn(
                name: "BreakDurationSeconds",
                table: "StudySessions");

            migrationBuilder.DropColumn(
                name: "ClientSessionId",
                table: "StudySessions");

            migrationBuilder.DropColumn(
                name: "IsCancelled",
                table: "StudySessions");

            migrationBuilder.DropColumn(
                name: "PausedDurationSeconds",
                table: "StudySessions");

            migrationBuilder.DropColumn(
                name: "StudyMode",
                table: "StudySessions");

            migrationBuilder.DropColumn(
                name: "TargetDurationSeconds",
                table: "StudySessions");
        }
    }
}
