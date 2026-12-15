#!/usr/bin/env python3
"""Loopback Claude API fixture. Record requests and answer 529 or emit one usage sample.

usage: fm-claude-request-capture.py <port-file> <capture-file> [--usage]

Binds an ephemeral loopback port, writes it to <port-file>, appends one JSON request body per
line to <capture-file>, and never contacts a model, so a run costs no tokens.
"""
import http.server
import json
import sys

port_file, capture_file = sys.argv[1:3]


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("content-length", 0)))
        if "/v1/messages" in self.path and "count_tokens" not in self.path:
            with open(capture_file, "ab") as out:
                out.write(body.replace(b"\n", b" ") + b"\n")
        reply = b'{"type":"error","error":{"type":"overloaded_error","message":"capture only"}}'
        if sys.argv[3:] == ["--usage"] and "/v1/messages" in self.path:
            events = [
                dict(type="message_start", message=dict(type="message", id="msg_1", role="assistant",
                     model="claude-sonnet-4-6", content=[], stop_reason=None, stop_sequence=None,
                     usage=dict(input_tokens=231, cache_read_input_tokens=120000,
                                cache_creation_input_tokens=101, output_tokens=1))),
                dict(type="content_block_start", index=0, content_block=dict(type="text", text="")),
                dict(type="content_block_delta", index=0, delta=dict(type="text_delta", text="ok")),
                dict(type="content_block_stop", index=0),
                dict(type="message_delta", delta=dict(stop_reason="end_turn", stop_sequence=None), usage=dict(output_tokens=2)),
                dict(type="message_stop"),
            ]
            reply = "".join(f'event: {e["type"]}\ndata: {json.dumps(e)}\n\n' for e in events).encode()
            self.send_response(200)
            self.send_header("content-type", "text/event-stream")
        else:
            self.send_response(529)
            self.send_header("content-type", "application/json")
        self.send_header("content-length", str(len(reply)))
        self.end_headers()
        self.wfile.write(reply)

    do_GET = do_POST


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
with open(port_file, "w") as out:
    out.write(str(server.server_address[1]))
server.serve_forever()
