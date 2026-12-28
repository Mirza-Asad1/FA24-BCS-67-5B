"""Copy only what the online AI server needs into its own folder.

    .\\.venv\\Scripts\\python.exe export_server.py E:\\Flutter_Projects\\FixMate_AI_Server
"""

import shutil
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
FILES = {
    "app/__init__.py": "app/__init__.py",
    "app/main.py": "app/main.py",
    "app/classifier.py": "app/classifier.py",
    "app/schemas.py": "app/schemas.py",
    "app/push.py": "app/push.py",
    "models/service_classifier.joblib": "models/service_classifier.joblib",
    "requirements-server.txt": "requirements.txt",
    "server_main.py": "main.py",
    "vercel.json": "vercel.json",
    "README_SERVER.md": "README.md",
}


def main() -> None:
    target = Path(sys.argv[1]).resolve()
    for source, name in FILES.items():
        (target / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(HERE / source, target / name)
    (target / ".gitignore").write_text(".venv/\n__pycache__/\nfeedback/\n", encoding="utf-8")
    (target / ".python-version").write_text("3.12\n", encoding="utf-8")
    print(f"{len(FILES) + 2} files written to {target}")


if __name__ == "__main__":
    main()
