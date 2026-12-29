using Xunit;

public class InventoryTests
{
    [Fact]
    public void Low()
    {
        var quantity = 3;
        Assert.Equal("low", Inventory.Stock(quantity));
    }

    [Fact]
    public void Empty() => Assert.Equal("empty", Inventory.Stock(0));

    [Fact]
    public void Boundary()
    {
        Assert.Equal("low", Inventory.Stock(4));
        Assert.Equal("ready", Inventory.Stock(5));
    }
}
