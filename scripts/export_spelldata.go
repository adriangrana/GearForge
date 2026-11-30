// Run from the pinned WoWSims Forever source checkout (see docs/GAME_DATA.md).
// Data extraction only: no game combat simulation or universal coverage claim.
package main

import (
    "encoding/json"
    "fmt"
    "os"
    "github.com/wowsims/forever/sim/core/spelldata"
)

type LevelAmount struct {
    Level int32 `json:"level"`
    Mean float64 `json:"mean"`
    Min float64 `json:"min"`
    Max float64 `json:"max"`
}
type Effect struct {
    Raw spelldata.Effect `json:"raw"`
    Amounts []LevelAmount `json:"amounts,omitempty"`
}
type Row struct {
    Spell *spelldata.Spell `json:"spell"`
    Effects []Effect `json:"effects"`
}
func main() {
    rows := make([]Row, 0)
    for _, spell := range spelldata.All() {
        row := Row{Spell: spell, Effects: make([]Effect, 0, len(spell.Effects))}
        for _, effect := range spell.Effects {
            e := Effect{Raw: effect}
            if effect.StatesADamageAmount() {
                for level := int32(1); level <= 60; level++ {
                    e.Amounts = append(e.Amounts, LevelAmount{level, effect.AverageAt(level), effect.MinAt(level), effect.MaxAt(level)})
                }
            }
            row.Effects = append(row.Effects, e)
        }
        rows = append(rows, row)
    }
    if len(rows) == 0 { fmt.Fprintln(os.Stderr, "empty upstream spell store"); os.Exit(1) }
    if err := json.NewEncoder(os.Stdout).Encode(rows); err != nil {
        fmt.Fprintln(os.Stderr, err); os.Exit(1)
    }
}
