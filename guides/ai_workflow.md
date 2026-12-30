# AI Development Workflow

## Documentation map

An AI coding agent should read documents in this order:

1. `README.md` for architecture, package boundaries, and safety invariants.
2. `livebook/atoms3u_wave_demo.livemd` for executable API examples and expected state.
3. HexDocs module pages for exact public function semantics.
4. `guides/raspberry_pi.md` before building, flashing, or diagnosing hardware.
5. `native/atoms3u_disterl/lib` for board-side ownership and supervision details.

The `wave` repository is the dependency boundary for pure waveform behavior. The
`atoms3u` repository owns network sessions, process lifecycles, RGB hardware, and
motor safety. Do not duplicate waveform algorithms in hardware drivers.

## Implementation plan template

For each new feature, produce and execute a short plan with these stages:

1. **Protocol and constraints:** identify the target hardware, authoritative
   register documentation, value units, safety requirements, and existing owners.
2. **Pure behavior:** define structs, validation, sampling, and boundary behavior
   in Wave. Add deterministic tests before introducing I/O.
3. **Client lifecycle:** use a named single-instance runner when commands must
   replace one another. Specify timer cancellation, duration expiry, disconnect,
   and error behavior.
4. **Board transaction:** keep hardware access in the existing owner. Do not open
   a second I2C or SPI resource and do not put port operations in disterl or RPC.
5. **Documentation:** update module docs, the Livebook example, deployment notes,
   and this workflow when the architecture changes.
6. **Verification:** run formatting, tests, docs, and package builds. Exercise real
   hardware only within the user's authorization and record observed readbacks.
7. **Release:** commit and push both repositories, verify tags and source links,
   then let the user perform Hex authentication and publishing.

## Reusable feature prompt

```text
Continue the AtomS3U/Wave project using the README, HexDocs, and
livebook/atoms3u_wave_demo.livemd as the source of truth.

Feature: [describe the user-visible API and behavior].

First inspect the existing implementation and identify protocol or lifecycle
constraints. Preserve these invariants:
- Grove.RollerCANServer exclusively owns RollerCAN I2C.
- AtomS3U.RGB and AtomS3U.RollerCAN.RGB remain distinct APIs.
- RGB control never opens a motor session or enables motor output.
- Each runner has at most one active timer and new commands replace old work.
- Motor output defaults to zero and the 3500 ms watchdog remains independent.
- Public documentation and HexDocs extras are written in English.

Implement deterministic Wave tests, then client and board changes if required.
Update the Livebook notebook and relevant guides. Run mix format, mix test,
mix docs, and mix hex.build with WAVE_PATH pointing to the local Wave checkout.
Do not enable a real motor without explicit mechanical and power safety approval.
Do not publish to Hex; prepare the release and leave interactive authentication
and publishing to the user.
```

## Reusable debugging prompt

```text
Diagnose [observed failure] in the AtomS3U distributed control path.

Confirm whether the failure is in waveform sampling, the Livebook runner, the
motor session, distributed Erlang, Wi-Fi, or the hardware transaction. Use node
status and serial logs as evidence before changing code. Preserve motor output
zero during diagnosis unless the user explicitly authorizes a motion test.

Report the confirmed cause, the smallest relevant fix, and the verification
performed. Update the Livebook example or deployment guide if the documented
recovery procedure changed.
```

## Reusable release prompt

```text
Prepare Wave and AtomS3U for release without publishing them.

Check that all public documentation and HexDocs extras are English, local and
hardware-backed results are accurately distinguished, Wi-Fi credentials are not
present, versions and source tags match, tests and docs pass, and Hex tarballs
contain the required native and Livebook files. Commit and push both repositories.
Return the exact mix hex.publish commands for manual OAuth/OTP authentication,
including any required HTTP_PROXY, HTTPS_PROXY, ALL_PROXY, and NO_PROXY settings.
```
