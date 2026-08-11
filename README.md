# env-secret-guard

Pre-commit guard that blocks staged secret-looking values.

## Usage

```sh
ln -sf ../../hooks/pre-commit .git/hooks/pre-commit
```

The hook reads `config/guard.yml` and scans added lines from the staged diff.
