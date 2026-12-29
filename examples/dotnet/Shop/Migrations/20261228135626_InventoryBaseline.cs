using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Shop.Migrations
{
    /// <inheritdoc />
    public partial class InventoryBaseline : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("""
                CREATE TABLE IF NOT EXISTS inventory (
                    id integer PRIMARY KEY CHECK (id > 0),
                    name text NOT NULL CHECK (btrim(name) <> ''),
                    quantity integer NOT NULL CHECK (quantity >= 0)
                )
                """);
        }

        protected override void Down(MigrationBuilder migrationBuilder) =>
            throw new NotSupportedException("The initial schema belongs to the lab container.");
    }
}
