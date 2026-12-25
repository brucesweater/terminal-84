import SwiftUI

struct TerminalView: View {
    @State private var term = Terminal()
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            Phosphor.background.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                screen
            }
            CRTOverlay()
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .preferredColorScheme(.dark)
        .task {
            await term.boot()
            focused = true
            await term.autotypeIfRequested()
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            HStack(spacing: 14) {
                Text("TERMINAL 84")
                Spacer()
                Button {
                    term.soundOn.toggle()
                } label: {
                    Text(term.soundOn ? "♪ BEEP ON" : "♪ BEEP OFF")
                }
                Text(term.aiOnline ? "● AI ONLINE" : "○ AI OFFLINE")
            }
            .font(Phosphor.small)
            .glow(Phosphor.green.opacity(0.8))
            Rectangle()
                .fill(Phosphor.green.opacity(0.45))
                .frame(height: 1)
                .shadow(color: Phosphor.green, radius: 3)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }

    private var screen: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(term.lines) { line in
                        LineView(line: line, active: line.id == term.activeLineID)
                    }
                    promptLine.id("bottom")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .clipped()
            .scrollDismissesKeyboard(.never)
            .scrollIndicators(.hidden)
            .onChange(of: term.scrollTick) {
                proxy.scrollTo("bottom", anchor: .bottom)
            }
            .onChange(of: focused) {
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                term.skip()
                focused = true
            }
        }
    }

    private var promptLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text("> ")
                .font(Phosphor.font)
                .glow(Phosphor.bright)
            TextField("", text: $term.input, axis: .vertical)
                .font(Phosphor.font)
                .glow(Phosphor.bright)
                .tint(Phosphor.green)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.send)
                .focused($focused)
                .onChange(of: term.input) { old, new in
                    term.inputChanged(from: old, to: new)
                }
        }
        .opacity(term.busy ? 0.3 : 1)
    }
}

private struct LineView: View {
    let line: Terminal.Line
    let active: Bool

    var body: some View {
        Group {
            if active {
                // A blinking block cursor rides the end of whatever is being typed.
                TimelineView(.periodic(from: .now, by: 0.45)) { ctx in
                    let on = Int(ctx.date.timeIntervalSinceReferenceDate / 0.45) % 2 == 0
                    Text(line.text + (on ? "█" : " "))
                }
            } else {
                Text(line.text)
                    .textSelection(.enabled)
            }
        }
        .font(Phosphor.font)
        .lineSpacing(3)
        .glow(Phosphor.color(for: line.kind))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
