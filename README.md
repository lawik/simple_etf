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

## Caveats

* More than one encoding decodes to the same term. For example, a small
  integer may be sent as a bignum, and a list may be sent with another list as
  its tail. `:erlang.binary_to_term/2` accepts these too. Don't compare, hash or
  sign the encoded bytes and expect that to say anything about the decoded
  terms.
* Raising `:max_depth` also raises how deep the decoder recurses. Three million
  nested one-element tuples are 6 MB of input and need about 300 MB to decode.
* Maps are built with the VM's unseeded hash, as they are everywhere on the
  BEAM. Whether an attacker can craft keys that collide badly enough to matter
  has not been tested.
