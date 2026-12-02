## Fix `Regex.split` holding match data until garbage collection

`Regex.split` previously kept match data for every match until garbage collection ran after the calling behavior ended. Splitting a long string with many matches caused large memory growth, especially without JIT. `Regex.split` no longer accumulates match data across matches and releases its match data before returning.
