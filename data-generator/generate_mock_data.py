#!/usr/bin/env python3
"""
Local entry for generating EDAP mock data.

It reuses the production generator under flume-config and writes files to:
  data/user_action.json
  data/orders.json
"""

import importlib.util
import sys
from pathlib import Path


BASE_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = BASE_DIR.parent
GENERATOR_PATH = PROJECT_ROOT / "flume-config" / "generate_mock_data.py"


def load_generator():
    spec = importlib.util.spec_from_file_location("edap_generate_mock_data", GENERATOR_PATH)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Cannot load generator from {GENERATOR_PATH}")
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


def main():
    if "--output" not in sys.argv:
        sys.argv.extend(["--output", str(BASE_DIR / "data")])
    namespace = {"__name__": "__main__", "__file__": str(GENERATOR_PATH)}
    code = GENERATOR_PATH.read_text(encoding="utf-8")
    exec(compile(code, str(GENERATOR_PATH), "exec"), namespace)


if __name__ == "__main__":
    main()
