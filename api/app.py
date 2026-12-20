"""Owner-only host API behind native Tailscale Serve."""

import json
from pathlib import Path

from battery import battery
from flask import Flask, Response, request
from wake_pc import wake_pc

app = Flask(__name__)
_settings = json.loads(Path(__file__).with_name("settings.json").read_text())

app.add_url_rule("/api/battery", view_func=battery)
app.add_url_rule("/api/wake-pc", view_func=wake_pc, methods=["POST"])


@app.before_request
def _authorize():
    # Native Serve supplies identity. Loopback processes remain trusted.
    if (
        request.remote_addr != "127.0.0.1"
        or request.headers.getlist("Tailscale-User-Login") != [_settings["login"]]
        or request.host != _settings["host"]
        or request.headers.get("Origin") != _settings["origin"]
    ):
        return {"message": "Owner identity and dashboard origin required"}, 403


@app.after_request
def _cors(response: Response) -> Response:
    response.headers.update(
        {
            "Cache-Control": "no-store",
            "Access-Control-Allow-Origin": _settings["origin"],
            "Access-Control-Allow-Methods": "GET, POST",
            "Access-Control-Allow-Headers": "X-Wake-PC",
            "Access-Control-Expose-Headers": "Retry-After",
        }
    )
    return response
