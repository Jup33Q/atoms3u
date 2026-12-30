defmodule Grove.RollerCANServer do
  @moduledoc "Owns RollerCAN I2C, motor sessions, RGB register transactions, polling, and the watchdog."
  use GenServer

  @address 0x64
  @watchdog_timeout_ms 3500
  @watchdog_check_ms 250
  @status_poll_ms 200

  @reg_motor_output 0x00
  @reg_mode 0x01
  @reg_stall_release 0x0B
  @reg_sys_state 0x0C
  @reg_error_bits 0x0D
  @reg_rgb 0x30
  @reg_rgb_mode 0x33
  @reg_vin 0x34
  @reg_mcu_temp 0x38
  @reg_encoder 0x3C
  @reg_speed_target 0x40
  @reg_actual_speed 0x60
  @reg_actual_position 0x90
  @reg_current_target 0xB0
  @reg_actual_current 0xC0
  @reg_save 0xF0
  @reg_device_id 0xF4
  @reg_fw_ver 0xFE

  @doc "Starts the singleton RollerCAN hardware owner."
  def start do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @impl true
  def init(_) do
    i2c = :i2c.open(sda: 2, scl: 1, clock_speed_hz: 100_000, peripheral: "i2c0")

    state = %{
      i2c: i2c,
      session: nil,
      last_seen: 0,
      enabled: false,
      watchdog_expired: false,
      last_action: :init
    }

    safe_disable(i2c)
    static = %{device_id: u8(i2c, @reg_device_id), fw_ver: u8(i2c, @reg_fw_ver)}
    state = Map.merge(state, %{static: static, status: %{}})
    schedule_watchdog()
    schedule_status_poll()
    {:ok, state}
  end

  @impl true
  def handle_call({:session_open, session}, _from, state) do
    safe_disable(state.i2c)
    IO.puts("ROLLER_CAN session opened; output disabled")

    {:reply, {:ok, %{watchdog_timeout_ms: @watchdog_timeout_ms}},
     %{state | session: session, last_seen: now_ms(), enabled: false, watchdog_expired: false}}
  end

  def handle_call({:session_heartbeat, session}, _from, state) do
    if valid_session?(session, state) do
      {:reply, :ok, %{state | last_seen: now_ms()}}
    else
      {:reply, {:error, :invalid_session}, state}
    end
  end

  def handle_call(:status, _from, state) do
    reply =
      Map.merge(
        state.static,
        Map.merge(state.status, %{
          session_active: state.session != nil,
          enabled: state.enabled,
          watchdog_expired: state.watchdog_expired,
          watchdog_remaining_ms: watchdog_remaining(state),
          last_action: state.last_action
        })
      )

    {:reply, reply, state}
  end

  def handle_call({:set_speed, session, rpm}, _from, state) when is_integer(rpm) do
    with_session(session, state, :keep, fn i2c ->
      with :ok <- write_u8(i2c, @reg_mode, 1) do
        write_s32(i2c, @reg_speed_target, rpm)
      end
    end)
  end

  def handle_call({:set_current, session, ma}, _from, state) when is_integer(ma) do
    with_session(session, state, :keep, fn i2c ->
      with :ok <- write_u8(i2c, @reg_mode, 3) do
        write_s32(i2c, @reg_current_target, ma)
      end
    end)
  end

  def handle_call({:set_mode, session, mode}, _from, state) when mode in 1..4 do
    with_session(session, state, :keep, fn i2c ->
      write_u8(i2c, @reg_mode, mode)
    end)
  end

  def handle_call({:enable, session}, _from, state) do
    with_session(session, state, true, fn i2c ->
      write_u8(i2c, @reg_motor_output, 1)
    end)
  end

  def handle_call({:disable, session}, _from, state) do
    with_session(session, state, false, fn i2c ->
      write_u8(i2c, @reg_motor_output, 0)
    end)
  end

  def handle_call({:clear_stall, session}, _from, state) do
    with_session(session, state, :keep, fn i2c ->
      write_u8(i2c, @reg_stall_release, 1)
    end)
  end

  def handle_call({:save_params, session}, _from, state) do
    with_session(session, state, :keep, fn i2c ->
      write_u8(i2c, @reg_save, 1)
    end)
  end

  def handle_call(:rgb_read, _from, state) do
    reply =
      try do
        <<b, g, r>> = read_bytes(state.i2c, @reg_rgb, 3)
        {:ok, %{color: {r, g, b}, mode: u8(state.i2c, @reg_rgb_mode)}}
      catch
        kind, reason -> {:error, {kind, reason}}
      end

    {:reply, reply, state}
  end

  def handle_call({:rgb_write, {r, g, b}}, _from, state)
      when r in 0..255 and g in 0..255 and b in 0..255 do
    reply =
      try do
        with :ok <- write_u8(state.i2c, @reg_rgb_mode, 1),
             :ok <- :i2c.write_bytes(state.i2c, @address, @reg_rgb, <<b, g, r>>) do
          :ok
        end
      catch
        kind, reason -> {:error, {kind, reason}}
      end

    {:reply, reply, state}
  end

  def handle_call({:session_close, session}, _from, state) do
    if valid_session?(session, state) do
      safe_disable(state.i2c)
      {:reply, :ok, %{state | session: nil, enabled: false}}
    else
      {:reply, {:error, :invalid_session}, state}
    end
  end

  def handle_call(:emergency_stop, _from, state) do
    safe_disable(state.i2c)
    {:reply, :ok, %{state | session: nil, enabled: false}}
  end

  def handle_call(_, _from, state) do
    {:reply, {:error, :unknown_request}, state}
  end

  @impl true
  def handle_info(:watchdog, state) do
    new_state =
      if state.session != nil and watchdog_remaining(state) <= 0 do
        safe_disable(state.i2c)
        IO.puts("ROLLER_CAN watchdog expired; output disabled")
        %{state | session: nil, enabled: false, watchdog_expired: true}
      else
        state
      end

    schedule_watchdog()
    {:noreply, new_state}
  end

  def handle_info(:status_poll, state) do
    status =
      try do
        read_status(state.i2c)
      catch
        kind, reason -> %{last_error: {kind, reason}}
      end

    schedule_status_poll()
    {:noreply, %{state | status: status}}
  end

  def handle_info(_, state), do: {:noreply, state}

  @impl true
  def terminate(_, state) do
    safe_disable(state.i2c)
    :ok
  end

  defp with_session(session, state, enable_state, fun) do
    if valid_session?(session, state) do
      result =
        try do
          fun.(state.i2c)
        catch
          kind, reason -> {kind, reason}
        end

      case result do
        :ok ->
          enabled = if enable_state == :keep, do: state.enabled, else: enable_state

          last_action =
            case enable_state do
              true -> :enable
              false -> :disable
              :keep -> state.last_action
            end

          {:reply, :ok,
           %{state | last_seen: now_ms(), enabled: enabled, last_action: last_action}}

        error ->
          safe_disable(state.i2c)
          {:reply, error, %{state | enabled: false, last_action: {:error, error}}}
      end
    else
      {:reply, {:error, :invalid_session}, state}
    end
  end

  defp valid_session?(session, state) do
    state.session != nil and state.session == session and watchdog_remaining(state) > 0
  end

  defp watchdog_remaining(%{session: nil}), do: 0

  defp watchdog_remaining(state) do
    @watchdog_timeout_ms - (now_ms() - state.last_seen)
  end

  defp schedule_watchdog do
    Process.send_after(self(), :watchdog, @watchdog_check_ms)
  end

  defp schedule_status_poll do
    Process.send_after(self(), :status_poll, @status_poll_ms)
  end

  defp now_ms, do: System.monotonic_time(:millisecond)

  defp safe_disable(i2c) do
    try do
      write_u8(i2c, @reg_motor_output, 0)
    catch
      _, _ -> :ok
    end

    :ok
  end

  defp read_status(i2c) do
    %{
      sys_state: u8(i2c, @reg_sys_state),
      error_bits: u8(i2c, @reg_error_bits),
      motor_output: u8(i2c, @reg_motor_output),
      mode: u8(i2c, @reg_mode),
      vin_v: s32(i2c, @reg_vin) / 100,
      mcu_temp_c: s32(i2c, @reg_mcu_temp),
      encoder: s32(i2c, @reg_encoder),
      speed_rpm: s32(i2c, @reg_actual_speed),
      position_deg: s32(i2c, @reg_actual_position) / 100,
      current_ma: s32(i2c, @reg_actual_current)
    }
  end

  defp u8(i2c, register) do
    case :i2c.read_bytes(i2c, @address, register, 1) do
      {:ok, <<value>>} -> value
      {:error, reason} -> throw({:i2c_read, register, reason})
      other -> throw({:i2c_read, register, other})
    end
  end

  defp read_bytes(i2c, register, count) do
    case :i2c.read_bytes(i2c, @address, register, count) do
      {:ok, bytes} when byte_size(bytes) == count -> bytes
      {:error, reason} -> throw({:i2c_read, register, reason})
      other -> throw({:i2c_read, register, other})
    end
  end

  defp s32(i2c, register) do
    case :i2c.read_bytes(i2c, @address, register, 4) do
      {:ok, <<value::little-signed-32>>} -> value
      {:error, reason} -> throw({:i2c_read, register, reason})
      other -> throw({:i2c_read, register, other})
    end
  end

  defp write_u8(i2c, register, value) do
    :i2c.write_bytes(i2c, @address, register, <<value>>)
  end

  defp write_s32(i2c, register, value) do
    :i2c.write_bytes(i2c, @address, register, <<value::little-signed-32>>)
  end
end
