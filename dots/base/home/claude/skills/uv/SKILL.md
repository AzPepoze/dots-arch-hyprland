---
name: uv
description: Facts about the uv Python tool. Use when renaming or moving a uv project, or when its environment breaks.
---

# uv

## uv_build

- The module name comes from the project name (`my-app` -> `my_app`). To rename the project and keep the module, set this in `pyproject.toml`, then run `uv sync --reinstall`:

```toml
[tool.uv.build-backend]
module-name = "old_module"
```

## Moved project folder

- `.venv/bin/*` scripts keep the old absolute path in their first line after the folder moves or is renamed. Fix with `uv sync --reinstall`.
- Seen with: `head -1 .venv/bin/pytest`; fixed and re-tested with `uv run pytest -q`.
