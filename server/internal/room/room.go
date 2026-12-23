package room

import (
	"fmt"
	"sync"

	"steel-rift-server/internal/protocol"
)

type Member struct {
	UserID    string
	Phone     string
	Team      int
	Slot      int
	Role      int
	Connected bool
}

type Slot struct {
	UserID string
	AI     bool
	Role   int
}

type Room struct {
	ID      string
	Name    string
	HostID  string
	State   string
	Members map[string]*Member
	Slots   [2][protocol.TeamSize]Slot
	Roster  []protocol.Unit
}

type Manager struct {
	mu    sync.Mutex
	rooms map[string]*Room
	seq   int
}

func NewManager() *Manager {
	return &Manager{rooms: map[string]*Room{}}
}

func (m *Manager) List() []protocol.RoomView {
	m.mu.Lock()
	defer m.mu.Unlock()
	out := make([]protocol.RoomView, 0, len(m.rooms))
	for _, r := range m.rooms {
		out = append(out, r.viewLocked())
	}
	return out
}

func (m *Manager) Create(userID, phone string) *Room {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.seq++
	id := fmt.Sprintf("r%d", m.seq)
	r := &Room{
		ID:      id,
		Name:    fmt.Sprintf("房间 %d", m.seq),
		HostID:  userID,
		State:   "waiting",
		Members: map[string]*Member{},
	}
	r.Members[userID] = &Member{UserID: userID, Phone: phone, Team: protocol.TeamBlue, Slot: 0, Role: 0, Connected: true}
	r.Slots[protocol.TeamBlue][0] = Slot{UserID: userID}
	m.rooms[id] = r
	return r
}

func (m *Manager) Get(id string) *Room {
	m.mu.Lock()
	defer m.mu.Unlock()
	return m.rooms[id]
}

func (m *Manager) Join(roomID, userID, phone string) (*Room, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	r := m.rooms[roomID]
	if r == nil {
		return nil, fmt.Errorf("房间不存在")
	}
	if mem, ok := r.Members[userID]; ok {
		mem.Connected = true
		mem.Phone = phone
		return r, nil
	}
	if r.State != "waiting" {
		return nil, fmt.Errorf("战斗已开始")
	}
	team, slot, ok := r.freeSlotLocked()
	if !ok {
		return nil, fmt.Errorf("房间已满")
	}
	r.Members[userID] = &Member{UserID: userID, Phone: phone, Team: team, Slot: slot, Role: 0, Connected: true}
	r.Slots[team][slot] = Slot{UserID: userID}
	return r, nil
}

func (m *Manager) MarkDisconnected(userID string) *Room {
	m.mu.Lock()
	defer m.mu.Unlock()
	r := m.roomOfLocked(userID)
	if r == nil {
		return nil
	}
	if mem := r.Members[userID]; mem != nil {
		mem.Connected = false
	}
	if r.HostID == userID {
		if next := r.connectedMemberLocked(userID); next != "" {
			r.HostID = next
		}
	}
	return r
}

func (m *Manager) MarkConnected(userID string) *Room {
	m.mu.Lock()
	defer m.mu.Unlock()
	r := m.roomOfLocked(userID)
	if r == nil {
		return nil
	}
	if mem := r.Members[userID]; mem != nil {
		mem.Connected = true
	}
	if r.HostID == "" || r.Members[r.HostID] == nil || !r.Members[r.HostID].Connected {
		r.HostID = userID
	}
	return r
}

func (m *Manager) Leave(userID string) *Room {
	m.mu.Lock()
	defer m.mu.Unlock()
	return m.leaveLocked(userID)
}

func (m *Manager) SetRole(userID string, role int) *Room {
	m.mu.Lock()
	defer m.mu.Unlock()
	r := m.roomOfLocked(userID)
	if r == nil {
		return nil
	}
	if mem := r.Members[userID]; mem != nil {
		if role < 0 {
			role = 0
		}
		if role > 3 {
			role = 3
		}
		mem.Role = role
	}
	return r
}

func (m *Manager) SetTeam(userID string, team int) (*Room, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	r := m.roomOfLocked(userID)
	if r == nil {
		return nil, fmt.Errorf("不在房间中")
	}
	if r.State != "waiting" {
		return nil, fmt.Errorf("战斗已开始")
	}
	if team != protocol.TeamBlue && team != protocol.TeamRed {
		return nil, fmt.Errorf("队伍无效")
	}
	mem := r.Members[userID]
	if mem.Team == team {
		return r, nil
	}
	slot, ok := r.freeSlotOnTeamLocked(team)
	if !ok {
		return nil, fmt.Errorf("该队伍已满")
	}
	r.Slots[mem.Team][mem.Slot] = Slot{}
	mem.Team = team
	mem.Slot = slot
	r.Slots[team][slot] = Slot{UserID: userID}
	return r, nil
}

func (m *Manager) SetAI(userID string, team, slot int, ai bool, role int) (*Room, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	r := m.roomOfLocked(userID)
	if r == nil {
		return nil, fmt.Errorf("不在房间中")
	}
	if r.HostID != userID {
		return nil, fmt.Errorf("只有房主能设置空位")
	}
	if r.State != "waiting" {
		return nil, fmt.Errorf("战斗已开始")
	}
	if team != protocol.TeamBlue && team != protocol.TeamRed {
		return nil, fmt.Errorf("队伍无效")
	}
	if slot < 0 || slot >= protocol.TeamSize {
		return nil, fmt.Errorf("座位无效")
	}
	cur := r.Slots[team][slot]
	if cur.UserID != "" {
		return nil, fmt.Errorf("这个座位已有玩家")
	}
	if role < 0 || role > 3 {
		role = 0
	}
	if ai {
		r.Slots[team][slot] = Slot{AI: true, Role: role}
	} else {
		r.Slots[team][slot] = Slot{}
	}
	return r, nil
}

