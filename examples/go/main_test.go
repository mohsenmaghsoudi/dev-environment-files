package main

import "testing"

func TestLow(t *testing.T) {
	quantity := 3
	if got := stock(quantity); got != "low" {
		t.Errorf("got %s, want low", got)
	}
}

func TestEmpty(t *testing.T) {
	if stock(0) != "empty" {
		t.Fatal("expected empty")
	}
}

func TestBoundary(t *testing.T) {
	if stock(4) != "low" || stock(5) != "ready" {
		t.Fatal("boundary is 5")
	}
}
