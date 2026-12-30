# Bloody Typo

A native macOS touch typing trainer. Find the bumps, keep your eyes on the text, and use sound and Force Touch taps to correct your reach.

![Bloody Typo showing the first exercise and left index finger](Docs/practice.png)

## Get started

[Download the Apple silicon build](https://github.com/BowTiedSwan/bloodytypo/releases/latest) for macOS 14 or newer. The archive is ad-hoc signed and has no Apple notarization. macOS may block a downloaded copy. To build locally with Xcode 16 or newer:

```sh
git clone https://github.com/BowTiedSwan/bloodytypo.git
cd bloodytypo
./Scripts/build.sh
open "dist/Bloody Typo.app"
```

Put your index fingers on **F** and **J**. On Dvorak, the same physical keys type **U** and **H**. Start typing the highlighted letter. The open box `␣` means space. Miss a letter and the cursor waits for the correct key. No backspacing needed.

Use the layout menu to change the in-app mapping. Bloody Typo reads physical ANSI key positions during practice, so the Mac input source can stay as it is. The course and history are separate for each layout.

## Learn the feedback

Open Settings with **⌘,** and try the three test buttons while touching the trackpad.

| Miss | Distance in key widths | Trackpad | Spatial buzz |
|---|---:|---|---|
| Near | below 1.65 | 1 alignment tap | 80 ms |
| Medium | 1.65 to below 3.6 | 2 level changes | 115 ms |
| Far | 3.6 and up | 3 generic taps | 155 ms |

Stereo sound points in the direction you should move. With **Spatial buzz**, rising pitch means move up, falling means move down. The deeper the buzz, the farther you missed. For comic relief, choose **Blood splash** or **Scream** (five short voices with no immediate repeats). The splash on the pressed key can be turned off separately. **Silent mode** mutes all audio and keeps haptic correction enabled.

**Can't feel the taps?** Keep a fingertip lightly on the trackpad, click **Test 3 taps** and leave your finger there. Standard mode uses AppKit `NSHapticFeedbackManager`, which macOS suppresses without trackpad contact. The test waits briefly after the click, then sends three spaced pulses with no audio.

For hands on the keys, enable **Direct taps (experimental)**. This optional mode requests light, medium and firm taps from the built-in trackpad actuator without requiring finger contact. It uses the private macOS MultitouchSupport interface, may break after OS updates and isn't suitable for Mac App Store distribution. On failure it falls back to AppKit. It reads no touch data and requires no security changes. Even direct taps are localized to the trackpad and can be hard to feel through the keyboard. A new miss cancels the previous sequence.

[See a wrong-key splash](Docs/miss.png) · [See the feedback controls](Docs/settings.png)

**Want a stronger cue through the keys?** With Direct taps on, choose a strength:

- **Normal** uses light, medium and firm taps according to distance.
- **Firm** uses a firm tap even for adjacent-key misses.
- **Burst** groups three built-in effects (thud, click, firm tap) at 45 ms intervals. One group means near, two mean medium, three mean far. Try **Test 3 bursts** with your fingers on the home row. The trackpad motor has a fixed physical limit, so the effect through the keys varies by Mac.
- **Rumble** sends one, two or three 75 ms sine pulses for near, medium or far misses. Pulses start at least 175 ms apart, including across rapid mistakes. If the driver rejects a custom waveform, the app tries firm taps, then standard AppKit feedback.

**Tune Rumble:** Click **Compare frequencies**, put your fingers on F and J, and watch the frequency readout. You’ll get two pulses each at 120, 160, 200 and 240 Hz. Select the frequency you feel best and click **Test 3 pulses** to confirm. Comparing leaves the saved selection unchanged. The starting frequency is 160 Hz. Adjust **Motor level** for both tones and Voice (10–100%, initially 55%). These settings are saved locally.

**Make the trackpad talk:** Select **Voice** beside **240 Hz**, choose **No**, **Error!** or **Fuck**, then click **Play** to preview the word. **No** ends with a short, steady “o”. **Error!** stresses the first syllable. **Smooth** blends harmonics and varies the pitch; **Robot** uses a fixed speaking pitch. Both use the built-in trackpad and can be heard even when macOS speaker volume is muted. Clarity varies by trackpad. No speech recording or speech service is used at runtime.

The default word is **No**. Optional **Shuffle** picks from all three words, including the explicit one, without repeating the previous word. Click **Play next** to try it. Turning Shuffle off restores your selected word.

Voice replaces speaker effects on mistakes. Near, medium and far misses use 60%, 80% and 100% of your motor level. Rapid mistakes let the current word finish. **Silent mode** replaces Voice with distance taps and disables speaker audio. You may still hear the motor itself.

The custom waveform code is adapted from [No Speaker by Cody Collier](https://github.com/os6/nospeaker/tree/390da3e7cc395727fb02870267dc661ba08bd0f3) ([MIT license](Sources/BloodyTypo/Resources/NoSpeaker-LICENSE.txt)). Only the built-in trackpad produces vibration. How much reaches your fingertips through the keys varies by Mac.

## Practice

- **19 lessons per layout**: 91 exercises on QWERTY and 93 on Dvorak. Work through key pairs, returns to home, hand changes, mixed reviews, common words, capitals, punctuation, numbers, symbols, prose and code.
- **Personal practice** draws on the last 20 runs and the keys covered so far. **Practice misses** repeats troublesome characters with the words they appeared in. Try a 30- or 60-second sprint for a timed run.
- **Progress** tracks completed drills, daily streaks, recent speed, misses and every finished run. Return advances from a result; Esc pauses or resumes. Use ⌘R to restart, ⌘G to hide the guide, and ⌘1/2/3 for Practice, Lessons and Progress.
- **Reminders** are optional local notifications. Set a time and allow notifications in the packaged app.

Speed counts five correct characters as a word. The clock starts on your first attempt, excludes pauses and uses a one-second minimum for speed calculations. Accuracy is correct keystrokes divided by total attempts. Averages use total characters, attempts and time across runs. Earn one XP per correct character scaled by accuracy, rounded down, plus 10 XP for a perfect run.

No account or network is required. Preferences and the next exercise are stored in macOS user defaults. Finished runs are written to `~/Library/Application Support/Bloody Typo/history.json`. The app uses a local event monitor and saves aggregate miss counts by **target** key. It does not record a transcript or monitor typing in other apps.

## Development

```sh
swift test
swift run BloodyTypo --snapshots
```

The debug snapshot command checks key handling and renders the app’s own views into `.build/screens` using temporary practice data. [TypingCore](Sources/TypingCore) contains the course generator, physical keyboard geometry, scoring and history.

**Adding languages:** start with [en.json](Sources/BloodyTypo/Resources/en.json). Give the pack a unique `id`, ordered pairs for each layout in `paths`, a letter frequency ranking, a space-separated word bank in approximate frequency order, and applied `units` with short texts. Course generation filters the word bank by learned characters. Load the new resource in `Coach` and include it in the curriculum tests. For new physical mappings extend `Layout` and its shifted legends in `Keyboard.swift`. The current release ships English and assumes one printable character per physical keystroke.

**Bloodshot:** [Studio/bloodytypo.blood](Studio/bloodytypo.blood) synthesizes the typewriter sounds and directional buzzes and renders the three feedback diagrams. The results are bundled. On an Apple silicon Mac with macOS 15+ and Xcode tools, run `./Scripts/studio.sh` to fetch [Bloodshot v0.1.1](https://github.com/anomalyco/bloodshot/tree/v0.1.1) and its pinned Blood toolchain and regenerate these assets.

**Credits:** the black, red and monospaced design is inspired by [Blood](https://blood-lang.org/). [OpenMono Kinky](https://github.com/anomalyco/openmono) and [Anton](https://github.com/google/fonts/tree/main/ofl/anton) ship with their SIL Open Font Licenses. [Freesound effects and creators](Sources/BloodyTypo/Resources/Sound-Credits.txt) are credited in the app bundle. The clips are CC0; they were selected with [Freesound MCP](https://github.com/MuShan-bit/freesound-mcp) using a public preview adapter.
