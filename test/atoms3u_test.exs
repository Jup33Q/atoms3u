defmodule Atoms3uTest do
  use ExUnit.Case, async: true

  test "keeps motor and RGB APIs distinct" do
    Code.ensure_loaded!(AtomS3U.RollerCAN)
    Code.ensure_loaded!(AtomS3U.RollerCAN.RGB)
    Code.ensure_loaded!(AtomS3U.RGB)

    assert function_exported?(AtomS3U.RollerCAN, :wave, 1)
    assert function_exported?(AtomS3U.RollerCAN.RGB, :wave, 2)
    assert function_exported?(AtomS3U.RGB, :wave, 2)
    assert AtomS3U.RGB.colors() == AtomS3U.RollerCAN.RGB.colors()
  end

  test "validates waves without performing hardware I/O" do
    assert {:ok, %Wave.Saw{}} = Wave.build(:saw)
    assert {:error, :invalid_wave} = Wave.build(%Wave.Saw{period: 0})
  end
end
