package main

import (
	"encoding/json"
	"log"
	"net/http"
	"os"

	"steel-rift-server/internal/auth"
	"steel-rift-server/internal/hub"
	"steel-rift-server/internal/protocol"
	"steel-rift-server/internal/room"
)

func main() {
	addr := ":8080"
	if v := os.Getenv("STEEL_RIFT_ADDR"); v != "" {
		addr = v
	}
	store := auth.NewStore()
	rooms := room.NewManager()
	h := hub.New(store, rooms)

	mux := http.NewServeMux()
	mux.HandleFunc("/health", func(w http.ResponseWriter, _ *http.Request) {
		writeJSON(w, map[string]any{"ok": true})
	})
	mux.HandleFunc("/api/sms", func(w http.ResponseWriter, r *http.Request) {
		enableCORS(w)
		if r.Method == http.MethodOptions {
			return
		}
		var req protocol.LoginReq
		_ = json.NewDecoder(r.Body).Decode(&req)
		if err := store.SendSMS(req.Phone); err != nil {
			writeJSON(w, map[string]any{"ok": false, "error": err.Error()})
			return
		}
		writeJSON(w, map[string]any{"ok": true, "hint": "验证码随便填即可"})
	})
	mux.HandleFunc("/api/login", func(w http.ResponseWriter, r *http.Request) {
		enableCORS(w)
		if r.Method == http.MethodOptions {
			return
		}
		var req protocol.LoginReq
		_ = json.NewDecoder(r.Body).Decode(&req)
		user, err := store.Login(req.Phone, req.Code)
		if err != nil {
			writeJSON(w, protocol.LoginResp{OK: false, Error: err.Error()})
			return
		}
		writeJSON(w, protocol.LoginResp{OK: true, Token: user.Token, UserID: user.ID, Phone: user.Phone})
	})
	mux.HandleFunc("/ws", h.ServeWS)

	log.Printf("Steel Rift server listening on %s", addr)
	if err := http.ListenAndServe(addr, withCORS(mux)); err != nil {
		log.Fatal(err)
	}
}

func withCORS(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		enableCORS(w)
		if r.Method == http.MethodOptions {
			w.WriteHeader(http.StatusNoContent)
			return
		}
		next.ServeHTTP(w, r)
	})
}

func enableCORS(w http.ResponseWriter) {
	w.Header().Set("Access-Control-Allow-Origin", "*")
	w.Header().Set("Access-Control-Allow-Headers", "Content-Type")
	w.Header().Set("Access-Control-Allow-Methods", "GET,POST,OPTIONS")
}

func writeJSON(w http.ResponseWriter, v any) {
	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(v)
}
