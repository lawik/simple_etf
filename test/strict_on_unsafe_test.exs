defmodule SimpleEtf.StrictOnUnsafeTest do
  use ExUnit.Case, async: true

  test "on_unsafe cannot supply the tail of a list" do
    name = "simple_etf_unknown_#{System.unique_integer([:positive])}"
    input = <<131, 108, 1::32, 97, 1, 119, byte_size(name), name::binary>>

    for on_unsafe <- [fn _ -> [9, 9] end, fn _ -> [] end, fn _ -> flunk("called") end] do
      assert_raise ArgumentError, "improper list", fn ->
        SimpleEtf.decode!(input, on_unsafe: on_unsafe)
      end
    end
  end

  test "improper and truncated lists are still rejected" do
    assert_raise ArgumentError, "improper list", fn ->
      SimpleEtf.decode!(:erlang.term_to_binary([1 | 2]))
    end

    assert_raise ArgumentError, "improper list", fn ->
      SimpleEtf.decode!(:erlang.term_to_binary([1 | :ok]))
    end

    assert_raise ArgumentError, fn -> SimpleEtf.decode!(<<131, 108, 1::32, 97, 1>>) end
  end

  test "every list encoding is accepted as a tail" do
    assert SimpleEtf.decode!(<<131, 108, 1::32, 97, 1, 106>>) == [1]
    assert SimpleEtf.decode!(<<131, 108, 1::32, 97, 1, 107, 2::16, 2, 3>>) == [1, 2, 3]
    assert SimpleEtf.decode!(<<131, 108, 1::32, 97, 1, 108, 1::32, 97, 2, 106>>) == [1, 2]
  end

  test "on_unsafe still replaces atoms elsewhere" do
    name = "simple_etf_unknown_#{System.unique_integer([:positive])}"
    input = <<131, 108, 1::32, 119, byte_size(name), name::binary, 106>>

    assert SimpleEtf.decode!(input, on_unsafe: fn _ -> [9] end) == [[9]]
  end
end
