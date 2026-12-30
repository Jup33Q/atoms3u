defmodule AtomS3U.RollerCAN.RGB.WaveRunner do
  @moduledoc "Runs one RollerCAN RGB wave and turns off the LEDs on exit."
  use GenServer

  @tick_ms 50

  @doc "Starts the named RollerCAN RGB wave runner."
  def start(wave, overflow) do
    GenServer.start(__MODULE__, {wave, overflow}, name: __MODULE__)
  end

  @impl true
  def init({wave, overflow}) do
    started_at = System.monotonic_time(:millisecond)
    state = %{wave: wave, overflow: overflow, started_at: started_at, timer: nil}

    case write(state, 0) do
      :ok -> {:ok, state, {:continue, :tick}}
      error -> {:stop, error}
    end
  end

  @impl true
  def handle_continue(:tick, state), do: tick(state)

  @impl true
  def handle_info(:tick, state), do: tick(state)

  @impl true
  def terminate(_, state) do
    if state.timer, do: Process.cancel_timer(state.timer)
    set({0, 0, 0})
    :ok
  end

  defp tick(state) do
    elapsed = System.monotonic_time(:millisecond) - state.started_at

    if elapsed >= state.wave.duration do
      {:stop, :normal, state}
    else
      case write(state, elapsed) do
        :ok ->
          timer = Process.send_after(self(), :tick, @tick_ms)
          {:noreply, %{state | timer: timer}}

        error ->
          {:stop, error, state}
      end
    end
  end

  defp write(state, elapsed) do
    case Wave.sample(state.wave, elapsed) do
      {r, g, b} ->
        set({bound(r, state.overflow), bound(g, state.overflow), bound(b, state.overflow)})

      value ->
        gray = bound(value, state.overflow)
        set({gray, gray, gray})
    end
  end

  defp bound(value, overflow), do: Wave.bound(value, overflow)

  defp set(color) do
    GenServer.call(AtomS3U.Connection.roller_rgb(), {:set, color})
  catch
    :exit, reason -> {:error, reason}
  end
end
