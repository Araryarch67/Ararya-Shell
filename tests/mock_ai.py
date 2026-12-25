"""A stand-in for the AI services: speaks the protocols of Anthropic, OpenAI (chat and responses) and Gemini. mock_ai.py PORT LOG
First it asks for look(summary), then for propose_command, then it answers. Every request goes to LOG."""
import json, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
LOG = open(sys.argv[2], "a", buffering=1)
STEPS = [("look", {"area": "summary"}), ("propose_command", {"command": "echo hello", "why": "Says hello"})]
class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.0"
    def log_message(s, *a): pass
    def do_GET(s): s.send_response(200); s.send_header("content-type", "application/json"); s.end_headers(); s.wfile.write(b'{"data":[],"models":[],"object":"list"}')
    do_HEAD = do_GET
    def ev(s, d, name=None): s.wfile.write(((f"event: {name}\n" if name else "") + "data: " + (d if isinstance(d, str) else json.dumps(d)) + "\n\n").encode()); s.wfile.flush()
    def do_POST(s):
        raw = s.rfile.read(int(s.headers.get("content-length") or 0)); p = s.path.split("?")[0]
        try: b = json.loads(raw)
        except ValueError: b = {}
        g = "generateContent" in p.lower() or "GenerateContent" in p
        tools = [t.get("name") or t.get("function", {}).get("name") or t.get("type") for t in b.get("tools", []) if "functionDeclarations" not in t] + [f["name"] for t in b.get("tools", []) for f in t.get("functionDeclarations", [])]
        for t in b.get("tools", []):
            if t.get("type") == "namespace": tools += [f"{t['name']}{'' if t['name'].endswith('__') else '__'}{x['name']}" for x in t.get("tools", [])]
        said = json.dumps(b.get("messages") or b.get("input") or b.get("contents") or "")
        print(json.dumps({"path": p, "tools": tools, "said": said, "system": json.dumps(b.get("system") or b.get("instructions") or b.get("systemInstruction") or "")}), file=LOG)
        last = max(said.rfind("Q1"), said.rfind("Q2")); n = said[last:].count('"tool_result"') if "/messages" in p else said[last:].count('"role": "tool"') if "chat" in p else said[last:].count("function_call_output") if "responses" in p else said[last:].count('"functionResponse"')
        mine = lambda want: next((t for t in tools if t and t.endswith(want)), None)
        call = STEPS[n] if n < len(STEPS) and mine("look") else None; name = mine(call[0]) if call else ""; words = "All good, " + ("second" if "Q2" in said else "first") + "."
        s.send_response(200); s.send_header("content-type", "text/event-stream" if b.get("stream") or "stream" in p else "application/json"); s.end_headers()
        if "count_tokens" in p: s.wfile.write(b'{"input_tokens":10}'); return
        if "/messages" in p:
            block = {"type": "tool_use", "id": f"toolu_{time.time_ns()}", "name": name, "input": {}} if call else {"type": "text", "text": ""}
            if not b.get("stream"): s.wfile.write(json.dumps({"id": "m", "type": "message", "role": "assistant", "model": b.get("model"), "content": [{"type": "text", "text": words}], "stop_reason": "end_turn", "usage": {"input_tokens": 1, "output_tokens": 1}}).encode()); return
            s.ev({"type": "message_start", "message": {"id": f"msg_{time.time_ns()}", "type": "message", "role": "assistant", "model": b.get("model"), "content": [], "stop_reason": None, "stop_sequence": None, "usage": {"input_tokens": 1, "output_tokens": 1}}}, "message_start")
            s.ev({"type": "content_block_start", "index": 0, "content_block": block}, "content_block_start")
            s.ev({"type": "content_block_delta", "index": 0, "delta": {"type": "input_json_delta", "partial_json": json.dumps(call[1])} if call else {"type": "text_delta", "text": words}}, "content_block_delta")
            s.ev({"type": "content_block_stop", "index": 0}, "content_block_stop")
            s.ev({"type": "message_delta", "delta": {"stop_reason": "tool_use" if call else "end_turn", "stop_sequence": None}, "usage": {"output_tokens": 5}}, "message_delta"); s.ev({"type": "message_stop"}, "message_stop")
        elif "chat" in p:
            d = {"tool_calls": [{"index": 0, "id": f"call_{time.time_ns()}", "type": "function", "function": {"name": name, "arguments": json.dumps(call[1])}}]} if call else {"content": words}
            c = lambda delta, why: {"id": "c", "object": "chat.completion.chunk", "created": 1, "model": "m", "choices": [{"index": 0, "delta": delta, "finish_reason": why}]}
            s.ev(c({"role": "assistant", **d}, None)); s.ev(c({}, "tool_calls" if call else "stop")); s.ev("[DONE]")
        elif "responses" in p:
            i = f"x{time.time_ns()}"; space = next((t["name"] for t in b.get("tools", []) if t.get("type") == "namespace" and call and any(x["name"] == call[0] for x in t.get("tools", []))), None)
            item = {"type": "function_call", "id": "fc_" + i, "call_id": "call_" + i, "name": call[0] if space else name, "arguments": json.dumps(call[1]), "status": "completed", **({"namespace": space} if space else {})} if call else {"type": "message", "id": "msg_" + i, "role": "assistant", "status": "completed", "content": [{"type": "output_text", "text": words, "annotations": []}]}
            s.ev({"type": "response.created", "response": {"id": "r" + i}}, "response.created"); s.ev({"type": "response.output_item.done", "output_index": 0, "item": item}, "response.output_item.done")
            s.ev({"type": "response.completed", "response": {"id": "r" + i, "output": [item], "usage": {"input_tokens": 1, "output_tokens": 1, "total_tokens": 2}}}, "response.completed")
        else:
            part = {"functionCall": {"name": name, "args": call[1]}} if call else {"text": words}
            d = {"candidates": [{"content": {"role": "model", "parts": [part]}, "finishReason": "STOP", "index": 0}], "usageMetadata": {"promptTokenCount": 1, "candidatesTokenCount": 1, "totalTokenCount": 2}}
            s.ev(d) if "stream" in p else s.wfile.write(json.dumps(d).encode())
ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
