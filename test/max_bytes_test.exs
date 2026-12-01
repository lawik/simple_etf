defmodule SimpleEtf.MaxBytesTest do
  use ExUnit.Case, async: true

  test "rejects input larger than max_bytes" do
    input = :erlang.term_to_binary("hello")

    assert SimpleEtf.decode!(input, max_bytes: byte_size(input)) == "hello"

    assert_raise ArgumentError, "input exceeds max_bytes", fn ->
      SimpleEtf.decode!(input, max_bytes: byte_size(input) - 1)
    end
  end

  test "the default limit is 1 MiB" do
    overhead = byte_size(:erlang.term_to_binary(""))
    fits = :erlang.term_to_binary(:binary.copy(<<0>>, 1_048_576 - overhead))
    too_big = :erlang.term_to_binary(:binary.copy(<<0>>, 1_048_576 - overhead + 1))

    assert byte_size(fits) == 1_048_576
    assert is_binary(SimpleEtf.decode!(fits))
    assert_raise ArgumentError, "input exceeds max_bytes", fn -> SimpleEtf.decode!(too_big) end
  end
end
