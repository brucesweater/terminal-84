# Terminal 84

A green-screen terminal for iPhone that talks back. Type in Chinese or English; Apple's
on-device model (Foundation Models) answers, one character at a time, with a beep per
character. No network needed.

- iOS 26+, iPhone, portrait. Bundle `com.brucegao.terminal84`.
- The AI needs an Apple Intelligence iPhone (iPhone 15 Pro or newer) with Apple
  Intelligence turned on. Elsewhere it runs in offline mode (greets, tells the time and
  date, explains why the AI is off).
- Beeps use the `.ambient` audio session, so the silent switch mutes them.

## Commands

| Type | 中文 | Does |
| --- | --- | --- |
| `HELP` | 帮助 | list commands |
| `CLS` | 清屏 | clear the screen |
| `NEW` | 新对话 | forget the conversation |
| `SOUND` | 声音 | beeps on/off (also the ♪ button) |

Tap the screen to skip the typing animation. Long-press a finished line to copy it.

## Files

- `Terminal84/Terminal.swift` — screen lines, typewriter, commands
- `Terminal84/Brain.swift` — Foundation Models session + offline fallback
- `Terminal84/Beeper.swift` — square-wave beep synth (AVAudioEngine)
- `Terminal84/TerminalView.swift`, `Phosphor.swift` — the CRT look
- `Tools/make-icon.swift` — redraws the app icon

## Run & test

```
Tools/run.sh                               # build, install, launch on the iPhone 17 sim, sound off
Tools/run.sh -autotype "HELP|hello|你好|"   # types each segment and presses Return
Tools/run.sh -fastboot YES                 # skip the boot animation
```

`-sound NO` is always passed by run.sh. On this Intel Mac the simulator reports the model as
available but generation fails, so the app switches itself to offline mode there; real AI
answers can only be checked on a real Apple Intelligence iPhone.

## Made with

Built with [Claude Code](https://claude.com/claude-code), an AI coding tool, from my ideas and direction.

## License

The code is under the [GNU GPL v3](LICENSE). The app's name and icon aren't part of that license, so please use your own if you publish a version.
