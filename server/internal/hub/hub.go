package hub

import (
	"encoding/json"
	"log"
	"net/http"
	"sync"
	"time"

	"github.com/gorilla/websocket"

	"steel-rift-server/internal/auth"
	"steel-rift-server/internal/protocol"
	"steel-rift-server/internal/room"
)

var upgrader = websocket.Upgrader{
	CheckOrigin: func(r *http.Request) bool { return true },
}

type client struct {
	user *auth.User
	conn *websocket.Conn
	send chan []byte
}

type Hub struct {
	auth  *auth.Store
	rooms *room.Manager

	mu      sync.Mutex
	clients map[string]*client
	worlds  map[string]map[string]map[string]any
}

func New(a *auth.Store, rooms *room.Manager) *Hub {
	h := &Hub{
		auth:    a,
		rooms:   rooms,
		clients: map[string]*client{},
		worlds:  map[string]map[string]map[string]any{},
	}
	go h.snapshotLoop()
	return h
}

func (h *Hub) ServeWS(w http.ResponseWriter, r *http.Request) {
	token := r.URL.Query().Get("token")
	user := h.auth.UserByToken(token)
	if user == nil {
		http.Error(w, "unauthorized", http.StatusUnauthorized)
		return
	}
	conn, err := upgrader.Upgrade(w, r, nil)
	if err != nil {
		return
	}
	c := &client{user: user, conn: conn, send: make(chan []byte, 32)}
	h.mu.Lock()
	if old := h.clients[user.ID]; old != nil {
		close(old.send)
		_ = old.conn.Close()
	}
	h.clients[user.ID] = c
	h.mu.Unlock()

	go h.writeLoop(c)
	h.sendJSON(c, map[string]any{"type": "hello", "user_id": user.ID, "phone": user.Phone})
	if r := h.rooms.MarkConnected(user.ID); r != nil {
		h.sendResume(c, r)
		h.broadcastRoom(r.ID)
		if r.State == "playing" {
			h.broadcastHost(r)
		}
	}
	h.readLoop(c)
}

func (h *Hub) readLoop(c *client) {
	defer h.drop(c)
	for {
		_, data, err := c.conn.ReadMessage()
		if err != nil {
			return
		}
		var msg map[string]any
		if err := json.Unmarshal(data, &msg); err != nil {
			continue
		}
		h.handle(c, msg)
	}
}

func (h *Hub) writeLoop(c *client) {
	for payload := range c.send {
		if err := c.conn.WriteMessage(websocket.TextMessage, payload); err != nil {
			return
		}
	}
}

func (h *Hub) drop(c *client) {
	h.mu.Lock()
	replaced := h.clients[c.user.ID] != c
	if !replaced {
		delete(h.clients, c.user.ID)
	}
	h.mu.Unlock()
	_ = c.conn.Close()
	if replaced {
		return
	}
	if r := h.rooms.MarkDisconnected(c.user.ID); r != nil {
		h.broadcastRoom(r.ID)
		h.broadcastRooms()
		if r.State == "playing" {
			h.broadcastHost(r)
		}
	}
}

func (h *Hub) handle(c *client, msg map[string]any) {
	typ, _ := msg["type"].(string)
	switch typ {
	case "list_rooms":
		h.sendJSON(c, map[string]any{"type": "rooms", "rooms": h.rooms.List()})
	case "create_room":
		h.rooms.Leave(c.user.ID)
		r := h.rooms.Create(c.user.ID, c.user.Phone)
		h.sendJSON(c, map[string]any{"type": "joined", "room": rView(h, r.ID)})
		h.broadcastRooms()
	case "join_room":
		roomID, _ := msg["room_id"].(string)
		h.rooms.Leave(c.user.ID)
		r, err := h.rooms.Join(roomID, c.user.ID, c.user.Phone)
		if err != nil {
			h.sendJSON(c, map[string]any{"type": "error", "error": err.Error()})
			return
		}
		h.broadcastRoom(r.ID)
		h.broadcastRooms()
	case "leave_room":
		if r := h.rooms.Leave(c.user.ID); r != nil {
			h.broadcastRoom(r.ID)
		}
		h.sendJSON(c, map[string]any{"type": "left"})
		h.broadcastRooms()
	case "set_role":
		role := intFrom(msg["role"])
		if r := h.rooms.SetRole(c.user.ID, role); r != nil {
			h.broadcastRoom(r.ID)
		}
	case "set_team":
		team := intFrom(msg["team"])
		r, err := h.rooms.SetTeam(c.user.ID, team)
		if err != nil {
			h.sendJSON(c, map[string]any{"type": "error", "error": err.Error()})
			return
		}
		h.broadcastRoom(r.ID)
	case "set_ai":
		r, err := h.rooms.SetAI(c.user.ID, intFrom(msg["team"]), intFrom(msg["slot"]), boolFrom(msg["ai"]), intFrom(msg["role"]))
		if err != nil {
			h.sendJSON(c, map[string]any{"type": "error", "error": err.Error()})
			return
		}
		h.broadcastRoom(r.ID)
	case "start_match":
		r, units, err := h.rooms.Start(c.user.ID)
		if err != nil {
			h.sendJSON(c, map[string]any{"type": "error", "error": err.Error()})
			return
		}
		h.mu.Lock()
		h.worlds[r.ID] = map[string]map[string]any{}
		h.mu.Unlock()
		for _, mem := range r.Members {
			payload := map[string]any{
				"type":    "game_start",
				"room_id": r.ID,
				"seed":    777,
				"host_id": r.HostID,
				"you":     mem.UserID,
				"team":    mem.Team,
				"units":   units,
			}
			h.sendTo(mem.UserID, payload)
		}
		h.broadcastRooms()
	case "sync":
		h.mergeSync(c, msg)
	case "event":
		h.relayEvent(c, msg)
	case "match_over":
		if r := h.rooms.RoomOf(c.user.ID); r != nil {
			h.rooms.Finish(r.ID)
			h.broadcastRoom(r.ID)
			h.broadcastRooms()
		}
	}
}

