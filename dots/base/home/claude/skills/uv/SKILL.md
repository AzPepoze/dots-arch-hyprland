---
name: uv
description: Facts about the uv Python tool (uv_build backend, project rename, virtualenvs). Use when renaming a uv project, or when a uv environment fails to import or run after the project folder moved.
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
