# SimpleGPG

Encrypt and decrypt text on macOS with your local GnuPG keys.

<img src="README_ASSETS/demo.gif" width="708" alt="SimpleGPG searches for Alex’s demo key, encrypts a message, then decrypts a reply.">

## Install

Requires macOS 14 or later.

1. Install [GPG Suite](https://gpgtools.org/) for GnuPG and its passphrase prompt.
2. Run `xcode-select --install` in Terminal. Wait for the tools to install.
3. Build and open SimpleGPG.

```sh
git clone https://github.com/Chris-Perkins/SimpleGPG.git
cd SimpleGPG
./build.sh
open SimpleGPG.app
```

## Use

- **Keys** lists your local keys. Paste a public or private key to import it.
- **Encrypt** lets you search by name, email, or fingerprint. Confirm the fingerprint with your recipient first.
- **Decrypt** opens a pasted PGP message. SimpleGPG checks message integrity but skips signature verification.

SimpleGPG saves no message history. Copied text stays on the system clipboard.

<img src="README_ASSETS/keys.png" width="350" alt="Local demo keys with fingerprints and public key copy buttons"> <img src="README_ASSETS/decrypt.png" width="350" alt="An encrypted demo reply in dark mode">
