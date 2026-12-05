# Security

English | [한국어](SECURITY.ko.md)

## Reporting a vulnerability

To report a security problem, open the Security tab of this repository on GitHub and choose Report a
vulnerability. The report stays private between you and the maintainer. Do not open a public issue
for the problem, and keep it private until a fix is published. Describe the problem, what someone
could do with it, the steps that reproduce it, and the commit that you tested. Leave out real
account numbers, server names and keys.

Only the `main` branch receives fixes, so check that the problem occurs on its latest commit before
you report it. This is a personal project, so there is no fixed time for a reply.

## Security design

[Security design](docs/security-design.md) describes the setup that the trading system in this
repository is built for, the checks that each of its parts makes on the messages that it receives,
and the risks that remain with these checks in place. It helps you judge whether a finding is in
scope: a risk listed under [Remaining risks](docs/security-design.md#remaining-risks) is already
known and needs no report.
