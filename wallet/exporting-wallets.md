# Exporting wallets to other software

These recipes export descriptors from a Bitcoin Core wallet so other wallets can watch
it or use the same keys.

> **Never expose private keys to an online machine.** `listdescriptors true` and
> `listdescriptors false` both include extended keys; `true` includes the **xprv**
> private keys. Anyone who obtains an xprv (or a seed) controls every address derived
> from it, including past and future addresses. Only import an xprv into a wallet that
> is itself offline or encrypted and under your control — never into a web service,
> exchange, or BTCPay Server.

Files created here (`quantum-hidden-descriptors*.json`) are in `.gitignore`. If you
work with private descriptors on disk, restrict permissions first and delete the files
when done:

```bash
umask 077
# ... export only on an offline machine ...
shred -u quantum-hidden-descriptors*.json 2>/dev/null || rm -f quantum-hidden-descriptors*.json
```

## Export to Sparrow (watch-only)

Public descriptors only (no private keys) — this is the safe export for a watch-only
wallet:

```bash
# from a Bitcoin Core wallet (prefer `false` for watch-only use)
bitcoin-cli listdescriptors false > quantum-hidden-descriptors.json

# keep the external (receiving) Native SegWit P2WPKH descriptor for Sparrow's import
jq -r '.descriptors[] | select(.internal == false and (.desc | startswith("wpkh")) and (.desc | contains("xpub")) ) | .desc' \
  quantum-hidden-descriptors.json > quantum-hidden-descriptors-P2WPKH-NativeSegWit.txt
```

In Sparrow, use **File → Import Wallet → Output Descriptor** and paste the single
descriptor from `quantum-hidden-descriptors-P2WPKH-NativeSegWit.txt`. Sparrow can then
derive and watch addresses without being able to spend.

## Export to Electrum (offline key import)

Electrum can restore a wallet from a master private key. **Only do this on an offline
machine or a machine you trust with spending keys** — a master `xprv` is equivalent to
the wallet seed.

```bash
# WARNING: this file contains PRIVATE keys. Offline machines only.
bitcoin-cli listdescriptors true > quantum-hidden-descriptors.json

# extract the account-level xprv from the wpkh descriptor for native SegWit (m/84'/0'/0')
grep -o 'xprv[0-9A-Za-z]*' quantum-hidden-descriptors.json | head -n 1
```

Example descriptor (replace `xprv...xxxx` with the value from your wallet):

```text
"desc": "wpkh(xprv...xxxx/84h/0h/0h/1/*)#lcr8l6vg"
```

### Step-by-step in Electrum (Native SegWit, `bc1q...`)

1. Open Electrum and go to **File → New/Restore**.
2. Name the wallet and click **Next**.
3. Choose **Standard wallet** → **Next**.
4. Choose **Use a master key** → **Next**.
5. Paste the master `xprv` from above (for example `xprv...xxxx`).
6. If Electrum prompts for a script type or derivation path, choose **Native SegWit
   (`p2wpkh`)** and `m/84'/0'/0'`.

Delete the exported descriptor file afterwards and never copy it to an online machine.

## BTCPay Server (watch-only recommended)

BTCPay Server is designed to be **watch-only** for security — you should **not** import
your `xprv` private keys into BTCPay unless you are running a dedicated hot wallet.

1. In the Bitcoin Core console, run `listdescriptors false` (public keys only — no
   private keys).
2. Find the `"desc"` entry for your receiving addresses (external chain, usually ending
   in `/0/*`), such as
   `wpkh([fingerprint/84h/0h/0h]xpub.../0/*)#checksum` or `tr(...)`.
3. In BTCPay Server, go to your **Store → Wallets → Bitcoin → Settings → Setup**.
4. Choose **Import from hardware/software wallet** (or **Enter extended public key**).
5. Paste the public output descriptor (or the `xpub`/`zpub` + derivation path/account
   key origin).
6. Save and allow BTCPay to rescan the wallet.

*Verification: in BTCPay Server, navigate to **Wallets → Bitcoin → Settings** and verify
the displayed address format and sample receiving addresses match Bitcoin Core.*
