# SimpleGPG

Encrypt and decrypt text on macOS with your local GnuPG keys.

<img src="README_ASSETS/demo.gif" width="708" alt="SimpleGPG finds Alex’s demo key, shows the fingerprint, encrypts a message, and decrypts a reply.">

## Install

[Download the latest release](https://github.com/Chris-Perkins/SimpleGPG/releases/latest).

## Use

- **Keys** lists your local keys. Paste a key to import it. The trash button removes a key from GnuPG for all apps on this Mac.
- **Encrypt** lets you search by name, email, or fingerprint. Confirm the fingerprint with your recipient first.
- **Decrypt** opens a pasted PGP message. SimpleGPG checks message integrity but skips signature verification.

SimpleGPG saves no message history. Copied text stays on the system clipboard.

<img src="README_ASSETS/keys.png" width="350" alt="Local demo keys with fingerprints and public key copy buttons"> <img src="README_ASSETS/decrypt.png" width="350" alt="An encrypted demo reply in dark mode">