func (m *Manager) Start(userID string) (*Room, []protocol.Unit, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	r := m.roomOfLocked(userID)
	if r == nil {
		return nil, nil, fmt.Errorf("不在房间中")
	}
	if r.HostID != userID {
		return nil, nil, fmt.Errorf("只有房主能开始战斗")
	}
	if r.State != "waiting" {
		return nil, nil, fmt.Errorf("战斗已开始")
	}
	if len(r.Members) == 0 {
		return nil, nil, fmt.Errorf("房间没人")
	}
	r.State = "playing"
	r.Roster = r.rosterLocked()
	return r, r.Roster, nil
}

func (m *Manager) Finish(roomID string) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if r := m.rooms[roomID]; r != nil {
		r.State = "waiting"
		r.Roster = nil
	}
}

func (m *Manager) RoomOf(userID string) *Room {
	m.mu.Lock()
	defer m.mu.Unlock()
	return m.roomOfLocked(userID)
}

func (m *Manager) View(roomID string) protocol.RoomView {
	m.mu.Lock()
	defer m.mu.Unlock()
	if r := m.rooms[roomID]; r != nil {
		return r.viewLocked()
	}
	return protocol.RoomView{}
}

func (m *Manager) RosterOf(roomID string) []protocol.Unit {
	m.mu.Lock()
	defer m.mu.Unlock()
	if r := m.rooms[roomID]; r != nil {
		return append([]protocol.Unit{}, r.Roster...)
	}
	return nil
}

func (m *Manager) roomOfLocked(userID string) *Room {
	for _, r := range m.rooms {
		if _, ok := r.Members[userID]; ok {
			return r
		}
	}
	return nil
}

func (m *Manager) leaveLocked(userID string) *Room {
	for id, r := range m.rooms {
		mem, ok := r.Members[userID]
		if !ok {
			continue
		}
		r.Slots[mem.Team][mem.Slot] = Slot{}
		delete(r.Members, userID)
		if len(r.Members) == 0 {
			delete(m.rooms, id)
			return nil
		}
		if r.HostID == userID {
			if next := r.connectedMemberLocked(""); next != "" {
				r.HostID = next
			} else {
				for uid := range r.Members {
					r.HostID = uid
					break
				}
			}
		}
		return r
	}
	return nil
}

func (r *Room) viewLocked() protocol.RoomView {
	v := protocol.RoomView{
		ID:      r.ID,
		Name:    r.Name,
		Players: len(r.Members),
		State:   r.State,
		HostID:  r.HostID,
		Blue:    r.teamViewLocked(protocol.TeamBlue),
		Red:     r.teamViewLocked(protocol.TeamRed),
	}
	return v
}

func (r *Room) teamViewLocked(team int) []protocol.Unit {
	out := make([]protocol.Unit, 0, protocol.TeamSize)
	for slot := 0; slot < protocol.TeamSize; slot++ {
		s := r.Slots[team][slot]
		u := protocol.Unit{Team: team, Slot: slot, Role: s.Role, Empty: s.UserID == "" && !s.AI, AI: s.AI}
		if s.UserID != "" {
			if mem := r.Members[s.UserID]; mem != nil {
				u.ID = mem.UserID
				u.Phone = mem.Phone
				u.Role = mem.Role
				u.Connected = mem.Connected
			}
		} else if s.AI {
			u.ID = fmt.Sprintf("ai-%d-%d", team, slot)
			u.Connected = true
		}
		out = append(out, u)
	}
	return out
}

func (r *Room) freeSlotLocked() (int, int, bool) {
	blue := r.countTeamLocked(protocol.TeamBlue)
	red := r.countTeamLocked(protocol.TeamRed)
	prefer := protocol.TeamBlue
	if red < blue {
		prefer = protocol.TeamRed
	}
	if slot, ok := r.freeSlotOnTeamLocked(prefer); ok {
		return prefer, slot, true
	}
	other := protocol.TeamRed
	if prefer == protocol.TeamRed {
		other = protocol.TeamBlue
	}
	if slot, ok := r.freeSlotOnTeamLocked(other); ok {
		return other, slot, true
	}
	return 0, 0, false
}

func (r *Room) freeSlotOnTeamLocked(team int) (int, bool) {
	for i := 0; i < protocol.TeamSize; i++ {
		s := r.Slots[team][i]
		if s.UserID == "" && !s.AI {
			return i, true
		}
	}
	return 0, false
}

func (r *Room) countTeamLocked(team int) int {
	n := 0
	for _, mem := range r.Members {
		if mem.Team == team {
			n++
		}
	}
	return n
}

func (r *Room) rosterLocked() []protocol.Unit {
	out := make([]protocol.Unit, 0, protocol.TeamSize*2)
	for team := 0; team < 2; team++ {
		for slot := 0; slot < protocol.TeamSize; slot++ {
			s := r.Slots[team][slot]
			if s.UserID != "" {
				if mem := r.Members[s.UserID]; mem != nil {
					out = append(out, protocol.Unit{
						ID: mem.UserID, Phone: mem.Phone, Team: team, Slot: slot, Role: mem.Role, Connected: mem.Connected,
					})
				}
				continue
			}
			if s.AI {
				out = append(out, protocol.Unit{
					ID: fmt.Sprintf("ai-%d-%d", team, slot), Team: team, Slot: slot, Role: s.Role, AI: true, Connected: true,
				})
			}
		}
	}
	return out
}

func (r *Room) connectedMemberLocked(except string) string {
	for uid, mem := range r.Members {
		if uid != except && mem.Connected {
			return uid
		}
	}
	return ""
}
