# Sovereignty Tools — Wandering Footprint

Free tools for holding your own keys and your own records. First tool:
the XRPL Offline Vanity & Rekey Tool.

A single HTML file for creating XRPL vanity addresses and signing account-security
transactions **completely offline** — no server, no network calls, no storage.
By Wandering Footprint.

## What it does
- Search for vanity addresses (pattern after the `r`, anywhere inside, or at the end),
  streaming results as they are found, with pinning so you can compare before writing
  seeds on paper.
- Offline signing for account security: authorize/remove an NFT minting wallet,
  set/remove a regular key, disable/re-enable the master key, and close an account
  and merge its XRP into another (AccountDelete).
- Mandatory on-page self-test (published XRPL test vectors + known-answer crypto tests)
  that must pass before searching or signing.

## How to use it safely
1. Download `xrpl-vanity.html` from the latest Release. Check its SHA-256 fingerprint
   against the one published with the release.
2. Turn on airplane mode. Open the saved file in your browser.
3. Confirm the self-test line says it passed.
4. Generate, pin, and **write seeds on paper**. Import into Xaman while still offline
   and confirm it shows the same address before funding.
5. For rekeying: fetch Sequence + LastLedgerSequence online first (NFT Guardian's
   Rekey page or an explorer), sign offline here, then paste the signed blob into
   Guardian to submit. The blob is not secret; your seed never leaves paper/airplane mode.

## Safety boundary
This tool is free and non-custodial. **We never ask for your seed.** Anyone claiming
to be us and asking for a seed is a scammer. The file contains no network or storage
code — inspect it yourself; that is the point of publishing the source.

## Verify your copy
SHA-256 of the current release file is published in each Release's notes and on the
NFT Guardian Rekey page. If your copy's fingerprint differs, do not use it.

## Also in this repo: Voice Vault
`voice-vault/` rescues X Spaces as MP3s. To be accurate: Voice Vault is not offline —
it reaches X to fetch the audio — but it runs entirely on your own computer and
nothing is uploaded anywhere. Community-gated Spaces use a cookies file exported
from your own browser; treat that file like a password and never share it.

## License
MIT. See LICENSE.
