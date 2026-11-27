# Security policy

## Reporting a vulnerability

Please do not open a public issue for a security or privacy problem.

Use GitHub's private vulnerability reporting for this repository (Security tab, "Report a
vulnerability"), or email vuongbachdoan@gmail.com with the details and steps to reproduce.

You can expect an acknowledgement within 7 days.

## What counts

This library performs no I/O, so the realistic problems are:

- A way to make scoring crash or hang on crafted input.
- An API change or bug that lets private data leak through a suggestion or reason, for example a
  reason that reveals the identity of a third party.
- A dependency or build-script change that introduces network access or data collection.

## Supported versions

Only the latest released version receives fixes.
