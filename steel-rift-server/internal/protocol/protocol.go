package protocol

const (
	TeamBlue = 0
	TeamRed  = 1
	TeamSize = 5
)

type Envelope struct {
	Type string `json:"type"`
}

type LoginReq struct {
	Phone string `json:"phone"`
	Code  string `json:"code"`
}

type LoginResp struct {
	OK     bool   `json:"ok"`
	Token  string `json:"token,omitempty"`
	UserID string `json:"user_id,omitempty"`
	Phone  string `json:"phone,omitempty"`
	Error  string `json:"error,omitempty"`
}

type Unit struct {
	ID        string `json:"id"`
	Phone     string `json:"phone,omitempty"`
	Team      int    `json:"team"`
	Slot      int    `json:"slot"`
	Role      int    `json:"role"`
	AI        bool   `json:"ai"`
	Empty     bool   `json:"empty,omitempty"`
	Connected bool   `json:"connected"`
}

type RoomView struct {
	ID      string `json:"id"`
	Name    string `json:"name"`
	Players int    `json:"players"`
	State   string `json:"state"`
	Blue    []Unit `json:"blue"`
	Red     []Unit `json:"red"`
	HostID  string `json:"host_id"`
}
