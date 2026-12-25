"""Read hook registration via the official app-server stdio interface. No model request or trust mutation."""
import os, sys, json, subprocess, signal

signal.alarm(18)
server = subprocess.Popen([sys.argv[1] if len(sys.argv) > 1 else "codex", "app-server"],
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
def rpc(method, params, seq=None):
    request = {"method": method, "params": params}
    if seq is not None:
        request["id"] = seq
    server.stdin.write(json.dumps(request)+"\n")
    server.stdin.flush()
    if seq is None:
        return
    for raw in server.stdout:
        msg = json.loads(raw)
        if msg.get("id") == seq:
            if "error" in msg:
                raise RuntimeError(msg["error"])
            return msg["result"]
    raise RuntimeError("app-server stopped")
try:
    rpc("initialize", {"clientInfo": {"name":"scroll_lock_check", "title":"Scroll lock check","version":"1"},
                       "capabilities":{"experimentalApi":True}},1)
    rpc("initialized", {})
    result = rpc("hooks/list", {"cwds":[os.getcwd()]},2)
    for item in result["data"]:
        for h in item["hooks"]:
            if "scroll-lock" in h.get("command",""):
                print(json.dumps({k:v for k,v in h.items() if k in
                    ["eventName","async","pluginId","enabled","trustStatus","source","status","handlerType","timeoutSec","command"]},ensure_ascii=False))
                assert "--hold-codex" in h["command"] and h["pluginId"] == "codex-scroll-lock@local-scroll-tools"
                assert h["eventName"] == "userPromptSubmit" and h["async"] and h["enabled"]
                sys.exit(0)
        for err in item.get("errors",[]):
            if "scroll-lock" in str(err):
                print(err)
    sys.exit("No matching hook registered")
finally:
    server.stdin.close()
    try:
        server.wait(timeout=2)
    except subprocess.TimeoutExpired:
        server.terminate()
