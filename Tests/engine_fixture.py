#!/usr/bin/python3
"""Private, isolated stand-in for the two processes used by the lifecycle test."""
import json
import os
from pathlib import Path
import signal
import sys

root = Path(os.environ["XDG_STATE_HOME"])
if sys.argv[1:] == ["launch"]:
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    while os.getppid() == int(os.environ["BOWTIE_PARENT"]):
        signal.alarm(30)
        signal.pause()
    sys.exit(0)

assert sys.argv[1:] == ["send-cmd", "bowtie", "stream"]
for line in sys.stdin:
    request = json.loads(line)
    if request == ["bowtie", "snapshot"]:
        output = json.loads((root / "snapshot.json").read_text())
    elif request[:2] == ["bowtie", "apply"]:
        with (root / "operations.jsonl").open("a") as file:
            print(json.dumps(json.loads(request[2])), file=file)
        output = {"ok": True}
    elif request == ["overview"]:
        (root / "overview").touch()
        output = {"ok": True}
    else:
        output = {"error": "Unsupported fixture request"}
    print(json.dumps(output), flush=True)
