<div align="center">
  <h1>Revelation mobile MIDI to MML</h1>

  <p>
    <a href="https://github.com/cuikho210/revelation-mobile-midi-to-mml/releases">Releases</a> - 
    <a href="https://github.com/cuikho210/revelation-mobile-midi-to-mml?tab=readme-ov-file#donate">Donate</a>
  </p>

  <a href="https://play.google.com/store/apps/details?id=com.mtlkms.revelation_mobile_midi_to_mml">
    <img src="./assets/google-play-badge.png" height="44" />
  </a>
  <a href="https://apps.microsoft.com/detail/9nwbrmhf4tlh">
    <img src="https://get.microsoft.com/images/en-us%20dark.svg" height="44"/>
  </a>
  <br /> <br />

  <p>A tool used to convert MIDI files into MML code used in Revelation Mobile</p>
</div>

## Run v2

Use Flutter stable with Dart 3.14 or newer. Run these commands from the repository root.

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

For Linux, install the Flutter desktop development packages and GStreamer with its development headers and WAV playback plugins. For Android, use the Android SDK and JDK 17 or later.

Choose **Open MIDI** or drop a file onto the window. The importer accepts Standard MIDI format 0 and 1 with ticks per quarter note. Select a track from the sidebar or the phone dropdown. Use the track menu to rename, split, merge, balance, remap keys or switch SoundFonts. **Copy** copies one track. The download button saves all tracks as UTF-8 text.

The converter rounds absolute note and tempo positions to the selected grid. A change during a rest divides the rest. A change during a sustained chord starts a new chord at the new tempo. The preview renders the converted tracks into a single in-memory WAV before playback. Longer songs take more time and memory to prepare. Preview is limited to 30 minutes. Export works independently of playback.

## GitHub Releases

The **GitHub Release** workflow runs on version tags. For the current `2.0.0+5` in `pubspec.yaml`, the matching tag is `v2.0.0`. The build number after `+` is the Android version code. A branch push runs checks only. To retry a failed release, rerun its workflow on the same tag.

After analysis, tests and all three builds pass, the workflow publishes these files together with `SHA256SUMS` on GitHub Releases.

| Platform | Download | Use |
| --- | --- | --- |
| Windows x64 | Portable ZIP | Extract the whole archive and run `midi_to_mml.exe`. |
| Microsoft Store | Windows x64 MSIX | Upload manually in Partner Center under Packages. |
| Google Play | Signed Android App Bundle (AAB) | Upload manually in Play Console when creating a release. |
| Android | Signed universal APK | Install the APK on the device. |
| Linux x86-64 | AppImage | Make the file executable with `chmod +x` and launch it. GTK 3 and GStreamer with WAV playback support are required. |

Android signing uses the repository secrets `KEYSTORE_BASE64` and `KEYSTORE_PASSWORD`. The keystore must contain the `upload` alias with the same key and store password. Local builds can still use `android/key.properties`. The MSIX uses the existing Microsoft Store identity and derives its version from the release number with a final zero (for example, `2.0.0.0`). The workflow publishes only to GitHub. Both store submissions are manual and require no store API credentials in Actions.

## Development

- `lib/midi.dart` reads MIDI bytes and retains the original ticks for edits.
- `lib/conversion.dart` produces MML and timestamped ranges for playback highlighting.
- `lib/player/` parses standalone MML and renders SoundFont audio.
- `test/` covers conversion, MML round trips, SoundFont synthesis and editor interactions. The fixtures include the tempo changes reported in [issue #18](https://github.com/cuikho210/revelation-mobile-midi-to-mml/issues/18).

## Why Choose This Tool?

- Keep chords intact without splitting into multiple tracks
- Fine-tune volume range for optimal sound balance
- Automatically boost volume when needed
- Easily split and merge tracks as desired
- Integrated player with real-time highlighting

## MML Guide

### Note

Syntax: `<note_name>[duration]`

**note_name**:  
Represents the musical notes: C, D, E, F, G, A, B.  
These correspond to the solfège syllables: Do, Re, Mi, Fa, Sol, La, Si.

**duration**:  
Indicates the length of the note. Common durations include:  
1: Whole note (the longest)
2: Half note
4: Quarter note, and so on. Higher numbers represent shorter notes (e.g., 8 for an eighth note, 16 for a sixteenth note).  
...

Example: C4 (C quarter note), G1 (G whole note), A32 (A thirty-second note)

### Chord

Notes can be combined to form a chord using the : symbol to connect them.  
Each note in the chord is played simultaneously.

Syntax: `<note1>[duration]:<note2>[duration]:<note3>[duration]`

For example, C16:E16:G16 creates a chord with the notes C, E, and G, all with a duration of a sixteenth note.

### Rest

Rests work similarly to notes, but instead of a note_name, you use the letter r to indicate silence for a specific duration.

Syntax: `r[duration]`

For example, r4 represents a quarter rest, meaning a pause or silence for the length of a quarter note.

### Tempo

Tempo sets the speed of the music, specifying the number of beats per minute (BPM).

Syntax: `t<beats_per_minute>`

For example, t120 sets the tempo to 120 BPM, meaning there are 120 beats in one minute.

### Octave

The octave determines the pitch range of the notes, with higher numbers representing higher pitches.  
The range typically goes from 0 (lowest) to 8 (highest).

Syntax: `o<octave_number>`

For example, o4 sets the notes to the 4th octave, which is the middle range.

### Velocity

Velocity controls the intensity or volume of the notes, with values ranging from 0 (softest) to 15 (loudest).

Syntax: `v<velocity_value>`

For example, v10 sets the note's velocity to 10, resulting in a moderately loud note.

## Song options guide

### Boost to Maximum

Automatically increases the velocity to the highest level within the defined range.  
The boost is calculated from the current maximum velocity to the highest note velocity.

### Balance Notes on Split

Automatically balances the number of notes between two tracks when performing a split action, ensuring even distribution.

### Velocity Min and Max

By default, the velocity range is 0-15. The velocity min and velocity max define the minimum and maximum range within which notes are allowed.

### Chord Gap

In MML:

1. Each track is allowed to have only one note or chord played at any given time.
2. The position of the subsequent note depends on the length of the preceding note.

When overlapping notes in MIDI are converted to MML, two scenarios can occur:

1. If the start point of two notes is less than or equal to the min gap for chord, these notes will be combined into a chord.
2. If the start point of the following note minus the start point of the preceding note is greater than the min gap for chord, the preceding note will be shortened so that the position of the following note is accurate.

The min gap for chord acts as a threshold condition, measured in the smallest unit.

### Smallest Unit

The smallest unit in the process of converting MIDI to MML, by default, is a 1/64 note.

## Donate

#### Paypal

[<img src="https://www.paypalobjects.com/paypal-ui/logos/svg/paypal-color.svg" height="64px" />)](https://paypal.me/cuikho210)

#### Momo

<img
  src="https://github.com/cuikho210/revelation-mobile-midi-to-mml/assets/86552587/889d0c3c-a214-4ebc-8db3-48cce0570b20"
  height="256px"
/>
