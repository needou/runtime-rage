package room

import "testing"

func TestStartKeepsEmptySlotsUnlessAISet(t *testing.T) {
	m := NewManager()
	r := m.Create("u-a", "13800000001")
	if _, err := m.Join(r.ID, "u-b", "13800000002"); err != nil {
		t.Fatal(err)
	}
	if _, err := m.SetAI("u-a", 1, 1, true, 2); err != nil {
		t.Fatal(err)
	}
	_, units, err := m.Start("u-a")
	if err != nil {
		t.Fatal(err)
	}
	if len(units) != 3 {
		t.Fatalf("want 2 players + 1 AI, got %d", len(units))
	}
	ai := 0
	for _, u := range units {
		if u.AI {
			ai++
		}
	}
	if ai != 1 {
		t.Fatalf("want 1 AI, got %d", ai)
	}
}

func TestDisconnectKeepsSeat(t *testing.T) {
	m := NewManager()
	r := m.Create("u-a", "13800000001")
	if _, err := m.Join(r.ID, "u-b", "13800000002"); err != nil {
		t.Fatal(err)
	}
	kept := m.MarkDisconnected("u-b")
	if kept == nil || kept.Members["u-b"] == nil {
		t.Fatal("disconnect should keep seat")
	}
	if kept.Members["u-b"].Connected {
		t.Fatal("member should be marked offline")
	}
	back := m.MarkConnected("u-b")
	if back.Members["u-b"] == nil || !back.Members["u-b"].Connected {
		t.Fatal("reconnect should restore seat")
	}
}
