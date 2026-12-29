from store import stock


class TestStock:
    def test_low(self):
        quantity = 3
        assert stock(quantity) == "low"

    def test_empty(self):
        assert stock(0) == "empty"

    def test_boundary(self):
        assert stock(4) == "low"
        assert stock(5) == "ready"
