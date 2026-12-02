// Build inside the pinned RevoTale checkout to use its offline image pipeline.
package main

import (
    "log"
    "os"
    "github.com/RevoTale/2d-game-sprites-ai-gen/internal/imageio"
)

func main() {
    if len(os.Args) < 3 { log.Fatal("usage: sheet output.png frame...") }
    if err := imageio.AssembleHorizontalSheet(os.Args[2:], os.Args[1]); err != nil { log.Fatal(err) }
}
