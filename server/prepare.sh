#!/bin/sh
# Patch a runtime overlay, keeping the pinned Skynet submodule clean.
set -eu
file=server/build/lualib/http/websocket.lua
mkdir -p "$(dirname "$file")"
cp 3rd/skyext/skynet/lualib/http/websocket.lua "$file"
grep -q 'MAX_FRAME_SIZE = 256 \* 1024' "$file"
sed -i '
s/local MAX_FRAME_SIZE = .*/local MAX_FRAME_SIZE = 1024/
 /local fin  = (v1/i\    if self.mode == "server" and ((v2 \& 128)==0 or (v1 \& 112)~=0) then error("invalid frame") end
 /if self.mode == "server" and payload_len/s/payload_len > MAX_FRAME_SIZE/(payload_len < 0 or payload_len > MAX_FRAME_SIZE)/
 /local function resolve_accept/,/^end$/ {
   /recv_buf\[#recv_buf+1\] = payload_data/i\                if #recv_buf >= 64 then error("too many fragments") end
 }
 /if not header\["upgrade"\]/i\    if url ~= "/ws/v2" then return 404, "Not Found" end\n    if header.origin and header.origin ~= (os.getenv("WEB_ORIGIN") or "https://hanxi.cc") then return 403, "Forbidden" end
' "$file"
for check in 'local MAX_FRAME_SIZE = 1024' 'invalid frame' 'payload_len < 0' 'too many fragments' 'url ~= "/ws/v2"' 'header.origin'; do
    grep -Fq "$check" "$file" || { echo "WebSocket overlay missing $check" >&2; exit 1; }
done
