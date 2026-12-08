package tavernrush

import (
	"strings"
	"testing"

	"gno.land/p/nt/avl/v0"
	"gno.land/p/nt/testutils/v0"
)

func reset() {
	scores = avl.NewTree()
	totalGames = 0
}

// NOTE: SetRealm must be called directly in the test function body, NOT
// inside a helper: the realm override is scoped to the calling frame, so
// a helper's SetRealm is undone when the helper returns (proven by probe:
// BestScoreOf then reads 0 for the helper-set user).
func TestSubmitScoreKeepsBest(cur realm, t *testing.T) {
	reset()
	alice := testutils.TestAddress("alice")
	testing.SetRealm(testing.NewUserRealm(alice))
	r := SubmitScore(cross(cur), 120, "Pip")
	if !strings.Contains(r, "first score") {
		t.Fatalf("first submit msg %q, want welcome", r)
	}
	SubmitScore(cross(cur), 80, "")
	if got := BestScoreOf(alice.String()); got != 120 {
		t.Fatalf("best after lower score: %d != 120", got)
	}
	// A higher score must report a new personal best (regression: the
	// message was checked after best had already been updated, so it
	// could never fire).
	if r := SubmitScore(cross(cur), 200, "Pip"); !strings.Contains(r, "new personal best") {
		t.Fatalf("higher score msg %q, want new personal best", r)
	}
	if got := BestScoreOf(alice.String()); got != 200 {
		t.Fatalf("best after higher score: %d != 200", got)
	}
	if TotalGames() != 3 {
		t.Fatalf("total games %d != 3", TotalGames())
	}
	if PlayerCount() != 1 {
		t.Fatalf("player count %d != 1", PlayerCount())
	}
}

// TestSubmitScoreRejectsBad checks the score and name validation.
func TestSubmitScoreRejectsBad(cur realm, t *testing.T) {
	reset()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	if r := SubmitScore(cross(cur), 0, "Pip"); !strings.Contains(r, "invalid score") {
		t.Fatalf("score 0 accepted: %q", r)
	}
	if r := SubmitScore(cross(cur), 100001, "Pip"); !strings.Contains(r, "invalid score") {
		t.Fatalf("score 100001 accepted: %q", r)
	}
	if r := SubmitScore(cross(cur), 50, "a-name-that-is-way-too-long-for-the-tavern"); !strings.Contains(r, "too long") {
		t.Fatalf("long name accepted: %q", r)
	}
	if r := SubmitScore(cross(cur), 50, "bad|name"); !strings.Contains(r, "must not contain") {
		t.Fatalf("pipe name accepted: %q", r)
	}
	if PlayerCount() != 0 {
		t.Fatalf("rejected submits created players: %d", PlayerCount())
	}
}

// TestSetName checks name set/clear without a score.
func TestSetName(cur realm, t *testing.T) {
	reset()
	alice := testutils.TestAddress("alice")
	testing.SetRealm(testing.NewUserRealm(alice))
	SetName(cross(cur), "GnomeKing")
	if got := BestScoreOf(alice.String()); got != 0 {
		t.Fatalf("best after SetName only: %d != 0", got)
	}
	if PlayerCount() != 1 {
		t.Fatalf("player count %d != 1", PlayerCount())
	}
}

// TestRender checks the leaderboard Markdown contains the player and score,
// and that a hostile name cannot break out of the table. Two players, so
// the board ordering (best first) is covered too.
func TestRender(cur realm, t *testing.T) {
	reset()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	// Hostile name: tries a markdown link injection, but stays under the
	// 24-char name cap (an earlier draft used a 30-char name, which the
	// realm rightly rejects — the submit then never happened).
	SubmitScore(cross(cur), 150, "Pip [x](y.co)")
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("bob")))
	SubmitScore(cross(cur), 90, "Sari")
	out := Render("")
	if !strings.Contains(out, "150") || !strings.Contains(out, "90") {
		t.Fatalf("render missing scores:\n%s", out)
	}
	if strings.Contains(out, "[x](y.co)") {
		t.Fatalf("render leaked raw markdown link:\n%s", out)
	}
	if !strings.Contains(out, "Players: 2") {
		t.Fatalf("render missing player count 2:\n%s", out)
	}
	if strings.Index(out, "150") > strings.Index(out, "90") {
		t.Fatalf("render not sorted best-first:\n%s", out)
	}
}

// TestLeaderboardJSON checks the qeval-friendly JSON view with two players.
func TestLeaderboardJSON(cur realm, t *testing.T) {
	reset()
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	SubmitScore(cross(cur), 150, "Pip")
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("bob")))
	SubmitScore(cross(cur), 90, "Sari")
	out := LeaderboardJSON()
	if !strings.Contains(out, `"name":"Pip"`) || !strings.Contains(out, `"best":150`) {
		t.Fatalf("leaderboard JSON missing Pip/150:\n%s", out)
	}
	if !strings.Contains(out, `"name":"Sari"`) || !strings.Contains(out, `"best":90`) {
		t.Fatalf("leaderboard JSON missing Sari/90:\n%s", out)
	}
	// Pip (150) must sort before Sari (90).
	if strings.Index(out, "Pip") > strings.Index(out, "Sari") {
		t.Fatalf("leaderboard JSON not sorted desc:\n%s", out)
	}
	if out[0] != '[' || out[len(out)-1] != ']' {
		t.Fatalf("leaderboard JSON not an array:\n%s", out)
	}
}

// TestRenderEmpty checks the empty-board message.
func TestRenderEmpty(t *testing.T) {
	reset()
	out := Render("")
	if !strings.Contains(out, "No scores yet") {
		t.Fatalf("empty render missing message:\n%s", out)
	}
}