func (h *Hub) mergeSync(c *client, msg map[string]any) {
	r := h.rooms.RoomOf(c.user.ID)
	if r == nil || r.State != "playing" {
		return
	}
	raw, _ := msg["tanks"].([]any)
	h.mu.Lock()
	world := h.worlds[r.ID]
	if world == nil {
		world = map[string]map[string]any{}
		h.worlds[r.ID] = world
	}
	for _, item := range raw {
		tank, ok := item.(map[string]any)
		if !ok {
			continue
		}
		id, _ := tank["id"].(string)
		if id == "" {
			continue
		}
		world[id] = tank
	}
	h.mu.Unlock()
}

func (h *Hub) relayEvent(c *client, msg map[string]any) {
	r := h.rooms.RoomOf(c.user.ID)
	if r == nil {
		return
	}
	msg["from"] = c.user.ID
	for _, mem := range r.Members {
		if mem.UserID == c.user.ID {
			continue
		}
		h.sendTo(mem.UserID, msg)
	}
}

func (h *Hub) snapshotLoop() {
	ticker := time.NewTicker(66 * time.Millisecond)
	defer ticker.Stop()
	for range ticker.C {
		h.mu.Lock()
		type pack struct {
			roomID string
			tanks  []map[string]any
			ids    []string
		}
		var packs []pack
		for roomID, world := range h.worlds {
			r := h.rooms.Get(roomID)
			if r == nil || r.State != "playing" {
				continue
			}
			tanks := make([]map[string]any, 0, len(world))
			for _, t := range world {
				tanks = append(tanks, t)
			}
			ids := make([]string, 0, len(r.Members))
			for uid := range r.Members {
				ids = append(ids, uid)
			}
			packs = append(packs, pack{roomID: roomID, tanks: tanks, ids: ids})
		}
		h.mu.Unlock()
		for _, p := range packs {
			payload, _ := json.Marshal(map[string]any{"type": "snapshot", "tanks": p.tanks})
			for _, uid := range p.ids {
				h.sendRaw(uid, payload)
			}
		}
	}
}

func (h *Hub) broadcastRooms() {
	payload, _ := json.Marshal(map[string]any{"type": "rooms", "rooms": h.rooms.List()})
	h.mu.Lock()
	defer h.mu.Unlock()
	for _, c := range h.clients {
		select {
		case c.send <- payload:
		default:
		}
	}
}

func (h *Hub) broadcastRoom(roomID string) {
	r := h.rooms.Get(roomID)
	if r == nil {
		return
	}
	view := h.rooms.View(roomID)
	for uid := range r.Members {
		h.sendTo(uid, map[string]any{"type": "room", "room": view})
	}
}

func (h *Hub) sendTo(userID string, v any) {
	payload, err := json.Marshal(v)
	if err != nil {
		return
	}
	h.sendRaw(userID, payload)
}

func (h *Hub) sendRaw(userID string, payload []byte) {
	h.mu.Lock()
	c := h.clients[userID]
	h.mu.Unlock()
	if c == nil {
		return
	}
	select {
	case c.send <- payload:
	default:
		log.Printf("drop message to %s", userID)
	}
}

func (h *Hub) sendJSON(c *client, v any) {
	payload, err := json.Marshal(v)
	if err != nil {
		return
	}
	select {
	case c.send <- payload:
	default:
	}
}

func (h *Hub) sendResume(c *client, r *room.Room) {
	if r.State != "playing" {
		h.sendJSON(c, map[string]any{"type": "joined", "room": h.rooms.View(r.ID)})
		return
	}
	mem := r.Members[c.user.ID]
	team := 0
	if mem != nil {
		team = mem.Team
	}
	h.mu.Lock()
	world := h.worlds[r.ID]
	tanks := make([]map[string]any, 0)
	for _, t := range world {
		tanks = append(tanks, t)
	}
	h.mu.Unlock()
	h.sendJSON(c, map[string]any{
		"type":    "game_resume",
		"room_id": r.ID,
		"seed":    777,
		"host_id": r.HostID,
		"you":     c.user.ID,
		"team":    team,
		"units":   h.rooms.RosterOf(r.ID),
		"tanks":   tanks,
	})
}

func (h *Hub) broadcastHost(r *room.Room) {
	for uid := range r.Members {
		h.sendTo(uid, map[string]any{"type": "host_changed", "host_id": r.HostID})
	}
}

func rView(h *Hub, id string) protocol.RoomView {
	return h.rooms.View(id)
}

func intFrom(v any) int {
	switch n := v.(type) {
	case float64:
		return int(n)
	case int:
		return n
	default:
		return 0
	}
}

func boolFrom(v any) bool {
	b, _ := v.(bool)
	return b
}
