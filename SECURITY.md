# Security Policy

This project contains scripts and documentation for handling Bitcoin keys and
transactions. Mistakes can lose funds, so please report security problems privately.

## Reporting a vulnerability

Please **do not** open a public issue for vulnerabilities. Instead, contact the
maintainer through the repository's private vulnerability reporting (GitHub
**Security → Advisories → Report a vulnerability**) or another private channel listed
on the maintainer's GitHub profile.

Include:

- the affected file/script and version/commit,
- steps to reproduce on regtest/testnet4/signet (never mainnet),
- the impact and any suggested fix.

## Never share secrets

Do not paste private keys, WIF keys, seeds, xprv/xpub/descriptors from your own wallet,
wallet passphrases, or `SECRET-backup.json` contents into issues, pull requests, or
discussions. Reproduce with fresh regtest keys instead.

## Scope

The scripts are educational and provided as-is under the [MIT License](LICENSE). This
project does not operate any nodes, faucets, or online services.
