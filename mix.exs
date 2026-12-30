defmodule Atoms3u.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/Jup33Q/atoms3u"

  def project do
    [
      app: :atoms3u,
      version: @version,
      elixir: "~> 1.14",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description:
        "Livebook and distributed Erlang controls for AtomS3U, RollerCAN, RGB LEDs, and waves",
      package: package(),
      docs: docs()
    ]
  end

  def application, do: [extra_applications: [:logger]]

  defp deps do
    [
      wave_dependency(),
      {:ex_doc, "~> 0.40", only: :dev, runtime: false}
    ]
  end

  defp wave_dependency do
    case System.get_env("WAVE_PATH") do
      nil -> {:wave, "~> 0.1.0"}
      path -> {:wave, path: path}
    end
  end

  defp package do
    [
      licenses: ["Apache-2.0"],
      links: %{"GitHub" => @source_url},
      files: ~w(lib native livebook guides mix.exs README.md LICENSE)
    ]
  end

  defp docs do
    [
      main: "readme",
      source_url: @source_url,
      source_ref: "v#{@version}",
      extras: [
        "README.md",
        "guides/raspberry_pi.md",
        "guides/ai_workflow.md",
        "livebook/atoms3u_wave_demo.livemd"
      ]
    ]
  end
end
