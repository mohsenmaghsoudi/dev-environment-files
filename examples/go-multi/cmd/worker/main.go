package main

import (
	"fmt"
	"os"
)

func main() {
	fmt.Println("worker", os.Getenv("SHOP_LABEL"))
}
