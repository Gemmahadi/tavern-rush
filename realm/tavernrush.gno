// Package tavernrush is the on-chain scoreboard for Tavern Rush, the
// Gnome Tavern Hackathon game (Godot web game, track: gaming).
//
// Players finish a 60-second round in the web game and submit their score
// with SubmitScore. The realm keeps each address's BEST score (not a
// running total, so spamming low scores cannot climb the board), an
// optional display name, and a games-played counter. Render shows the
// top-10 leaderboard as Markdown on gnoweb.
//
// Deploy (Onyx testnet, chain-id onyx-1):
//
//	gnokey maketx addpkg -pkgpath "gno.land/r/g1m6ww6vghwrxp52pv2dpszfktvx9nhu2wxyenwk/tavernrush" \
//	  -pkgdir . -gas-fee 5000ugnot -gas-wanted 5000000 \
//	  -chainid onyx-1 -remote https://rpc.latest.testnets.gno.land:443 <keyname>
//
// Submit a score (from the game, or by hand):
//
//	gnokey maketx call -pkgpath "gno.land/r/g1m6ww6vghwrxp52pv2dpszfktvx9nhu2wxyenwk/tavernrush" \
//	  -func SubmitScore -args <score> -args "<display name>" \
//	  -gas-fee 2000ugnot -gas-wanted 2000000 \
//	  -chainid onyx-1 -remote https://rpc.latest.testnets.gno.land:443 <keyname>
//
// NOTE: the project name deliberately has no "Gno" prefix (hackathon rule).
package tavernrush

import (
	"strconv"
	"strings"

	"gno.land/p/nt/avl/v0"
	"gno.land/p/nt/markdown/sanitize/v0"
)

const (
	// maxScore is a sanity cap: a perfect 60s round (golden stein every
	// ~0.4s at x3 combo) cannot credibly pass ~20_000. Anything above the
	// cap is rejected as impossible / a bad client.
	maxScore = 100000
	// maxNameLen caps display names so Render stays small and readable.
	maxNameLen = 24
	// leaderboardSize is how many rows Render shows.
	leaderboardSize = 10
)

// player is one address's record. Stored behind an avl.Tree so iteration
// order is deterministic across nodes.
type player struct {
	name  string
	best  int
	games int
}

var (
	scores     = avl.NewTree() // bech32 address (string) -> *player
	totalGames int
)

// SubmitScore records a finished round for the caller. Only the caller's
// best score is kept; games is always incremented. Returns a short
// human-readable result. score must be 1..maxScore; name is optional and
// at most maxNameLen characters (empty keeps the previous name).
func SubmitScore(cur realm, score int, name string) string {
	if score <= 0 || score > maxScore {
		return "invalid score: must be between 1 and " + strconv.Itoa(maxScore)
	}
	name = strings.TrimSpace(name)
	if len(name) > maxNameLen {
		return "name too long: max " + strconv.Itoa(maxNameLen) + " characters"
	}
	if strings.Contains(name, "\n") || strings.Contains(name, "|") {
		return "name must not contain newlines or |"
	}
	caller := cur.Previous().Address()
	key := caller.String()
	totalGames++
	if v := scores.Get(key); v != nil {
		p := v.(*player)
		p.games++
		isNewBest := score > p.best
		if isNewBest {
			p.best = score
		}
		if name != "" {
			p.name = name
		}
		if isNewBest {
			return "new personal best!"
		}
		return "score saved (personal best unchanged)"
	}
	scores.Set(key, &player{name: name, best: score, games: 1})
	return "first score saved — welcome to the tavern!"
}

// SetName sets (or clears, with an empty string) the caller's display name
// without submitting a score.
func SetName(cur realm, name string) string {
	name = strings.TrimSpace(name)
	if len(name) > maxNameLen {
		return "name too long: max " + strconv.Itoa(maxNameLen) + " characters"
	}
	if strings.Contains(name, "\n") || strings.Contains(name, "|") {
		return "name must not contain newlines or |"
	}
	caller := cur.Previous().Address()
	key := caller.String()
	if v := scores.Get(key); v != nil {
		v.(*player).name = name
		return "name updated"
	}
	scores.Set(key, &player{name: name, best: 0, games: 0})
	return "name saved (no scores yet)"
}

