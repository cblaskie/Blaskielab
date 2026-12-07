import os
import time
from pathlib import Path

try:
    age = time.time() - Path("/tmp/puck-ready").stat().st_mtime
    limit = max(180, int(os.getenv("POLL_INTERVAL", "30")) * 3 + 60)
    raise SystemExit(0 if 0 <= age < limit else 1)
except (OSError, ValueError):
    raise SystemExit(1)
