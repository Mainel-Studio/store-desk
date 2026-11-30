# Security

Use GitHub's **Report a vulnerability** form on the repository's Security tab when private reporting is available. If the form is unavailable, ask the maintainers for a private contact in a public issue without describing the vulnerability. See [GitHub's guide to private vulnerability reports](https://docs.github.com/en/code-security/how-tos/report-and-fix-vulnerabilities/report-privately).

Include the affected version or commit, macOS version, the interface involved, and the impact. Use synthetic data to demonstrate the issue. Keep private keys, tokens, service-account JSON, raw store responses, and unredacted catalogs out of reports.

If a store credential has been exposed, revoke or rotate it in the relevant store or cloud console. Report ordinary bugs through the process in [CONTRIBUTING.md](CONTRIBUTING.md).
