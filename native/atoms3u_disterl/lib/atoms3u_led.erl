-module(atoms3u_led).
-moduledoc "Encodes and writes the AtomS3U onboard WS2812 over AtomVM SPI.".

-export([open/0, set/2, blink/3, off/1]).

-doc "Opens the lazily initialized SPI resource.".
open() ->
    spi:open(config()).

set(SPI, {R, G, B}) ->
    write_color(SPI, R, G, B).

blink(_SPI, _Count, _Milliseconds) ->
    {error, use_rgb_server}.

off(SPI) ->
    set(SPI, {0, 0, 0}).

write_color(SPI, R, G, B) ->
    Encoded = encode_bytes([G, R, B], 0),
    Data = <<Encoded:72>>,
    spi:write(SPI, ws2812, #{write_data => Data, read_bits => 0}).

encode_bytes([], Acc) ->
    Acc;
encode_bytes([Byte | Rest], Acc) ->
    encode_bytes(Rest, encode_byte(Byte, 7, Acc)).

encode_byte(_Byte, Shift, Acc) when Shift < 0 ->
    Acc;
encode_byte(Byte, Shift, Acc) ->
    Pattern = case Byte band (1 bsl Shift) of
        0 -> 2#100;
        _ -> 2#110
    end,
    encode_byte(Byte, Shift - 1, Acc * 8 + Pattern).

config() ->
    [
        {bus_config, [{mosi, 35}, {sclk, 17}]},
        {device_config, [{ws2812, [
            {clock_speed_hz, 3200000},
            {mode, 0},
            {cs, 14},
            {address_len_bits, 0},
            {command_len_bits, 0}
        ]}]}
    ].
