# env-secret-guard

Env Secret Guard is a small pre-commit hook for repositories that keep
environment files and DNS-style configuration in version control. It checks
only staged added lines, so unrelated history and generated files do not
slow the hook down.

## What it checks

- Private key headers for RSA, EC, and OpenSSH keys.
- Cloud access key IDs with the AKIA or ASIA prefix.
- Generic assignments for api_key, secret, token, passwd, and password.
- DNS TXT-style key fragments such as `?key=...`.
- Very long staged lines, using `max_line_length` from the YAML config.

## Behaviour and edge cases

- Only added lines from `git diff --cached` are scanned.
- Allowlist entries are literal substrings; keep them narrow.
- A match prints the file and rule name, then exits with status 1.
- Missing git, missing config, or a non-work-tree exits with status 2.
- The hook never edits files and never contacts the network.

## Usage

```sh
chmod +x hooks/pre-commit
ln -sf ../../hooks/pre-commit .git/hooks/pre-commit
```

A blocked staged value looks like this:

```text
staged.txt: staged line matches generic_secret
pre-commit: staged secret-like values were blocked
```

## Configuration

Edit `config/guard.yml` to raise or lower `max_line_length` and to add
literal allowlist entries for fixtures. The default allowlist includes
documentation examples, not production values.

### Allowlist policy

Add an allowlist entry only after confirming the value is a fixture. Prefer
the shortest substring that identifies the fixture.

## Tests

```sh
./tests/run_tests.sh
```

The tests use temporary files and a temporary git repository; they do not
require network access or third-party packages.

## Known caveats

Pattern matching is intentionally simple. It can miss custom secret formats
and can flag harmless fixtures until they are allowlisted. Treat the hook as
one layer in a wider review process, not as a complete secret scanner.
