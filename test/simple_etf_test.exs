defmodule SimpleEtfTest do
  use ExUnit.Case
  doctest SimpleEtf

  test "round trips basic types and signed 64-bit boundaries" do
    values = [
      0,
      255,
      -123,
      -9_223_372_036_854_775_808,
      9_223_372_036_854_775_807,
      1.5,
      "hello",
      :ok,
      nil,
      [],
      ~c"hello",
      {},
      {:ok, [1, "two", %{3 => false}]}
    ]

    for value <- values do
      assert SimpleEtf.decode!(:erlang.term_to_binary(value)) === value
    end
  end

  test "unknown atoms are rejected or replaced without interning" do
    name = "simple_etf_unknown_#{System.unique_integer([:positive])}"
    utf8 = <<131, 119, byte_size(name), name::binary>>
    latin1 = <<131, 100, byte_size(name)::16, name::binary>>

    for encoded <- [utf8, latin1] do
      assert_raise ArgumentError, "unknown atom", fn -> SimpleEtf.decode!(encoded) end
      assert SimpleEtf.decode!(encoded, on_unsafe: &Function.identity/1) == name
    end

    assert_raise ArgumentError, fn -> String.to_existing_atom(name) end

    latin1_name = name <> <<233>>

    assert SimpleEtf.decode!(
             <<131, 100, byte_size(latin1_name)::16, latin1_name::binary>>,
             on_unsafe: &Function.identity/1
           ) == name <> <<195, 169>>

    assert_raise RuntimeError, "callback failure", fn ->
      SimpleEtf.decode!(utf8, on_unsafe: fn _ -> raise "callback failure" end)
    end
  end

  test "rejects representative excluded and malformed input" do
    inputs = [
      :erlang.term_to_binary(self()),
      :erlang.term_to_binary(fn -> :ok end),
      :erlang.term_to_binary(make_ref()),
      :erlang.term_to_binary(%{nested: %{__struct__: URI}}),
      :erlang.term_to_binary([1 | 2]),
      :erlang.term_to_binary(9_223_372_036_854_775_808),
      :erlang.term_to_binary(List.duplicate("hello", 100), compressed: 9),
      <<131, 70, 0x7FF0000000000000::64>>,
      <<131, 97>>,
      <<131, 97, 1, 0>>,
      <<131, 116, 2::32, 97, 1, 97, 2, 97, 1, 97, 3>>
    ]

    for input <- inputs do
      assert_raise ArgumentError, fn -> SimpleEtf.decode!(input) end
    end
  end

  test "enforces container depth limits at their boundaries" do
    input = :erlang.term_to_binary({{1}})
    assert SimpleEtf.decode!(input, max_depth: 2) == {{1}}
    assert SimpleEtf.decode!(<<131, 97, 1>>, max_depth: 0) == 1

    assert_raise ArgumentError, "input exceeds max_depth", fn ->
      SimpleEtf.decode!(input, max_depth: 1)
    end
  end
end
