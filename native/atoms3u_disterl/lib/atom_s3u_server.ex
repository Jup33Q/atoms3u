defmodule AtomS3UServer do
  @moduledoc "Supervises RollerCAN, RollerCAN RGB, and onboard RGB workers with one-for-one isolation."
  use Supervisor

  @doc "Starts the board service supervisor."
  def start do
    Supervisor.start_link(__MODULE__, [], name: __MODULE__)
  end

  @impl true
  def init(_) do
    children = [
      %{
        id: Grove.RollerCANServer,
        start: {Grove.RollerCANServer, :start, []},
        restart: :permanent,
        shutdown: 2000,
        type: :worker
      },
      %{
        id: Grove.RollerCAN.RGBServer,
        start: {Grove.RollerCAN.RGBServer, :start, []},
        restart: :permanent,
        shutdown: 2000,
        type: :worker
      },
      %{
        id: RGBServer,
        start: {RGBServer, :start, []},
        restart: :permanent,
        shutdown: 2000,
        type: :worker
      }
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
