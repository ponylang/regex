## Fix `Regex.index` failing to link

Any program that called `Regex.index` failed to link with an undefined symbol error. Programs that call `Regex.index` now link. `Regex.index` returns the capture index for the given name, and raises an error when no capture has that name, when more than one capture index has that name, or after `Regex.dispose()`.
