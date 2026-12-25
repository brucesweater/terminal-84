import Foundation
import FoundationModels

/// The computer's mind: Apple's on-device language model, no network needed.
@MainActor
final class Brain {
    private static let instructions = """
    You are TERMINAL 84, the computer inside a green-screen terminal from 1984. \
    The user talks to you through a text-only screen.
    Always answer in the language the user writes in: if they write Chinese, answer in \
    Simplified Chinese; if they write English, answer in English.
    Keep answers short, usually one to four sentences, unless the user asks for more.
    Write plain text only: no Markdown, no bullet symbols, no emoji, no tables.
    You have a calm, slightly dry computer personality, but you are always genuinely helpful.
    """

    private var session: LanguageModelSession?
    /// Set when the model says it's available but then can't generate (e.g. some simulators).
    private var broken = false

    /// Why the model can't be used right now, or nil when it's ready.
    var unavailableReason: String? {
        if broken {
            return "设备端 AI 在这台设备上无法运行。\nON-DEVICE AI FAILED TO START HERE."
        }
        switch SystemLanguageModel.default.availability {
        case .available:
            return nil
        case .unavailable(.deviceNotEligible):
            return "这台设备不支持 Apple 智能。\nTHIS DEVICE CANNOT RUN APPLE INTELLIGENCE."
        case .unavailable(.appleIntelligenceNotEnabled):
            return "Apple 智能没有打开：设置 > Apple 智能与 Siri。\nTURN ON APPLE INTELLIGENCE IN SETTINGS."
        case .unavailable(.modelNotReady):
            return "模型还在下载，请稍后再试。\nMODEL IS STILL DOWNLOADING. TRY AGAIN SOON."
        case .unavailable:
            return "设备端 AI 暂时不可用。\nON-DEVICE AI IS UNAVAILABLE."
        }
    }

    func prewarm() {
        guard unavailableReason == nil else { return }
        currentSession().prewarm()
    }

    /// Forget the conversation so far.
    func reset() {
        session = nil
        broken = false
    }

    /// Streams a reply, handing each new piece of text to `feed` as it's generated.
    func respond(to prompt: String, feed: (String) -> Void) async throws {
        var shown = 0
        do {
            for try await snapshot in currentSession().streamResponse(to: prompt) {
                let text = snapshot.content
                if text.count > shown {
                    feed(String(text.dropFirst(shown)))
                    shown = text.count
                }
            }
        } catch LanguageModelSession.GenerationError.exceededContextWindowSize where shown == 0 {
            // Memory is full: start a fresh conversation and ask again.
            session = nil
            try await respond(to: prompt, feed: feed)
        } catch where shown == 0 && !Self.isExpected(error) {
            // The model couldn't produce anything at all: switch to offline answers.
            broken = true
            session = nil
            throw error
        }
    }

    /// Errors that mean "not this question", rather than "the model doesn't work".
    private static func isExpected(_ error: Error) -> Bool {
        switch error {
        case LanguageModelSession.GenerationError.guardrailViolation,
             LanguageModelSession.GenerationError.unsupportedLanguageOrLocale,
             LanguageModelSession.GenerationError.rateLimited,
             LanguageModelSession.GenerationError.exceededContextWindowSize,
             is CancellationError:
            true
        default:
            false
        }
    }

    func describe(_ error: Error) -> String {
        switch error {
        case LanguageModelSession.GenerationError.guardrailViolation:
            "抱歉，这个问题我不能回答。\nREQUEST DENIED."
        case LanguageModelSession.GenerationError.unsupportedLanguageOrLocale:
            "我还看不懂这种语言。\nLANGUAGE NOT SUPPORTED."
        case LanguageModelSession.GenerationError.assetsUnavailable:
            "模型还没准备好，请稍后再试。\nMODEL NOT READY."
        case LanguageModelSession.GenerationError.rateLimited:
            "系统繁忙，请稍后再试。\nSYSTEM BUSY."
        case LanguageModelSession.GenerationError.exceededContextWindowSize:
            "记忆已满，输入 NEW 开始新对话。\nMEMORY FULL. TYPE NEW."
        default:
            "ERROR: \(error.localizedDescription)"
        }
    }

    private func currentSession() -> LanguageModelSession {
        if let session { return session }
        let fresh = LanguageModelSession(instructions: Self.instructions)
        session = fresh
        return fresh
    }
}

/// What the terminal says when the on-device model can't run (older iPhones, simulator).
enum OfflineBrain {
    static func reply(to text: String, reason: String) -> String {
        let t = text.lowercased()
        if ["time", "几点", "时间"].contains(where: t.contains) {
            let now = Date.now.formatted(date: .omitted, time: .shortened)
            return "现在是 \(now)。\nTHE TIME IS \(now)."
        }
        if ["date", "today", "几号", "日期", "今天"].contains(where: t.contains) {
            let today = Date.now.formatted(date: .complete, time: .omitted)
            return "今天是 \(today)。\nTODAY IS \(today.uppercased())."
        }
        if ["hello", "你好", "您好", "嗨"].contains(where: t.contains) {
            return "你好。我是 TERMINAL 84。\nHELLO. I AM TERMINAL 84.\n\n[离线 OFFLINE] " + reason
        }
        return "[离线 OFFLINE] " + reason + "\n\n需要支持 Apple 智能的 iPhone（iPhone 15 Pro 或更新）。\nNEEDS AN APPLE INTELLIGENCE IPHONE."
    }
}
