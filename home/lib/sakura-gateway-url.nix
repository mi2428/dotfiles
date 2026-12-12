# The loaned Mac (macos-work) and the Omarchy workstation talk to the work
# gateway; every other host keeps the default one.
{ hostName }:
if hostName == "macos-work" || hostName == "omarchy" then
  "https://sakura-ai-engine-gateway-for-work.tailef845a.ts.net/v1"
else
  "https://sakura-ai-engine-gateway.tailef845a.ts.net/v1"
