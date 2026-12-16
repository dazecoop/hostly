# Security policy

## Supported versions

Only the [latest release](https://github.com/dazecoop/hostly/releases/latest)
gets fixes.

## Reporting a vulnerability

Please report it privately through
[GitHub's private vulnerability reporting](https://github.com/dazecoop/hostly/security/advisories/new),
not in a public issue. Include what you found, how to reproduce it, and which
version of Hostly and macOS you're on.

You'll get a reply within a week. Once a fix is released, the advisory is
published with credit to you, unless you'd rather not be named.

## What's in scope

Hostly changes a system file, so these matter most:

- The Touch ID helper (`/Library/PrivilegedHelperTools/local.hostly.write`) and
  its sudoers rule (`/etc/sudoers.d/hostly`): anything that lets them do more
  than replace `/etc/hosts`, or run code as root.
- Writing `/etc/hosts`: anything that leaves it half-written, with the wrong
  owner or permissions, or with content you didn't save.
- Anything that saves without Touch ID or your password.

By design, any process running as your user can use the helper to replace
`/etc/hosts` without asking, because that's what the sudoers rule allows. The
[README](README.md#touch-id-and-the-helper) explains this, and **Use Password**
skips the helper entirely. Reports that only restate this are known, but ideas
for tightening it are welcome.
