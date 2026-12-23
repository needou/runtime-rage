package auth

import (
	"crypto/rand"
	"encoding/hex"
	"strings"
	"sync"
)

type User struct {
	ID    string
	Phone string
	Token string
}

type Store struct {
	mu     sync.Mutex
	byPhone map[string]*User
	byToken map[string]*User
}

func NewStore() *Store {
	return &Store{
		byPhone: map[string]*User{},
		byToken: map[string]*User{},
	}
}

func (s *Store) SendSMS(phone string) error {
	phone = strings.TrimSpace(phone)
	if phone == "" {
		return errEmptyPhone
	}
	return nil
}

func (s *Store) Login(phone, code string) (*User, error) {
	phone = strings.TrimSpace(phone)
	code = strings.TrimSpace(code)
	if phone == "" {
		return nil, errEmptyPhone
	}
	if code == "" {
		return nil, errEmptyCode
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	if u, ok := s.byPhone[phone]; ok {
		return u, nil
	}
	u := &User{
		ID:    "u-" + phone,
		Phone: phone,
		Token: randomToken(),
	}
	s.byPhone[phone] = u
	s.byToken[u.Token] = u
	return u, nil
}

func (s *Store) UserByToken(token string) *User {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.byToken[token]
}

func randomToken() string {
	b := make([]byte, 16)
	_, _ = rand.Read(b)
	return hex.EncodeToString(b)
}

type constError string

func (e constError) Error() string { return string(e) }

const (
	errEmptyPhone constError = "请输入手机号"
	errEmptyCode  constError = "请输入验证码"
)
