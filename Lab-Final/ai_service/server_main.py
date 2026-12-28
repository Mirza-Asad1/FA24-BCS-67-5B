"""Entry point for the online host (Vercel). Settings come before the import."""

import os

os.environ.setdefault("FIXMATE_AI_FEEDBACK", "off")  # the host keeps no files
os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")

from app.main import app  # noqa: E402

__all__ = ["app"]
