# AtomS3U

AtomS3U is an integrated Livebook, distributed Erlang, and AtomVM control package for the AtomS3U board and M5Stack RollerCAN. It includes the Livebook client, board-side firmware source, Raspberry Pi deployment instructions, and a sectioned executable notebook.

The companion [Wave](https://github.com/Jup33Q/wave) package provides deterministic scalar and RGB waveform sampling. AtomS3U owns scheduling, network sessions, hardware transactions, and safety lifecycles.

## Architecture

* `AtomS3U.RollerCAN` controls the motor through a 750 ms heartbeat and an independent 3500 ms board watchdog.
* `AtomS3U.RollerCAN.RGB` controls the RollerCAN device LEDs without a motor session.
* `AtomS3U.RGB` controls the separate AtomS3U onboard WS2812 LED.
* `Grove.RollerCANServer` exclusively owns RollerCAN I2C on the board.
* `AtomS3UServer` supervises motor, RollerCAN RGB, and onboard RGB workers with one-for-one isolation.

Motor wave playback enables real motion. Confirm mechanical and power safety before calling `enable` or `AtomS3U.RollerCAN.wave/1`.

## Installation

```elixir
def deps do
  [{:atoms3u, "~> 0.1.0"}]
end
```

For a checkout before the Hex release:

```sh
git clone https://github.com/Jup33Q/wave.git
git clone https://github.com/Jup33Q/atoms3u.git
cd atoms3u
WAVE_PATH=../wave mix deps.get
WAVE_PATH=../wave mix test
```

`WAVE_PATH` is a development override. Published packages use the Hex dependency `{:wave, "~> 0.1.0"}`.

## Livebook

Open [`livebook/atoms3u_wave_demo.livemd`](livebook/atoms3u_wave_demo.livemd) in Livebook. It contains installation, network setup, safety notes, both RGB targets, pure waves, modulated and composed waves, motor playback, synchronized playback, and cleanup.

The verified network uses `atoms3u@YOURIP`, cookie `AtomVM`, and long names. Edit `AtomS3U.Connection` for another network. RGB calls restore node connectivity automatically; motor control additionally requires a fresh session.

## Repository layout

```text
lib/                       Livebook and distributed Erlang client
native/atoms3u_disterl/    AtomVM firmware project
livebook/                  Executable notebook with Markdown sections
guides/raspberry_pi.md    Pi build, flash, diagnostics, and proxy setup
guides/ai_workflow.md     AI documentation map, plans, and reusable prompts
```

See [Raspberry Pi Build and Deployment](guides/raspberry_pi.md) before compiling or flashing the firmware. Wi-Fi credentials are placeholders in the public source and must be supplied locally.

## Verification

```sh
WAVE_PATH=../wave mix format --check-formatted
WAVE_PATH=../wave mix test
WAVE_PATH=../wave mix docs
mix hex.build
```

The AtomVM project has its own toolchain under `native/atoms3u_disterl`; the host package tests do not flash hardware or enable a motor.

## Manual Hex authentication and release

Publishing is intentionally a manual operation because Hex may require account authentication, OAuth, or a six-digit OTP code. If your network uses a proxy, export its real address first:

```sh
export HTTP_PROXY=http://proxy.example:8080
export HTTPS_PROXY=http://proxy.example:8080
export ALL_PROXY=http://proxy.example:8080
export NO_PROXY=localhost,127.0.0.1,YOUR_NETWORK/24
mix hex.user auth
```

Publish Wave first, then AtomS3U:

```sh
cd /path/to/wave
mix hex.publish

cd /path/to/atoms3u
mix hex.publish
```

Review the package contents and confirm interactively. Do not use `--yes` when an OTP prompt is expected. After Wave is publicly available, run the AtomS3U checks without `WAVE_PATH` to verify the released dependency path.

## License

Apache License 2.0.
