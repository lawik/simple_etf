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

## Memory use

Decoding can take far more memory than the input. A list of empty lists costs
one byte per element on the wire and a 16-byte list cell once decoded, and the
garbage collector needs room to copy it, so the process heap can peak at
roughly 90 times the input size. With the default `max_bytes` of 1 MiB that is
about 90 MB. Lower `max_bytes` to what your messages need, and decode in a
process with `max_heap_size` set if you need a hard limit.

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
