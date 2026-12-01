defmodule SimpleEtf.AtomAllowlistTest do
  use ExUnit.Case, async: true

  test "only listed atoms are decoded" do
    input = :erlang.term_to_binary(%{ok: [true, nil], é: :error})
    atoms = [:ok, :error, nil, true, :é]

    assert SimpleEtf.decode!(input, atoms: atoms) == %{ok: [true, nil], é: :error}

    assert_raise ArgumentError, "unknown atom", fn ->
      SimpleEtf.decode!(input, atoms: atoms -- [:error])
    end
  end

  test "existing atoms that are not listed go to on_unsafe" do
    input = :erlang.term_to_binary({:ok, System, true})

    assert SimpleEtf.decode!(input, atoms: [:ok], on_unsafe: & &1) ==
             {:ok, "Elixir.System", "true"}

    assert_raise ArgumentError, "unknown atom", fn -> SimpleEtf.decode!(input, atoms: []) end
  end

  test "every atom encoding is matched against the list" do
    for input <- [<<131, 119, 2, "ok">>, <<131, 118, 2::16, "ok">>, <<131, 115, 2, "ok">>] do
      assert SimpleEtf.decode!(input, atoms: [:ok]) == :ok
      assert SimpleEtf.decode!(input, atoms: [:error], on_unsafe: & &1) == "ok"
    end

    assert SimpleEtf.decode!(<<131, 100, 1::16, 233>>, atoms: [:é]) == :é
  end

  test "struct-shaped maps are rejected even when :__struct__ is listed" do
    assert_raise ArgumentError, "struct-shaped map", fn ->
      SimpleEtf.decode!(:erlang.term_to_binary(%{__struct__: :ok}), atoms: [:__struct__, :ok])
    end
  end

  test "the default accepts any existing atom" do
    assert SimpleEtf.decode!(:erlang.term_to_binary(System)) == System
    assert SimpleEtf.decode!(:erlang.term_to_binary(System), atoms: :existing) == System
  end

  test "rejects an invalid :atoms option" do
    for atoms <- [:all, nil, ["ok"], MapSet.new([:ok])] do
      assert_raise ArgumentError, ":atoms must be :existing or a list of atoms", fn ->
        SimpleEtf.decode!(<<131, 97, 1>>, atoms: atoms)
      end
    end
  end
end