// LeaderboardJSON returns the top-10 board as a JSON array of objects
// {"name":...,"addr":...,"best":...,"games":...} so the web game can read
// it with a vm/qeval query (no wallet needed). Names are escaped; the
// realm already rejects quotes, backslashes, newlines and | in names.
func LeaderboardJSON() string {
	rows := topEntries(leaderboardSize)
	var b strings.Builder
	b.WriteString("[")
	for i, r := range rows {
		if i > 0 {
			b.WriteString(",")
		}
		b.WriteString("{\"name\":")
		b.WriteString(strconv.Quote(jsonEscape(r.name)))
		b.WriteString(",\"addr\":")
		b.WriteString(strconv.Quote(r.addr))
		b.WriteString(",\"best\":")
		b.WriteString(strconv.Itoa(r.best))
		b.WriteString(",\"games\":")
		b.WriteString(strconv.Itoa(r.games))
		b.WriteString("}")
	}
	b.WriteString("]")
	return b.String()
}

// jsonEscape escapes backslash and double-quote for a JSON string value.
func jsonEscape(s string) string {
	s = strings.Replace(s, "\\", "\\\\", -1)
	s = strings.Replace(s, "\"", "\\\"", -1)
	return s
}

// BestScoreOf returns an address's best submitted score, or 0.
// addr is the bech32 address string (g1...).
func BestScoreOf(addr string) int {
	if v := scores.Get(addr); v != nil {
		return v.(*player).best
	}
	return 0
}

// PlayerCount returns how many distinct addresses have a record.
func PlayerCount() int {
	return scores.Size()
}

// TotalGames returns how many rounds have been submitted in total.
func TotalGames() int {
	return totalGames
}

// entry is one leaderboard row, used only for sorting + rendering.
type entry struct {
	addr  string
	name  string
	best  int
	games int
}

func topEntries(n int) []entry {
	var rows []entry
	scores.Iterate("", "", func(addr string, v any) bool {
		p := v.(*player)
		if p.best > 0 {
			rows = append(rows, entry{addr: addr, name: p.name, best: p.best, games: p.games})
		}
		return false
	})
	// Insertion sort, best score descending. Leaderboards here stay small.
	for i := 1; i < len(rows); i++ {
		j := i
		for j > 0 && rows[j-1].best < rows[j].best {
			rows[j-1], rows[j] = rows[j], rows[j-1]
			j--
		}
	}
	if len(rows) > n {
		rows = rows[:n]
	}
	return rows
}

func shortAddr(addr string) string {
	if len(addr) <= 14 {
		return addr
	}
	return addr[:10] + "…" + addr[len(addr)-4:]
}

// Render produces the gnoweb Markdown view: title, how to play, and the
// top-10 leaderboard. Player names are sanitized: Render input and stored
// names are attacker-controlled, so they never go into Markdown raw.
func Render(path string) string {
	var b strings.Builder
	b.WriteString("# 🍺 Tavern Rush — On-chain Leaderboard\n\n")
	b.WriteString("Pip the gnome is pouring! Catch ale mugs, dodge the sour brew, ")
	b.WriteString("and put your best 60-second score on the board.\n\n")
	b.WriteString("Play the game, then submit your score:\n\n")
	b.WriteString("```\n")
	b.WriteString("gnokey maketx call -pkgpath \"gno.land/r/g1m6ww6vghwrxp52pv2dpszfktvx9nhu2wxyenwk/tavernrush\" \\\n")
	b.WriteString("  -func SubmitScore -args <score> -args \"<name>\" \\\n")
	b.WriteString("  -gas-fee 2000ugnot -gas-wanted 2000000 \\\n")
	b.WriteString("  -chainid onyx-1 -remote https://rpc.latest.testnets.gno.land:443 <keyname>\n")
	b.WriteString("```\n\n")
	b.WriteString("## Leaderboard\n\n")
	rows := topEntries(leaderboardSize)
	if len(rows) == 0 {
		b.WriteString("No scores yet — be the first to pour!\n\n")
	} else {
		b.WriteString("| # | Player | Best | Games |\n|---|---|---|---|\n")
		for i, r := range rows {
			name := sanitize.InlineText(r.name)
			if name == "" {
				name = shortAddr(r.addr)
			} else {
				name = name + " (" + shortAddr(r.addr) + ")"
			}
			b.WriteString("| " + strconv.Itoa(i+1) + " | " + name + " | " +
				strconv.Itoa(r.best) + " | " + strconv.Itoa(r.games) + " |\n")
		}
		b.WriteString("\n")
	}
	b.WriteString("Players: " + strconv.Itoa(scores.Size()) +
		"  •  Rounds played: " + strconv.Itoa(totalGames) + "\n")
	return b.String()
}
