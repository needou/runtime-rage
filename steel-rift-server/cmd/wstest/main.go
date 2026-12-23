package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"os"
	"time"

	"github.com/gorilla/websocket"
)

func login(phone string) string {
	body, _ := json.Marshal(map[string]string{"phone": phone, "code": "1"})
	resp, err := http.Post("http://127.0.0.1:8080/api/login", "application/json", bytes.NewReader(body))
	if err != nil {
		panic(err)
	}
	defer resp.Body.Close()
	raw, _ := io.ReadAll(resp.Body)
	var out map[string]any
	_ = json.Unmarshal(raw, &out)
	return out["token"].(string)
}

func dial(token string) *websocket.Conn {
	c, _, err := websocket.DefaultDialer.Dial("ws://127.0.0.1:8080/ws?token="+token, nil)
	if err != nil {
		panic(err)
	}
	return c
}

func send(c *websocket.Conn, v any) {
	_ = c.WriteJSON(v)
}

func waitType(c *websocket.Conn, want string, timeout time.Duration) map[string]any {
	_ = c.SetReadDeadline(time.Now().Add(timeout))
	for {
		var msg map[string]any
		if err := c.ReadJSON(&msg); err != nil {
			panic(err)
		}
		if msg["type"] == want {
			return msg
		}
	}
}

func main() {
	a := dial(login("13900000001"))
	b := dial(login("13900000002"))
	defer a.Close()
	defer b.Close()
	waitType(a, "hello", 2*time.Second)
	waitType(b, "hello", 2*time.Second)
	send(a, map[string]any{"type": "create_room"})
	joined := waitType(a, "joined", 2*time.Second)
	room := joined["room"].(map[string]any)
	roomID := room["id"].(string)
	send(b, map[string]any{"type": "join_room", "room_id": roomID})
	waitType(b, "room", 2*time.Second)
	send(b, map[string]any{"type": "set_team", "team": 1})
	waitType(b, "room", 2*time.Second)
	send(a, map[string]any{"type": "start_match"})
	startA := waitType(a, "game_start", 2*time.Second)
	startB := waitType(b, "game_start", 2*time.Second)
	units := startA["units"].([]any)
	if len(units) != 2 {
		fmt.Printf("want 2 units without auto AI, got %d\n", len(units))
		os.Exit(1)
	}
	if int(startA["team"].(float64)) != 0 || int(startB["team"].(float64)) != 1 {
		fmt.Println("team assignment mismatch")
		os.Exit(1)
	}
	fmt.Println("online room flow ok:", roomID, "units", len(units), "b_units", len(startB["units"].([]any)))
}
