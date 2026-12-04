# Only the loaned Mac (macos-work) talks to the work gateway; every other host
# keeps the default one.
{ hostName }:
if hostName == "macos-work" then
  "https://sakura-ai-engine-gateway-for-work.tailef845a.ts.net/v1"
else
  "https://sakura-ai-engine-gateway.tailef845a.ts.net/v1"
