#!/bin/bash
# Notify Cibus events to user's phone via Messages.app (iMessage preferred, SMS fallback).
# Usage: notify.sh "message text"
MSG="${1:-(empty)}"
PHONE="+972XXXXXXXXX"

# Single-quoted -e arg with heredoc-style script content
SCRIPT='tell application "Messages"
try
set s to first account whose service type is iMessage
set b to participant "'"$PHONE"'" of s
send "'"$MSG"'" to b
on error
set s to first account whose service type is SMS
set b to participant "'"$PHONE"'" of s
send "'"$MSG"'" to b
end try
end tell'

/usr/bin/osascript -e "$SCRIPT"
echo "[notify] sent: $MSG"
