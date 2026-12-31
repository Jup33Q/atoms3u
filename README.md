# AtomS3U

AtomS3U controls the AtomS3U onboard RGB LED and M5Stack RollerCAN motor from Livebook through distributed Erlang. Scalar and RGB waveform sampling is provided by [Wave](https://hex.pm/packages/wave).

## Installation

```elixir
def deps do
  [{:atoms3u, "~> 0.1.0"}]
end
```

## Hardware configuration

The board-side firmware requires **AtomVM** on the AtomS3U ESP32-S3. The verified firmware target is AtomVM `v0.7.0-beta.0` with Elixir support. AtomVM runs the board-side servers; the host Elixir package does not replace this dependency.

Configure the board and host with the same distributed Erlang node address and cookie. Public examples use placeholders such as `atoms3u@YOURIP`; replace them with your local values. Wi-Fi credentials in `native/atoms3u_disterl/lib/epmd_disterl.erl` must also be supplied locally.

See [Raspberry Pi Build and Deployment](guides/raspberry_pi.md) for AtomVM firmware building, flashing, and network diagnostics. Open [`livebook/atoms3u_wave_demo.livemd`](livebook/atoms3u_wave_demo.livemd) for executable examples.

Motor wave playback enables real motion. Confirm mechanical and power safety before enabling output.

## RGB functions

`AtomS3U.RGB` controls the onboard WS2812 LED without opening a motor session.

```elixir
AtomS3U.RGB.set(:red)
AtomS3U.RGB.set(16)
AtomS3U.RGB.set(0, 0, 32)
AtomS3U.RGB.blink(6, 200, :purple)
AtomS3U.RGB.wave(%Wave.Cycles{min: 0, max: 64, period: 1_500, duration: 5_000})
AtomS3U.RGB.off()
```

`AtomS3U.RollerCAN.RGB` provides the corresponding controls for the RollerCAN device LEDs.

```elixir
AtomS3U.RollerCAN.RGB.set(:white)
AtomS3U.RollerCAN.RGB.blink(6, 200, :purple)
AtomS3U.RollerCAN.RGB.off()
```

## Motor functions

```elixir
:ok = AtomS3U.RollerCAN.connect()
AtomS3U.RollerCAN.set_speed(100)
AtomS3U.RollerCAN.enable(1_000)
AtomS3U.RollerCAN.status()
AtomS3U.RollerCAN.disable()
AtomS3U.RollerCAN.stop()
```

`set_mode/1` accepts `1` for speed, `2` for position, `3` for current, and `4` for encoder mode. `wave/1` starts validated scalar waveform playback and enables motor output.

## License

Apache License 2.0.
