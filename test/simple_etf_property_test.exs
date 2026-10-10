defmodule SimpleEtfPropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  for depth <- 0..5 do
    property "round trips mixed terms with at most #{depth} container levels" do
      check all(value <- term_generator(unquote(depth)), max_runs: 200) do
        encoded = :erlang.term_to_binary(value)
        assert SimpleEtf.decode!(encoded, max_depth: unquote(depth)) === value
      end
    end
  end

  property "round trips nonempty container chains at depths up to the default limit" do
    check all(
            depth <- member_of([1, 2, 4, 8, 16, 32, 63, 64]),
            containers <- list_of(member_of([:tuple, :list, :map]), length: depth),
            leaf <- scalar_generator(),
            sibling <- scalar_generator(),
            max_runs: 200
          ) do
      value =
        Enum.reduce(containers, leaf, fn
          :tuple, nested -> {sibling, nested}
          :list, nested -> [sibling, nested]
          :map, nested -> %{sibling => nested}
        end)

      encoded = :erlang.term_to_binary(value)
      assert SimpleEtf.decode!(encoded, max_depth: depth) === value
      assert SimpleEtf.decode!(encoded) === value
    end
  end

  defp term_generator(0), do: scalar_generator()

  defp term_generator(depth) do
    child = term_generator(depth - 1)

    one_of([
      scalar_generator(),
      list_of(child, max_length: 3),
      map(list_of(child, max_length: 3), &List.to_tuple/1),
      map_of(child, child, max_length: 3)
    ])
  end

  defp scalar_generator() do
    one_of([
      integer(-9_223_372_036_854_775_808..9_223_372_036_854_775_807),
      member_of([
        -9_223_372_036_854_775_808,
        -2_147_483_649,
        -2_147_483_648,
        -1,
        0,
        255,
        256,
        2_147_483_647,
        2_147_483_648,
        9_223_372_036_854_775_807
      ]),
      float(),
      member_of([:ok, :error, :undefined, true, false, nil])
    ])
  end
end
