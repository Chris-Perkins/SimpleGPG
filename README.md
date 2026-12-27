# SimpleGPG

Encrypt and decrypt text on macOS with your local GnuPG keys.

<img src="README_ASSETS/demo.gif" width="708" alt="SimpleGPG searches for Alex’s demo key, encrypts a message, then decrypts a reply.">

## Install

[Download the latest release](https://github.com/Chris-Perkins/SimpleGPG/releases/latest).

## Use

- **Keys** lists your local keys. Paste a public or private key to import it.
- **Encrypt** lets you search by name, email, or fingerprint. Confirm the fingerprint with your recipient first.
- **Decrypt** opens a pasted PGP message. SimpleGPG checks message integrity but skips signature verification.

SimpleGPG saves no message history. Copied text stays on the system clipboard.

<img src="README_ASSETS/keys.png" width="350" alt="Local demo keys with fingerprints and public key copy buttons"> <img src="README_ASSETS/decrypt.png" width="350" alt="An encrypted demo reply in dark mode">
