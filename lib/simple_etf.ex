defmodule SimpleEtf do
  @moduledoc """
  A small decoder for a restricted subset of Erlang's external term format
  """

  @doc """
  Decodes one term

  Options:

    * `:max_bytes` - maximum input size in bytes, including the version byte
      (default: 1 MiB). Larger input is rejected before any of it is decoded.
    * `:max_depth` - maximum nested containers (default: 64)
    * `:atoms` - which atoms may be decoded. `:existing` (default) accepts any
      atom that already exists in the VM, which depends on what code happens
      to be loaded. A list of atoms accepts only those, including for `nil`,
      `true` and `false`, and never consults the atom table. Anything else is
      passed to `:on_unsafe`.
    * `:on_unsafe` - optional function receiving an unknown atom's name as a
      UTF-8 binary. Its return value replaces the atom; exceptions propagate.
      Unsafe atoms raise ArgumentError by default.
      The return value is not checked: it may be any term, including one this
      decoder would never produce. Only the tail of a list is exempt; an atom
      there is always rejected as an improper list without calling the function.

  ## Examples

      iex> SimpleEtf.decode!(:erlang.term_to_binary([1, 2, 3]))
      [1, 2, 3]

  """
  @spec decode!(nonempty_binary(), keyword()) :: term()
  def decode!(binary, opts \\ []) when is_binary(binary) do
    opts =
      Keyword.validate!(opts,
        atoms: :existing,
        max_bytes: 1_048_576,
        max_depth: 64,
        on_unsafe: fn _ -> reject("unknown atom") end
      )

    for key <- [:max_bytes, :max_depth] do
      value = opts[key]

      if !(is_integer(value) and value >= 0),
        do: reject("#{inspect(key)} must be a non-negative integer, got: #{inspect(value)}")
    end

    if !is_function(opts[:on_unsafe], 1),
      do: reject(":on_unsafe must be a 1-arity function, got: #{inspect(opts[:on_unsafe])}")

    max_depth = opts[:max_depth]
    on_unsafe = opts[:on_unsafe]

    if byte_size(binary) > opts[:max_bytes], do: reject("input exceeds max_bytes")
    data = header(binary)
    {term, rest} = term(data, max_depth, resolver(opts[:atoms], on_unsafe))
    if rest != <<>>, do: reject("trailing bytes")
    term
  end

  # Largest tuple the VM can create
  @max_tuple_size 16_777_215

  defp header(<<131, data::binary>>), do: data
  defp header(_), do: reject("unsupported ETF version")
  defp term(<<97, value, rest::binary>>, _, _), do: {value, rest}
  defp term(<<98, value::signed-32, rest::binary>>, _, _), do: {value, rest}
  defp term(<<70, value::float-64, rest::binary>>, _, _), do: {value, rest}
  defp term(<<106, rest::binary>>, _, _), do: {[], rest}

  # Copy so that the result doesn't keep the whole input binary alive.
  defp term(<<109, size::32, value::binary-size(size), rest::binary>>, _, _),
    do: {:binary.copy(value), rest}

  defp term(<<107, size::16, value::binary-size(size), rest::binary>>, _, _),
    do: {:binary.bin_to_list(value), rest}

  defp term(<<110, size, data::binary>>, _, _), do: integer(data, size)
  defp term(<<111, size::32, data::binary>>, _, _), do: integer(data, size)

  defp term(<<tag, size::16, name::binary-size(size), rest::binary>>, _, callback)
       when tag in [100, 118] and size <= 1020,
       do: {atom(name, tag, callback), rest}

  defp term(<<tag, size, name::binary-size(size), rest::binary>>, _, callback)
       when tag in [115, 119],
       do: {atom(name, tag, callback), rest}

  # Every element takes at least one byte, so a count larger than the remaining
  # input is rejected up front instead of after decoding what is there.
  defp term(<<104, size, data::binary>>, depth, callback)
       when depth > 0 and size <= byte_size(data),
       do: tuple(data, size, depth - 1, callback)

  defp term(<<105, size::32, data::binary>>, depth, callback)
       when depth > 0 and size <= @max_tuple_size and size <= byte_size(data),
       do: tuple(data, size, depth - 1, callback)

  defp term(<<108, size::32, data::binary>>, depth, callback)
       when depth > 0 and size < byte_size(data) do
    {values, rest} = elements(data, size, depth - 1, callback, [])
    # Check the encoding, not the decoded value, so that on_unsafe can't supply the tail.
    if not match?(<<tag, _::binary>> when tag in [106, 107, 108], rest),
      do: reject("improper list")

    {tail, rest} = term(rest, depth - 1, callback)
    if not is_list(tail), do: reject("improper list")
    {values ++ tail, rest}
  end

  defp term(<<116, size::32, data::binary>>, depth, callback)
       when depth > 0 and size * 2 <= byte_size(data),
       do: pairs(data, size, depth - 1, callback, %{})

  defp term(<<tag, _::binary>>, 0, _) when tag in [104, 105, 108, 116],
    do: reject("input exceeds max_depth")

  defp term(_, _, _), do: reject("malformed or unsupported ETF term")

  defp integer(<<sign, data::binary>>, size) when size <= 8 and sign in [0, 1] do
    case data do
      <<magnitude::little-unsigned-integer-size(^size * 8), rest::binary>> ->
        value = if sign == 0, do: magnitude, else: -magnitude

        if !(value >= -9_223_372_036_854_775_808 and value <= 9_223_372_036_854_775_807),
          do: reject("integer outside signed 64-bit range")

        {value, rest}

      _ ->
        reject("malformed integer")
    end
  end

  defp integer(_, _), do: reject("malformed or oversized integer")

  defp atom(name, tag, callback) do
    name =
      if tag in [100, 115],
        do: :unicode.characters_to_binary(:binary.copy(name), :latin1, :utf8),
        else: :binary.copy(name)

    if !(String.valid?(name) and length(String.to_charlist(name)) <= 255),
      do: reject("invalid atom name")

    callback.(name)
  end

  defp resolver(:existing, on_unsafe) do
    fn name ->
      # Only catch lookup failure, never an exception raised by the callback.
      try do
        String.to_existing_atom(name)
      rescue
        ArgumentError -> on_unsafe.(name)
      end
    end
  end

  defp resolver(atoms, on_unsafe) when is_list(atoms) do
    if !Enum.all?(atoms, &is_atom/1), do: reject(":atoms must be :existing or a list of atoms")
    allowed = Map.new(atoms, &{Atom.to_string(&1), &1})

    fn name ->
      case allowed do
        %{^name => atom} -> atom
        _ -> on_unsafe.(name)
      end
    end
  end

  defp resolver(_, _), do: reject(":atoms must be :existing or a list of atoms")

  defp tuple(data, size, depth, callback) do
    {values, rest} = elements(data, size, depth, callback, [])
    {List.to_tuple(values), rest}
  end

  defp elements(data, 0, _, _, acc), do: {Enum.reverse(acc), data}

  defp elements(data, count, depth, callback, acc) do
    {value, rest} = term(data, depth, callback)
    elements(rest, count - 1, depth, callback, [value | acc])
  end

  defp pairs(data, 0, _, _, acc), do: {acc, data}

  defp pairs(data, count, depth, callback, acc) do
    {key, rest} = term(data, depth, callback)
    if key == :__struct__, do: reject("struct-shaped map")
    if Map.has_key?(acc, key), do: reject("duplicate map key")
    {value, rest} = term(rest, depth, callback)
    pairs(rest, count - 1, depth, callback, Map.put(acc, key, value))
  end

  @spec reject(String.t()) :: no_return()
  defp reject(message), do: raise(ArgumentError, message)
end
