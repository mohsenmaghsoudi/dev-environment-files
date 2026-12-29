package main

import (
	"fmt"
	"os"
)

func main() {
	fmt.Println("api", os.Getenv("SHOP_LABEL"))
}
