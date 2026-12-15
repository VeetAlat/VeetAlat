# SIM Reader for Sailfish OS

A small Silica app that reads the SIM(s) in the phone and **decodes** what
they report — IMSI, ICCID, home PLMN, the serving network and the modem's own
details — straight from ofono on the D-Bus system bus, the same place the
dialer and Settings read them. Tap any value to copy it; a pull-down toggles
masking of the identifiers so you can screenshot without leaking them.

It is **read-only**. It writes nothing to the card, and it never sees any
secret key material (more on why below). It's a lab/bench tool for people who
work with SIMs and a core-network simulator, not a Store app.

> Built and used on a 2026 Jolla phone (Sailfish 5.2). The ofono interfaces it
> uses are stable across 4.x/5.x, so it should work on older devices too.

## What it reads

For every modem ofono exposes:

- **SIM** — present?, IMSI (`SubscriberIdentity`), ICCID (`CardIdentifier`),
  home MCC/MNC, service-provider name, phone number(s) (`SubscriberNumbers`,
  the MSISDN), PIN state and retries left, FDN/BDN, preferred languages and
  SIM service numbers.
- **Decoded** — the IMSI split into MCC (+ country), MNC and MSIN, and the
  ICCID split into major industry id (`89` = telecom), country code and a
  Luhn check. The MNC length isn't carried by the IMSI itself, so when ofono
  doesn't pin it down the app shows both the 2- and 3-digit split.
- **Network** — registration status, operator, radio technology
  (lte/nr/umts/…), serving MCC/MNC, LAC, cell id and signal strength.
- **Modem** — model, IMEI (`Serial`), powered/online, and whether an
  **authentication** interface is exposed (see "What's next").

## How it reads the SIM

Sailfish doesn't let apps talk to the card directly; everything goes through
ofono:

```
this app
   │  D-Bus (system bus): org.ofono.Manager / Modem / SimManager /
   │  NetworkRegistration  → GetProperties, PropertyChanged
   ▼
ofono (Sailfish fork)
   │  ofono-binder-plugin
   ▼
Android vendor radio HAL (IRadio / IRadioSim) → modem → UICC (the SIM)
```

The backend is plain Qt D-Bus (`src/simreader.cpp`), no libqofono runtime
dependency. It coalesces ofono's `PropertyChanged` storms and re-reads, so the
view stays live when a card is inserted, removed or unlocked. The decoding
(`src/simdecode.cpp`) is pure, standardised numbering (3GPP TS 23.003,
ITU-T E.118) with no network of its own, which is why it can be unit-tested.

## What it **can't** do (and why)

You mentioned overriding IMSI / phone number / Kc for a 5G test SIM. Honest
truth, so you don't chase it on the phone:

- **The Ki (and 5G K/OPc) never leaves the card.** Those EFs are *read-never*;
  even the modem can't read them. The card only ever proves it knows the key
  by running the AKA challenge. No software on any phone can read or set them.
- **IMSI, MSISDN, OPc, SQN, SUPI/SUCI routing** and friends live in
  **ADM-locked** files. Changing them needs the card's **ADM key** and raw
  APDU writes (`UPDATE BINARY`/`UPDATE RECORD`) — not something ofono exposes,
  and not something the modem passes through.
- **`Kc` is a derived session key**, not a knob. It's recomputed from the Ki
  and the network's challenge on every authentication; writing it by hand
  achieves nothing.
- ofono does expose **one** writable thing here: `SubscriberNumbers` (the
  MSISDN) is `[readwrite]` — but that's a convenience record on the card, not
  your identity on the network, and operators ignore it. This app leaves it
  alone.

### So where do you actually burn a SIM?

On a PC, with a **PC/SC USB reader** and **programmable test cards**
(sysmoUSIM/ISIM-SJA2 and similar) for which **you hold the ADM key**, using
[`pySim`](https://github.com/osmocom/pysim):

```
pySim-read.py  -p0                 # dump everything, like this app but over PC/SC
pySim-prog.py  -p0 -a ADM1 \
    --mcc 244 --mnc 12 \
    --imsi 244120123456789 \
    --ki   <your Ki> --opc <your OPc> \
    --iccid ...                    # writes the ADM-locked EFs
```

That's the "SIM burner" half of the workflow. This app is the **reader** half,
on the phone, for sanity-checking a card you've just programmed before it goes
into the core simulator.

## What's next

If your phone's ofono exposes `org.ofono.SimManager`'s **authentication**
interface, a future version can run a **GSM/UMTS/AKA authentication challenge**
against the card (RUN GSM ALGORITHM / AUTHENTICATE) and show the response and
derived `Kc`/`RES` — useful for checking a test card's keys end-to-end without
a reader. The **D-Bus interfaces** page already tells you, per modem, whether
that interface is present on your device.

## Build

Needs the Sailfish SDK, or just Docker and the community platform-SDK image
(no SDK install):

```sh
./build-rpm.sh aarch64      # 2026 Jolla and other 64-bit devices
./build-rpm.sh armv7hl      # older 32-bit devices
# RPM lands in RPMS/
```

Install and run:

```sh
scp RPMS/simreader-*.aarch64.rpm defaultuser@<phone>:
ssh defaultuser@<phone> 'devel-su pkcon install-local -y simreader-*.aarch64.rpm'
```

It reads the system bus, so it ships with Sailjail sandboxing disabled
(`simreader.desktop`), like NR Mode. It's a personal tool, not Harbour-bound.

## Test

```sh
tests/run-tests.sh
```

Exercises the decoder directly and runs the D-Bus backend against a small C++
**fake ofono** on a private system bus (normal SIM, no SIM, PIN-locked, dual
modem, and a live card-insertion `PropertyChanged` update). With the SDK on
`PATH` it builds for the i486 target and runs there; otherwise it re-runs
itself inside the Docker image.

## Notes

- by **Valatalo** · [more from me](https://openrepos.net/user/19764/programs)
- This app has been created using AI generated code (Claude code).
