defmodule AtomS3U.Connection do
  @moduledoc """
  Owns the distributed Erlang connection and the RollerCAN motor-control session.

  RGB calls use only `ensure_connected/0`; motor calls additionally require the
  heartbeat-backed session established by `connect/0`.
  """

  @target :"atoms3u@YOURIP"
  @cookie :AtomVM
  @heartbeat_ms 750

  @doc "Returns the configured AtomS3U node name."
  def target, do: @target

  @doc false
  def roller, do: {Grove.RollerCANServer, @target}

  @doc false
  def rgb, do: {RGBServer, @target}

  @doc false
  def roller_rgb, do: {Grove.RollerCAN.RGBServer, @target}

  @doc "Connects to AtomS3U, opens a stopped motor session, and starts its 750 ms heartbeat."
  def connect do
    stop_heartbeat()
    :ok = ensure_connected()
    session = open_session()
    :persistent_term.put({__MODULE__, :heartbeat}, start_heartbeat(session))
    :ok
  end

  @doc "Stops the heartbeat and disconnects from AtomS3U; the board watchdog disables the motor."
  def disconnect do
    stop_heartbeat()
    Node.disconnect(@target)
  end

  @doc "Attempts to restore the node connection without opening a motor session."
  def ensure_connected do
    Node.set_cookie(@target, @cookie)

    if Node.connect(@target) do
      :ok
    else
      {:error, :disconnected}
    end
  end

  @doc "Returns the current motor session or raises when `connect/0` has not established one."
  def session do
    case :persistent_term.get({__MODULE__, :session}, nil) do
      nil -> raise "AtomS3U is not connected; call AtomS3U.connect() first"
      session -> session
    end
  end

  @doc "Stops the current heartbeat process, if present."
  def stop_heartbeat do
    case :persistent_term.get({__MODULE__, :heartbeat}, nil) do
      nil ->
        :ok

      pid when is_pid(pid) ->
        send(pid, :stop)
        :persistent_term.erase({__MODULE__, :heartbeat})
    end

    :ok
  end

  defp open_session do
    session = make_ref()

    {:ok, %{watchdog_timeout_ms: 3500}} =
      GenServer.call(roller(), {:session_open, session}, 2000)

    :persistent_term.put({__MODULE__, :session}, session)
    session
  end

  defp start_heartbeat(session) do
    target = @target
    roller = roller()

    spawn(fn ->
      heartbeat = fn heartbeat, current_session ->
        receive do
          :stop ->
            :ok
        after
          @heartbeat_ms ->
            if target not in Node.list() do
              Node.set_cookie(target, @cookie)
              Node.connect(target)
            end

            if target in Node.list() do
              try do
                GenServer.call(roller, {:session_heartbeat, current_session}, 1000)
              catch
                :exit, _ -> :ok
              end
            end

            heartbeat.(heartbeat, current_session)
        end
      end

      heartbeat.(heartbeat, session)
    end)
  end
end
