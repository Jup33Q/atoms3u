defmodule RGBServer do
  @moduledoc "Owns the onboard WS2812 SPI resource and one blink timer."
  use GenServer

  @doc "Starts the onboard RGB state machine without opening SPI."
  def start do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @impl true
  def init(_) do
    {:ok, %{spi: nil, timer: nil, remaining: 0, milliseconds: 0, color: {0, 24, 0}, lit: false}}
  end

  @impl true
  def handle_call({:set, color}, _from, state) do
    cancel_timer(state.timer)
    {reply, new_state} = with_spi(state, fn spi -> :atoms3u_led.set(spi, color) end)
    {:reply, reply, %{new_state | timer: nil, remaining: 0, lit: false}}
  end

  def handle_call({:blink, count, milliseconds}, _from, state)
      when is_integer(count) and count > 0 and is_integer(milliseconds) and milliseconds > 0 do
    start_blink(count, milliseconds, state.color, state)
  end

  def handle_call({:blink, count, milliseconds, color}, _from, state)
      when is_integer(count) and count > 0 and is_integer(milliseconds) and milliseconds > 0 do
    start_blink(count, milliseconds, color, state)
  end

  def handle_call(:off, _from, state) do
    cancel_timer(state.timer)
    {reply, new_state} = with_spi(state, fn spi -> :atoms3u_led.off(spi) end)
    {:reply, reply, %{new_state | timer: nil, remaining: 0, lit: false}}
  end

  def handle_call(_, _from, state), do: {:reply, {:error, :unknown_request}, state}

  @impl true
  def handle_info(:blink, state) do
    cond do
      state.remaining == 0 ->
        {_, new_state} = with_spi(state, fn spi -> :atoms3u_led.off(spi) end)
        {:noreply, %{new_state | timer: nil, lit: false}}

      state.lit ->
        {_, new_state} = with_spi(state, fn spi -> :atoms3u_led.off(spi) end)

        {:noreply,
         schedule_blink(%{new_state | timer: nil, remaining: state.remaining - 1, lit: false})}

      true ->
        {_, new_state} = with_spi(state, fn spi -> :atoms3u_led.set(spi, state.color) end)
        {:noreply, schedule_blink(%{new_state | timer: nil, lit: true})}
    end
  end

  def handle_info(_, state), do: {:noreply, state}

  @impl true
  def terminate(_, state) do
    cancel_timer(state.timer)

    if state.spi do
      try do
        :atoms3u_led.off(state.spi)
      catch
        _, _ -> :ok
      end
    end

    :ok
  end

  defp start_blink(count, milliseconds, color, state) do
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

  defp schedule_blink(state) do
    %{state | timer: Process.send_after(self(), :blink, state.milliseconds)}
  end

  defp cancel_timer(nil), do: :ok
  defp cancel_timer(timer), do: Process.cancel_timer(timer)

  defp with_spi(%{spi: nil} = state, fun) do
    try do
      spi = :atoms3u_led.open()
      {fun.(spi), %{state | spi: spi}}
    catch
      kind, reason -> {{kind, reason}, state}
    end
  end

  defp with_spi(%{spi: spi} = state, fun) do
    try do
      {fun.(spi), state}
    catch
      kind, reason -> {{kind, reason}, state}
    end
  end
end
