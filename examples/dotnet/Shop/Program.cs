using Microsoft.EntityFrameworkCore;

var builder = WebApplication.CreateBuilder(args);
var connection = new Npgsql.NpgsqlConnectionStringBuilder(
    "Host=127.0.0.1;Port=55432;Database=shop_dotnet;Username=shop")
{
    Password = Environment.GetEnvironmentVariable("SHOP_DB_PASSWORD") ?? "shop_local",
};
builder.Services.AddDbContext<ShopDb>(options => options.UseNpgsql(connection.ConnectionString));
var app = builder.Build();

app.MapGet("/health", async (ShopDb db) =>
{
    var database = await db
        .Database.SqlQuery<string>($"SELECT current_database() AS \"Value\"")
        .SingleAsync();
    return new { database, label = Environment.GetEnvironmentVariable("SHOP_LABEL") ?? "local" };
});

app.MapMethods("/items/{id:int:min(1)}", ["POST", "PUT"], WriteItem);

static async Task<IResult> WriteItem(int id, Input input, HttpRequest request, ShopDb db)
{
    if (string.IsNullOrWhiteSpace(input.Name) || input.Quantity is null or < 0)
        return Results.UnprocessableEntity();

    var quantity = input.Quantity.Value;
    var label = Inventory.Stock(quantity);
    var name = input.Name.Trim();
    var create = HttpMethods.IsPost(request.Method);
    var count = create
        ? await db.Database.ExecuteSqlAsync(
            $"INSERT INTO inventory (id,name,quantity) VALUES ({id},{name},{quantity}) ON CONFLICT (id) DO NOTHING"
        )
        : await db.Database.ExecuteSqlAsync(
            $"INSERT INTO inventory (id,name,quantity) VALUES ({id},{name},{quantity}) ON CONFLICT (id) DO UPDATE SET name=excluded.name,quantity=excluded.quantity"
        );
    if (count == 0)
        return Results.Conflict();

    var item = new
    {
        id,
        name,
        quantity,
        stock = label,
    };
    return create ? Results.Created($"/items/{id}", item) : Results.Ok(item);
}

app.MapGet("/items/{id:int:min(1)}", async (int id, ShopDb db) =>
{
    var item = await db.Items.FindAsync(id);
    return item is null
        ? Results.NotFound()
        : Results.Ok(
            new
            {
                item.Id,
                item.Name,
                item.Quantity,
                stock = Inventory.Stock(item.Quantity),
            }
        );
});
app.MapDelete("/items/{id:int:min(1)}", async (int id, ShopDb db) =>
{
    await db.Items.Where(item => item.Id == id).ExecuteDeleteAsync();
    return Results.NoContent();
});

app.Run("http://127.0.0.1:5180");

public record Input(string? Name, int? Quantity);

public static class Inventory
{
    public static string Stock(int quantity) =>
        quantity switch
        {
            0 => "empty",
            < 5 => "low",
            _ => "ready",
        };
}

public class ShopDb(DbContextOptions<ShopDb> options) : DbContext(options)
{
    public DbSet<Item> Items => Set<Item>();

    protected override void OnModelCreating(ModelBuilder model)
    {
        var item = model.Entity<Item>().ToTable("inventory");
        item.Property(x => x.Id).HasColumnName("id").ValueGeneratedNever();
        item.Property(x => x.Name).HasColumnName("name");
        item.Property(x => x.Quantity).HasColumnName("quantity");
    }
}

public class Item
{
    public int Id { get; set; }
    public required string Name { get; set; }
    public int Quantity { get; set; }
}
