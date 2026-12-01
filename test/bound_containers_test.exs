defmodule SimpleEtf.BoundContainersTest do
  use ExUnit.Case, async: true

  @message "malformed or unsupported ETF term"

  test "rejects element counts that exceed the remaining input" do
    inputs = [
      # small tuple, large tuple, list and map that are one element short
      <<131, 104, 3, 97, 1, 97, 2>>,
      <<131, 105, 3::32, 106, 106>>,
      <<131, 108, 2::32, 106, 106>>,
      <<131, 116, 2::32, 106, 106, 106>>,
      <<131, 105, 0xFFFFFFFF::32, 106>>,
      <<131, 108, 0xFFFFFFFF::32, 106>>,
      <<131, 116, 0xFFFFFFFF::32, 106>>
    ]

    for input <- inputs do
      assert_raise ArgumentError, @message, fn -> SimpleEtf.decode!(input) end
    end
  end

  test "rejects tuples larger than the VM supports without decoding them" do
    count = 16_777_216
    input = <<131, 105, count::32, :binary.copy(<<106>>, count)::binary>>

    assert_raise ArgumentError, @message, fn ->
      SimpleEtf.decode!(input, max_bytes: byte_size(input))
    end
  end

  test "element order and list tails are preserved" do
    assert SimpleEtf.decode!(<<131, 105, 3::32, 97, 1, 97, 2, 97, 3>>) == {1, 2, 3}
    assert SimpleEtf.decode!(<<131, 108, 2::32, 97, 1, 97, 2, 107, 2::16, 3, 4>>) == [1, 2, 3, 4]

    assert SimpleEtf.decode!(<<131, 108, 2::32, 97, 1, 97, 2, 108, 1::32, 97, 3, 106>>) ==
             [1, 2, 3]
  end
end
