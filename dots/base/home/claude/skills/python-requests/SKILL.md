---
name: python-requests
description: Facts about the Python requests library (auth, redirects, retries). Use when sending requests that change state, or debugging duplicate or unexpected HTTP requests.
---

# python-requests

## One call can send a body twice (requests 2.34.2)

- `HTTPDigestAuth` resends the request, body included, after a 401 challenge (`requests/auth.py`, `handle_401`).
- 307 and 308 redirects are followed by default and resend the method and body; `Authorization` is dropped when the host changes (`requests/sessions.py`, `resolve_redirects`).
- For a write that must not repeat elsewhere, pass `allow_redirects=False` and treat 3xx as a failure.
- Proven with a fake transport adapter counting sends.
