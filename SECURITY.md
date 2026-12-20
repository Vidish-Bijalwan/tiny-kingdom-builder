# Security Policy

## Supported versions

This is an actively developed game project. Security fixes are applied to the
latest `main` branch. There are no maintained release branches yet.

| Version | Supported |
| ------- | --------- |
| `main` (latest) | ✅ |
| Older commits | ❌ |

## Reporting a vulnerability

Please **do not** open a public issue for security problems.

Instead, contact the maintainer privately:

- GitHub: [@Vidish-Bijalwan](https://github.com/Vidish-Bijalwan) — use
  GitHub's private vulnerability reporting on this repository if available
  (Security tab → Report a vulnerability).

Include: what the issue is, how to reproduce it, and what impact you think it
has. We aim to acknowledge reports within a few days and will credit reporters
who want to be credited.

## Scope notes

- Multiplayer is currently LAN/host-join by IP (ENet, UDP 7777) with no
  accounts or central servers. Do not expose a host to the public internet
  unless you understand the risk; port-forwarding is at your own discretion.
- Save files are local. Never share save files or logs that contain personal
  information in public issues.
- Never commit secrets, tokens or credentials. If you find one committed,
  report it privately as above.
