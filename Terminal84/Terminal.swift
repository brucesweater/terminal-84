import SwiftUI

/// The terminal's screen and its typewriter: everything printed comes out one character at a time.
@MainActor
@Observable
final class Terminal {
    enum Kind { case system, user, reply }

    struct Line: Identifiable {
        let id = UUID()
        var text: String
        var kind: Kind
    }

    private enum Pace { case boot, reply }

    private enum Command {
        case help, clear, new, sound

        init?(_ text: String) {
            switch text.lowercased() {
            case "help", "?", "？", "帮助": self = .help
            case "cls", "clear", "清屏": self = .clear
            case "new", "reset", "新对话": self = .new
            case "sound", "beep", "声音": self = .sound
            default: return nil
            }
        }
    }

    var lines: [Line] = []
    var input = ""
    var activeLineID: UUID?
    var busy = true
    var aiOnline = false
    /// Bumped whenever the screen grows, so the view can follow the bottom.
    var scrollTick = 0

    var soundOn: Bool {
        didSet {
            UserDefaults.standard.set(soundOn, forKey: "sound")
            Beeper.shared.enabled = soundOn
            if soundOn { Beeper.shared.beep(1320, ms: 60) }
        }
    }

    private let brain = Brain()
    private var pending: [Character] = []
    private var printed = 0
    private var producing = false
    private var skipping = false

    init() {
        let defaults = UserDefaults.standard
        soundOn = defaults.object(forKey: "sound") == nil ? true : defaults.bool(forKey: "sound")
        Beeper.shared.enabled = soundOn
    }

    // MARK: Session

    func boot() async {
        let reason = brain.unavailableReason
        aiOnline = reason == nil
        brain.prewarm()

        let fast = UserDefaults.standard.bool(forKey: "fastboot")
        let banner = """
        TERMINAL 84 · 设备端 AI · 无需联网
        MEMORY TEST ........ 640K OK
        NEURAL MODULE ...... \(reason == nil ? "ONLINE" : "OFFLINE")
        NETWORK ............ NOT REQUIRED
        READY.
        """
        if fast {
            lines.append(Line(text: banner, kind: .system))
        } else {
            try? await Task.sleep(for: .milliseconds(400))
            await print(banner, kind: .system, pace: .boot)
        }
        var welcome = "直接打中文或英文，我会回答你。\nTYPE IN CHINESE OR ENGLISH. TYPE HELP FOR COMMANDS."
        if let reason { welcome += "\n\n[离线 OFFLINE] " + reason }
        await print(welcome, kind: .system, pace: fast ? .boot : .reply)
        busy = false
    }

    func inputChanged(from old: String, to new: String) {
        // The text field grows with long questions, so Return arrives as a newline.
        if new.contains("\n") {
            input = new.replacingOccurrences(of: "\n", with: "")
            submit()
            return
        }
        if new.isEmpty || old.contains("\n") {
            return
        } else if new.count > old.count {
            Beeper.shared.beep(2_400, ms: 6, volume: 0.04)
        } else if new.count < old.count {
            Beeper.shared.beep(1_200, ms: 6, volume: 0.04)
        }
    }

