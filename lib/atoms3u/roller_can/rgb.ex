defmodule AtomS3U.RollerCAN.RGB do
  @moduledoc "Controls the RollerCAN device LEDs through its I2C owner without using a motor session."

  alias AtomS3U.Connection

  @colors %{
    red: {32, 0, 0},
    green: {0, 32, 0},
    blue: {0, 0, 32},
    white: {32, 32, 32},
    yellow: {32, 32, 0},
    cyan: {0, 32, 32},
    purple: {32, 0, 32},
    orange: {32, 12, 0},
    off: {0, 0, 0}
  }

  @doc "Returns the named color table."
  def colors, do: @colors

  @doc "Sets a named color, a grayscale integer, or an `{r, g, b}` tuple."
  def set(color) when is_atom(color), do: set(Map.fetch!(@colors, color))
  def set(value) when is_integer(value) and value in 0..255, do: set({value, value, value})

  def set({r, g, b}) when r in 0..255 and g in 0..255 and b in 0..255 do
    stop_wave()

    with :ok <- Connection.ensure_connected() do
      GenServer.call(Connection.roller_rgb(), {:set, {r, g, b}})
    end
  end

  @doc "Sets explicit red, green, and blue channels."
  def set(r, g, b), do: set({r, g, b})

  @doc "Blinks a color or recursively plays a color list using board-side timers."
  def blink, do: blink(:green)
  def blink(color) when is_atom(color), do: blink(6, 200, color)
  def blink(colors) when is_list(colors), do: blink(colors, 200)
  def blink(count) when is_integer(count), do: blink(count, 200, :green)
  def blink(count, milliseconds) when is_integer(count), do: blink(count, milliseconds, :green)
  def blink([], _milliseconds), do: :ok

  def blink([color | rest], milliseconds) do
    with :ok <- blink(1, milliseconds, color) do
      Process.sleep(milliseconds * 2)
      blink(rest, milliseconds)
    end
  end

  def blink(count, milliseconds, color) when is_atom(color) do
    blink(count, milliseconds, Map.fetch!(@colors, color))
  end

  def blink(count, milliseconds, value) when is_integer(value) and value in 0..255 do
    blink(count, milliseconds, {value, value, value})
  end

  def blink(count, milliseconds, {r, g, b})
      when r in 0..255 and g in 0..255 and b in 0..255 do
    stop_wave()

    with :ok <- Connection.ensure_connected() do
      GenServer.call(Connection.roller_rgb(), {:blink, count, milliseconds, {r, g, b}})
    end
  end

  @doc "Plays a scalar grayscale or `Wave.RGB` wave with clamp, loop, or cycle overflow handling."
  def wave(wave, overflow \\ :clamp) when overflow in [:clamp, :loop, :cycle] do
    stop_wave()

    with {:ok, wave} <- build_wave(wave),
         :ok <- Connection.ensure_connected(),
         {:ok, _pid} <- AtomS3U.RollerCAN.RGB.WaveRunner.start(wave, overflow) do
      :ok
    end
  end

  @doc "Stops the active wave and turns off the LEDs."
  def stop_wave do
    case Process.whereis(AtomS3U.RollerCAN.RGB.WaveRunner) do
      nil -> :ok
      _pid -> GenServer.stop(AtomS3U.RollerCAN.RGB.WaveRunner, :normal)
    end
  end

  @doc "Stops animations and turns off the LEDs."
  def off do
    stop_wave()

    with :ok <- Connection.ensure_connected() do
      GenServer.call(Connection.roller_rgb(), :off)
    end
  end

  defp build_wave(:saw), do: Wave.build(%Wave.Saw{min: 0, max: 255})
  defp build_wave(:square), do: Wave.build(%Wave.Square{min: 0, max: 255})
  defp build_wave(:cycles), do: Wave.build(%Wave.Cycles{min: 0, max: 255})
  defp build_wave(:phaser), do: Wave.build(%Wave.Phaser{min: 0, max: 255})
  defp build_wave(%Wave.RGB{} = wave), do: Wave.build_rgb(wave)
  defp build_wave(wave), do: Wave.build(wave)
end
