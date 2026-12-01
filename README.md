# SimpleEtf

## PoC FOR DISCUSSIONS - DO NOT USE

```elixir
SimpleEtf.decode!(:erlang.term_to_binary([1, "two"]))
# => [1, "two"]

SimpleEtf.decode!(input,
  max_depth: 4,
  on_unsafe: fn _atom_as_string -> :redacted end
)
```

By default any atom that already exists in the VM is accepted. Pass `:atoms`
to accept only the ones you expect:

```elixir
SimpleEtf.decode!(input, atoms: [:ok, :error, nil, true, false])
```

Rejected input raises `ArgumentError`

## Supported subset

Supported ETF types:

* Integers and floats. Bignums are limited to 64-bit signed integers.
* Binaries
* Existing atoms
* Tuples
* Proper lists
* Byte lists
* Maps without `:__struct__` keys

Not supported:

* Compression
* Functions
* PIDs, ports and references
* Legacy floats
* Native records
* Distribution/local formats
