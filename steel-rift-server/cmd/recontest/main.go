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
	token := login("13700000001")
	a := dial(token)
	waitType(a, "hello", 2*time.Second)
	_ = a.WriteJSON(map[string]any{"type": "create_room"})
	joined := waitType(a, "joined", 2*time.Second)
	roomID := joined["room"].(map[string]any)["id"].(string)
	_ = a.WriteJSON(map[string]any{"type": "start_match"})
	waitType(a, "game_start", 2*time.Second)
	_ = a.Close()
	time.Sleep(300 * time.Millisecond)
	b := dial(token)
	defer b.Close()
	waitType(b, "hello", 2*time.Second)
	resume := waitType(b, "game_resume", 2*time.Second)
	if resume["room_id"] != roomID {
		fmt.Println("resume room mismatch")
		os.Exit(1)
	}
	fmt.Println("reconnect resume ok:", roomID)
}
