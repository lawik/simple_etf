defmodule SimpleEtf.CopyBinariesTest do
  use ExUnit.Case, async: true

  test "decoded binaries do not reference the input" do
    small = :binary.copy(<<7>>, 100)
    input = :erlang.term_to_binary({small, :binary.copy(<<1>>, 100_000)})

    assert {^small, _big} = decoded = SimpleEtf.decode!(input)
    assert :binary.referenced_byte_size(elem(decoded, 0)) == 100
  end

  test "atom names passed to on_unsafe do not reference the input" do
    name = String.duplicate("simple_etf_unknown_", 10) <> "#{System.unique_integer([:positive])}"
    padding = :binary.copy(<<1>>, 100_000)

    for atom <- [
          <<119, byte_size(name), name::binary>>,
          <<118, byte_size(name)::16, name::binary>>,
          <<115, byte_size(name), name::binary>>,
          <<100, byte_size(name)::16, name::binary>>
        ] do
      input = <<131, 104, 2, atom::binary, 109, byte_size(padding)::32, padding::binary>>

      assert {^name, ^padding} = decoded = SimpleEtf.decode!(input, on_unsafe: & &1)
      assert :binary.referenced_byte_size(elem(decoded, 0)) == byte_size(name)
    end
  end
end
