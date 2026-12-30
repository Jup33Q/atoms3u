defmodule Grove.RollerCAN.RGBServer do
  @moduledoc "Runs RollerCAN LED color and blink state without owning I2C or a motor session."
  use GenServer

  @doc "Starts the RollerCAN RGB state machine."
  def start do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @impl true
  def init(_) do
    {:ok, %{timer: nil, remaining: 0, milliseconds: 0, color: {0, 24, 0}, lit: false}}
  end

  @impl true
  def handle_call({:set, color}, _from, state) do
    cancel_timer(state.timer)
    {:reply, write(color), %{state | timer: nil, remaining: 0, lit: false}}
  end

  def handle_call({:blink, count, milliseconds, color}, _from, state)
      when is_integer(count) and count > 0 and is_integer(milliseconds) and milliseconds > 0 do
    cancel_timer(state.timer)

    new_state = %{
      state
      | timer: nil,
        remaining: count,
        milliseconds: milliseconds,
        color: color,
        lit: false
    }

    {:reply, :ok, schedule_blink(new_state)}
  end

  def handle_call(:off, _from, state) do
    cancel_timer(state.timer)
    {:reply, write({0, 0, 0}), %{state | timer: nil, remaining: 0, lit: false}}
  end

  def handle_call(_, _from, state), do: {:reply, {:error, :unknown_request}, state}

  @impl true
  def handle_info({:blink, ref}, %{timer: {ref, _}} = state) do
    cond do
      state.remaining == 0 ->
        write({0, 0, 0})
        {:noreply, %{state | timer: nil, lit: false}}

      state.lit ->
        write({0, 0, 0})

        {:noreply,
         schedule_blink(%{state | timer: nil, remaining: state.remaining - 1, lit: false})}

      true ->
        write(state.color)
        {:noreply, schedule_blink(%{state | timer: nil, lit: true})}
    end
  end

  def handle_info(_, state), do: {:noreply, state}

  @impl true
  def terminate(_, state) do
    cancel_timer(state.timer)
    write({0, 0, 0})
    :ok
  end

  defp schedule_blink(state) do
    ref = make_ref()
    timer = Process.send_after(self(), {:blink, ref}, state.milliseconds)
    %{state | timer: {ref, timer}}
  end

  defp cancel_timer(nil), do: :ok
  defp cancel_timer({_ref, timer}), do: Process.cancel_timer(timer)

  defp write(color) do
    GenServer.call(Grove.RollerCANServer, {:rgb_write, color})
  end
end
