@echo off
cd /d "%~dp0"
echo Starting Steel Rift server on http://127.0.0.1:8080
go run ./cmd/server
pause
