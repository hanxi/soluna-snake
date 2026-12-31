#!/bin/sh
# Run once in a clean checkout of the pinned Skynet revision.
set -eu
file=lualib/http/websocket.lua
grep -q 'MAX_FRAME_SIZE = 256 \* 1024' "$file"
sed -i '
s/local MAX_FRAME_SIZE = .*/local MAX_FRAME_SIZE = 1024/
 /local fin  = (v1/i\    if self.mode == "server" and ((v2 \& 128)==0 or (v1 \& 112)~=0) then error("invalid frame") end
 /if self.mode == "server" and payload_len/s/payload_len > MAX_FRAME_SIZE/(payload_len < 0 or payload_len > MAX_FRAME_SIZE)/
 /recv_buf\[#recv_buf+1\] = payload_data/i\                if #recv_buf >= 64 then error("too many fragments") end
 /if not header\["upgrade"\]/i\    if url ~= "/ws/v1" then return 404, "Not Found" end\n    if header.origin and header.origin ~= (os.getenv("WEB_ORIGIN") or "https://hanxi.cc") then return 403, "Forbidden" end
' "$file"
grep -q 'Not Found' "$file"
