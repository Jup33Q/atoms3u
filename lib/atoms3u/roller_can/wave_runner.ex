defmodule AtomS3U.RollerCAN.WaveRunner do
  @moduledoc "Runs one motor wave, updates speed every 50 ms, and disables output on exit."
  use GenServer

  @tick_ms 50

  @doc "Starts the named motor wave runner."
  def start(wave) do
    GenServer.start(__MODULE__, wave, name: __MODULE__)
  end

  @impl true
  def init(wave) do
    started_at = System.monotonic_time(:millisecond)

    with :ok <- AtomS3U.RollerCAN.set_speed(Wave.sample(wave, 0)),
         :ok <- AtomS3U.RollerCAN.enable() do
      {:ok, %{wave: wave, started_at: started_at, timer: nil}, {:continue, :tick}}
    else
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

    try do
      AtomS3U.RollerCAN.disable()
    catch
      :exit, _ -> :ok
    end

    :ok
  end

  defp tick(state) do
    elapsed = System.monotonic_time(:millisecond) - state.started_at

    if elapsed >= state.wave.duration do
      {:stop, :normal, state}
    else
      case AtomS3U.RollerCAN.set_speed(Wave.sample(state.wave, elapsed)) do
        :ok ->
          timer = Process.send_after(self(), :tick, @tick_ms)
          {:noreply, %{state | timer: timer}}

        error ->
          {:stop, error, state}
      end
    end
  end
end
