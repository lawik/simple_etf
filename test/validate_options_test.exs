defmodule SimpleEtf.ValidateOptionsTest do
  use ExUnit.Case, async: true

  @input :erlang.term_to_binary({{:ok, 1}})

  test "rejects limits that are not non-negative integers" do
    for key <- [:max_bytes, :max_depth], value <- [-1, 1.5, :infinity, "64", nil] do
      assert_raise ArgumentError, ~r/^#{inspect(key)} must be a non-negative integer/, fn ->
        SimpleEtf.decode!(@input, [{key, value}])
      end
    end
  end

  test "rejects an on_unsafe that is not a 1-arity function, even if it would go unused" do
    for value <- [nil, :redacted, fn -> :redacted end, fn _, _ -> :redacted end] do
      assert_raise ArgumentError, ~r/^:on_unsafe must be a 1-arity function/, fn ->
        SimpleEtf.decode!(@input, on_unsafe: value)
      end
    end
  end

  test "accepts valid options" do
    assert SimpleEtf.decode!(@input, max_bytes: 100, max_depth: 2, on_unsafe: & &1) == {{:ok, 1}}
    assert SimpleEtf.decode!(<<131, 97, 1>>, max_depth: 0) == 1
  end
end
