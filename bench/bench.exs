session = %{
  user_id: 42,
  roles: [:admin, :editor],
  expires_at: 1_790_000_000,
  meta: %{"ip" => "192.0.2.1", "agent" => "SimpleEtf benchmark", "locale" => "en"}
}

commands =
  for i <- 1..100 do
    case rem(i, 4) do
      0 -> :ping
      1 -> {:put, "key:#{i}", :binary.copy("v", 64)}
      2 -> {:delete, "key:#{i}"}
      3 -> {:incr, "counter:#{i}", i}
    end
  end

users =
  for i <- 1..100 do
    %{id: i, name: "User #{i}", email: "user#{i}@example.test"}
  end

nested =
  Enum.reduce(1..32, 9_223_372_036_854_775_807, fn i, child ->
    {:level, %{index: i, ratio: i / 10}, [child]}
  end)

payloads = [
  {"session map", session},
  {"1,000 integers", Enum.map(1..1_000, &(&1 * 7_919))},
  {"16 x 1 KiB binaries", Map.new(1..16, &{"k#{&1}", :binary.copy("x", 1024)})},
  {"16 x 1 KiB ASCII text", Map.new(1..16, &{"k#{&1}", :binary.copy("plain ascii text ", 64)})},
  {"4,000 byte integers (STRING_EXT)", Enum.map(1..4_000, &rem(&1, 101))},
  {"100 tagged commands", commands},
  {"100 user maps", users},
  {"64-level mixed containers", nested}
]

inputs =
  Map.new(payloads, fn {name, value} ->
    encoded = :erlang.term_to_binary(value)

    for decoded <- [
          SimpleEtf.decode!(encoded),
          :erlang.binary_to_term(encoded),
          :erlang.binary_to_term(encoded, [:safe])
        ] do
      unless decoded === value, do: raise("round-trip mismatch for #{name}")
    end

    {"#{name} (#{byte_size(encoded)} B)", encoded}
  end)

suite =
  Benchee.run(
    %{
      "SimpleEtf" => &SimpleEtf.decode!/1,
      "binary_to_term" => &:erlang.binary_to_term/1,
      "binary_to_term [:safe]" => fn encoded -> :erlang.binary_to_term(encoded, [:safe]) end
    },
    inputs: inputs,
    time: 2,
    warmup: 1,
    memory_time: 0.5,
    reduction_time: 0.5,
    print: [benchmarking: false]
  )

format = fn value -> :io_lib.format("~.2f", [value * 1.0]) |> IO.iodata_to_binary() end

IO.puts("\n## Median decode time ratios (lower is better; 1.00x = equal)\n")
IO.puts("| Payload | SimpleEtf (us) | safe BIF (us) | vs safe BIF | vs plain BIF |")
IO.puts("|---|---:|---:|---:|---:|")

suite.scenarios
|> Enum.group_by(& &1.input_name)
|> Enum.sort_by(fn {name, _} -> name end)
|> Enum.each(fn {name, scenarios} ->
  medians = Map.new(scenarios, &{&1.job_name, &1.run_time_data.statistics.median})
  simple = medians["SimpleEtf"]
  safe = medians["binary_to_term [:safe]"]
  plain = medians["binary_to_term"]

  IO.puts(
    "| #{name} | #{format.(simple / 1000)} | #{format.(safe / 1000)} | " <>
      "#{format.(simple / safe)}x | #{format.(simple / plain)}x |"
  )
end)
