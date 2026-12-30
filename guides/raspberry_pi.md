# Raspberry Pi Build and Deployment

## Architecture

The Raspberry Pi builds and flashes the AtomVM application and provides serial
diagnostics. It does not host an Erlang node or a GenServer in the control path.
The runtime path is Mac Livebook, Wi-Fi distributed Erlang, then the AtomS3U node.

The verified target is AtomVM `v0.7.0-beta.0` for ESP32-S3 with Elixir support.
The application AVM is flashed at offset `0x250000`.

## Prepare the source

Copy `native/atoms3u_disterl` to `~/avm-dl/atoms3u_disterl` on the Pi. Before
building, edit `lib/epmd_disterl.erl` and replace `YOUR_WIFI_SSID` and
`YOUR_WIFI_PASSWORD`. Keep real credentials out of Git commits.

The AtomS3U USB device is expected at `/dev/atoms3u`. A persistent symlink can
identify the board by its USB serial metadata. The verified board MAC address is
`YOUR_BOARD_MAC`.

## Build and package

```sh
ssh nerves@YOURIP
export PATH="$HOME/.asdf/bin:$HOME/.asdf/shims:$PATH"
cd ~/avm-dl/atoms3u_disterl
mix deps.get
erlc -o _build/dev/lib/atoms3u_disterl/ebin \
  lib/epmd_disterl.erl lib/atoms3u_led.erl
mix compile
mix atomvm.packbeam
```

Mix compiles the Elixir files and `atomvm.packbeam` packages the resulting BEAM
files. Do not maintain a manual AVM module list. Confirm that the archive contains
`Elixir.Grove.RollerCANServer.beam`, `Elixir.Grove.RollerCAN.RGBServer.beam`,
`Elixir.RGBServer.beam`, `Elixir.AtomS3UServer.beam`, and `epmd_disterl.beam`.

## Flash

```sh
~/avm-tools/bin/esptool.py \
  --chip esp32s3 --port /dev/atoms3u --baud 921600 \
  write-flash 0x250000 atoms3u_disterl.avm
```

Flashing resets the board. The RollerCAN supervisor initializes with motor output
disabled. After Wi-Fi starts, the expected node is
`atoms3u@YOURIP` with cookie `AtomVM` and long names.

## Diagnostics

Use ping only to check network reachability. Distribution health also requires
TCP port 4369 and the AtomVM node. Query the registered node from another
long-named Erlang node:

```elixir
:net_adm.names(~c"YOURIP")
```

Do not send empty connections or nonstandard packets to port 4369. Serial logs
can distinguish Wi-Fi failures from epmd or net_kernel failures. If Wi-Fi is
already started, `network:wait_for_sta/2` can return `already_started`; the
included recovery code accepts this state and resumes distribution.

## Proxy and package downloads

If the Pi requires an HTTP proxy, configure it before `mix deps.get` or Git
operations. Use the actual proxy address for your network:

```sh
export HTTP_PROXY=http://proxy.example:8080
export HTTPS_PROXY=http://proxy.example:8080
export ALL_PROXY=http://proxy.example:8080
export NO_PROXY=localhost,127.0.0.1,YOUR_NETWORK/24
```

Keep local device addresses out of the proxy path. If GitHub or Hex access fails,
verify proxy reachability and DNS before changing the firmware or build files.
