@echo off
rem Single-click launcher for remote piloting: starts the relay and the
rem reverse ssh tunnel, then reports status in a box. Double-click this.
powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0start-remote.ps1" %1
