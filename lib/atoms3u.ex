defmodule AtomS3U do
  @moduledoc """
  Compatibility facade for motor and onboard LED controls.

  Prefer `AtomS3U.RollerCAN.RGB` for RollerCAN device LEDs and `AtomS3U.RGB`
  for the AtomS3U onboard WS2812 LED.
  """

  alias AtomS3U.{RGB, RollerCAN}

  @doc "Delegates to `AtomS3U.RollerCAN.connect/0`."
  defdelegate connect(), to: RollerCAN
  @doc "Delegates to `AtomS3U.RollerCAN.disconnect/0`."
  defdelegate disconnect(), to: RollerCAN
  @doc "Delegates to `AtomS3U.RollerCAN.status/0`."
  defdelegate status(), to: RollerCAN
  @doc "Delegates to `AtomS3U.RollerCAN.set_speed/1`."
  defdelegate set_speed(rpm), to: RollerCAN
  @doc "Delegates to `AtomS3U.RollerCAN.set_mode/1`."
  defdelegate set_mode(mode), to: RollerCAN
  @doc "Delegates to `AtomS3U.RollerCAN.enable/0`."
  defdelegate enable(), to: RollerCAN
  @doc "Enables output or accepts a duration in milliseconds."
  defdelegate enable(result_or_duration), to: RollerCAN
  @doc "Enables output for a duration after a successful piped operation."
  defdelegate enable(result, duration_ms), to: RollerCAN
  @doc "Delegates to `AtomS3U.RollerCAN.disable/0`."
  defdelegate disable(), to: RollerCAN
  @doc "Delegates to `AtomS3U.RollerCAN.stop/0`."
  defdelegate stop(), to: RollerCAN

  @doc "Returns the onboard RGB named color table."
  defdelegate colors(), to: RGB
  @doc "Sets the onboard RGB color."
  defdelegate rgb_set(color), to: RGB, as: :set
  @doc "Sets explicit onboard RGB channels."
  defdelegate rgb_set(r, g, b), to: RGB, as: :set
  @doc "Starts the default onboard RGB blink."
  defdelegate rgb_blink(), to: RGB, as: :blink
  @doc "Blinks the onboard RGB LED."
  defdelegate rgb_blink(color_or_count), to: RGB, as: :blink
  @doc "Blinks the onboard RGB LED with a custom half-period or color list."
  defdelegate rgb_blink(count_or_colors, milliseconds), to: RGB, as: :blink
  @doc "Blinks an onboard RGB color with explicit count and half-period."
  defdelegate rgb_blink(count, milliseconds, color), to: RGB, as: :blink
  @doc "Turns off the onboard RGB LED."
  defdelegate rgb_off(), to: RGB, as: :off
end
