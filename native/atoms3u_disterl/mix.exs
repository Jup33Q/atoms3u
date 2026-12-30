defmodule Atoms3uDisterl.MixProject do
  use Mix.Project

  def project do
    [
      app: :atoms3u_disterl,
      version: "0.1.0",
      elixir: "~> 1.13",
      deps: deps(),
      atomvm: [start: :epmd_disterl]
    ]
  end

  def application do
    []
  end

  defp deps do
    [
      {:exatomvm, git: "https://github.com/atomvm/exatomvm/", runtime: false},
      {:atomvm, "~> 0.7.0-beta.0", runtime: false}
    ]
  end
end
