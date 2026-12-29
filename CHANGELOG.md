## [2.0.0] - 2026-12-29

- Moved the Flutter app to the project root and rewrote conversion and playback in Dart.
- Added a desktop track sidebar and a compact mobile track selector.
- Synchronized tempo changes across tracks, including changes during rests.
- Preserved overlapping note events and short notes during MIDI import.
- Added SoundFont selection and regression tests for the editor and converter.

## [1.2.0] - 2025-08-DD

### Added

- Allow scrolling while text highlighting is active
- More detailed logging
- Added key mapping

### Changed

- Replaced soundfont gm.sf2 with a320-neo.sf2

### Fixed

- lib: Fixed note position and tempo errors when converting MIDI to MML
- Editor: Fixed text highlighting issues

### Performance

- Player: Improved MML parsing speed