    func submit() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        guard !busy else {
            Beeper.shared.beep(196, ms: 120, volume: 0.08)
            return
        }
        input = ""
        lines.append(Line(text: "> " + text, kind: .user))
        scrollTick += 1
        busy = true
        Task {
            await handle(text)
            busy = false
            scrollTick += 1
        }
    }

    /// Tapping the screen finishes the current printout at once.
    func skip() {
        if activeLineID != nil { skipping = true }
    }

    // MARK: Answers

    private func handle(_ text: String) async {
        if let command = Command(text) {
            await run(command)
            return
        }
        let reason = brain.unavailableReason
        aiOnline = reason == nil
        do {
            if let reason {
                await print(OfflineBrain.reply(to: text, reason: reason), kind: .reply, pace: .reply)
            } else {
                try await stream(kind: .reply, pace: .reply) { feed in
                    try await self.brain.respond(to: text, feed: feed)
                }
            }
        } catch {
            if let last = lines.last, last.kind == .reply,
               last.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                lines.removeLast()
            }
            if let reason = brain.unavailableReason {
                // The model just failed for good: answer from the offline brain instead.
                aiOnline = false
                await print(OfflineBrain.reply(to: text, reason: reason), kind: .reply, pace: .reply)
            } else {
                await print(brain.describe(error), kind: .system, pace: .reply)
            }
        }
    }

    private func run(_ command: Command) async {
        switch command {
        case .help:
            await print("""
            HELP  帮助 ··· 显示这张命令表
            CLS   清屏 ··· 清空屏幕
            NEW   新对话 · 让电脑忘掉之前聊的内容
            SOUND 声音 ··· 打开或关闭哔哔声
            点一下屏幕可以跳过打字。TAP THE SCREEN TO SKIP.
            """, kind: .system, pace: .boot)
        case .clear:
            lines.removeAll()
            await print("READY.", kind: .system, pace: .boot)
        case .new:
            brain.reset()
            brain.prewarm()
            aiOnline = brain.unavailableReason == nil
            await print("记忆已清除，开始新对话。\nMEMORY CLEARED. NEW SESSION.", kind: .system, pace: .boot)
        case .sound:
            soundOn.toggle()
            await print(soundOn ? "SOUND ON  声音开" : "SOUND OFF  声音关", kind: .system, pace: .boot)
        }
    }

    // MARK: Typewriter

    private func print(_ text: String, kind: Kind, pace: Pace) async {
        try? await stream(kind: kind, pace: pace) { feed in feed(text) }
    }

    /// Opens a new line and types into it while `produce` is still feeding it text.
    private func stream(kind: Kind, pace: Pace,
                        produce: @escaping (_ feed: (String) -> Void) async throws -> Void) async throws {
        let line = Line(text: "", kind: kind)
        lines.append(line)
        activeLineID = line.id
        pending.removeAll()
        printed = 0
        producing = true
        skipping = false

        let producer = Task {
            defer { self.producing = false }
            try await produce { self.pending.append(contentsOf: $0) }
        }
        await typeOut(into: line.id, pace: pace)
        activeLineID = nil
        skipping = false
        if let i = lines.firstIndex(where: { $0.id == line.id }) {
            lines[i].text = lines[i].text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        try await producer.value
    }

    private func typeOut(into id: UUID, pace: Pace) async {
        var count = 0
        while true {
            guard printed < pending.count else {
                if !producing { return }
                try? await Task.sleep(for: .milliseconds(16))
                continue
            }
            guard let i = lines.firstIndex(where: { $0.id == id }) else { return }
            let ch = pending[printed]
            printed += 1
            // Plain text only: drop Markdown marks and leading blank space.
            if "*#`".contains(ch) { continue }
            if lines[i].text.isEmpty && ch.isWhitespace { continue }
            lines[i].text.append(ch)
            scrollTick += 1
            if skipping { continue }

            count += 1
            beep(for: ch, pace: pace, count: count)
            try? await Task.sleep(for: delay(after: ch, pace: pace))
        }
    }

    private func beep(for ch: Character, pace: Pace, count: Int) {
        guard !ch.isWhitespace else { return }
        switch pace {
        case .boot:
            if count % 3 == 0 { Beeper.shared.beep(1_175, ms: 10, volume: 0.05) }
        case .reply:
            let tones: [Double] = ch.isASCII ? [880, 988, 1_175, 1_319] : [659, 784, 880, 988]
            Beeper.shared.beep(tones.randomElement()!)
        }
    }

    private func delay(after ch: Character, pace: Pace) -> Duration {
        let wide = !ch.isASCII
        var ms: Int
        switch pace {
        case .boot: ms = wide ? 18 : 7
        case .reply: ms = wide ? 75 : 30
        }
        if pace == .reply {
            if ".!?。！？".contains(ch) { ms += 220 }
            else if ",;:，、；：".contains(ch) { ms += 90 }
            else if ch == "\n" { ms += 200 }
        }
        return .milliseconds(ms)
    }

    // MARK: Testing

    /// `-autotype "hello|你好|"` types each segment and presses Return, for simulator runs.
    func autotypeIfRequested() async {
        guard let script = UserDefaults.standard.string(forKey: "autotype") else { return }
        for segment in script.split(separator: "|", omittingEmptySubsequences: true) {
            for ch in segment {
                input.append(ch)
                try? await Task.sleep(for: .milliseconds(70))
            }
            try? await Task.sleep(for: .milliseconds(300))
            submit()
            while busy { try? await Task.sleep(for: .milliseconds(100)) }
            try? await Task.sleep(for: .milliseconds(600))
        }
    }
}
