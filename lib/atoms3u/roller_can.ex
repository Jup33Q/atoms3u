defmodule AtomS3U.RollerCAN do
  @moduledoc """
  Controls a RollerCAN motor through the session and watchdog safety protocol.

  Speed values use the firmware's signed 32-bit protocol units. Wave playback
  opens a fresh session and enables output; use it only after confirming that
  the mechanics and power supply are safe.
  """

  alias AtomS3U.Connection

  @doc "Opens a stopped motor-control session and starts the heartbeat."
  def connect do
    cancel_scheduled_stop()
    Connection.connect()
  end

  @doc "Stops waveform playback and disconnects; the board watchdog provides final protection."
  def disconnect do
    stop_wave()
    cancel_scheduled_stop()
    Connection.disconnect()
  end

  @doc "Returns the latest cached motor, session, and watchdog status."
  def status, do: GenServer.call(Connection.roller(), :status)

  @doc "Sets the speed target without enabling output; numeric input is rounded to protocol units."
  def set_speed(rpm) when is_number(rpm) do
    GenServer.call(Connection.roller(), {:set_speed, Connection.session(), round(rpm)})
  end

  @doc "Sets control mode 1 (speed), 2 (position), 3 (current), or 4 (encoder)."
  def set_mode(mode) when mode in 1..4 do
    GenServer.call(Connection.roller(), {:set_mode, Connection.session(), mode})
  end

  @doc "Enables motor output immediately or for a bounded duration in milliseconds."
  def enable do
    GenServer.call(Connection.roller(), {:enable, Connection.session()})
  end

  def enable(:ok), do: enable()
  def enable({:error, _reason} = error), do: error

  def enable(duration_ms) when is_integer(duration_ms) and duration_ms > 0 do
    with :ok <- enable() do
      cancel_scheduled_stop()
      {:ok, timer} = :timer.apply_after(duration_ms, __MODULE__, :disable, [])
      :persistent_term.put({__MODULE__, :stop_timer}, timer)
      :ok
    end
  end

  @doc "Enables output for a duration after a successful piped operation."
  def enable(:ok, duration_ms), do: enable(duration_ms)
  def enable({:error, _reason} = error, _duration_ms), do: error

  @doc "Disables motor output while retaining the current session."
  def disable do
    cancel_scheduled_stop()
    GenServer.call(Connection.roller(), {:disable, Connection.session()})
  end

  @doc "Starts a validated scalar wave, replacing any previous wave and enabling motor output."
  def wave(wave) do
    stop_wave()
    cancel_scheduled_stop()

    with {:ok, wave} <- Wave.build(wave),
         :ok <- Connection.connect(),
         {:ok, _pid} <- AtomS3U.RollerCAN.WaveRunner.start(wave) do
      :ok
    end
  end

  @doc "Stops the active motor wave and disables output."
  def stop_wave do
    case Process.whereis(AtomS3U.RollerCAN.WaveRunner) do
      nil -> :ok
      _pid -> GenServer.stop(AtomS3U.RollerCAN.WaveRunner, :normal)
    end
  end

  @doc "Stops all waves, disables output, closes the session, and stops the heartbeat."
  def stop do
    stop_wave()
    Connection.stop_heartbeat()
    cancel_scheduled_stop()
    GenServer.call(Connection.roller(), :emergency_stop)
  end

  defp cancel_scheduled_stop do
    case :persistent_term.get({__MODULE__, :stop_timer}, nil) do
      nil ->
        :ok

      timer ->
        :timer.cancel(timer)
        :persistent_term.erase({__MODULE__, :stop_timer})
    end

    :ok
  end
end
