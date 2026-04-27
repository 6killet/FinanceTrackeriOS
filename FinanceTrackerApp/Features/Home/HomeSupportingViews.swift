import SwiftUI

struct AnimatedComposerPlaceholder: View {
    @Environment(\.colorScheme) private var colorScheme
    let isActive: Bool
    let phrases: [String]
    @State private var displayedText = ""
    @State private var phraseIndex = 0
    @State private var isDeleting = false
    @State private var showsCursor = true

    var body: some View {
        Text(displayedText + (showsCursor ? "|" : ""))
            .font(.system(size: 28, weight: .bold, design: .rounded))
            .foregroundStyle(colorScheme == .dark ? Color.black.opacity(0.22) : Color.primary.opacity(0.22))
            .task(id: isActive) {
                guard isActive else { return }
                await runTypingLoop()
            }
            .task(id: "cursor-\(isActive)") {
                guard isActive else { return }
                await runCursorLoop()
            }
    }

    private func runTypingLoop() async {
        guard phrases.isEmpty == false else { return }

        while !Task.isCancelled {
            let currentPhrase = phrases[phraseIndex]

            if isDeleting {
                if displayedText.isEmpty == false {
                    displayedText.removeLast()
                    try? await Task.sleep(for: .milliseconds(45))
                } else {
                    isDeleting = false
                    phraseIndex = (phraseIndex + 1) % phrases.count
                    try? await Task.sleep(for: .milliseconds(220))
                }
            } else {
                if displayedText.count < currentPhrase.count {
                    let index = currentPhrase.index(currentPhrase.startIndex, offsetBy: displayedText.count + 1)
                    displayedText = String(currentPhrase[..<index])
                    try? await Task.sleep(for: .milliseconds(85))
                } else {
                    try? await Task.sleep(for: .milliseconds(900))
                    isDeleting = true
                }
            }
        }
    }

    private func runCursorLoop() async {
        while !Task.isCancelled {
            showsCursor.toggle()
            try? await Task.sleep(for: .milliseconds(420))
        }
    }
}

struct AnimatedIgguMessageText: View {
    let text: String
    let animationTrigger: Int
    let fontSize: CGFloat
    var isActive: Bool = true
    var millisecondsPerCharacter: UInt64 = 32
    @State private var displayedText = ""
    @State private var shineOffset: CGFloat = -180

    var body: some View {
        ZStack(alignment: .topLeading) {
            Text(baseAttributedText)
                .font(.system(size: fontSize, weight: .bold, design: .rounded))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            LinearGradient(
                colors: [
                    Color.white.opacity(0.0),
                    Color.white.opacity(0.28),
                    Color.white.opacity(0.62),
                    Color.white.opacity(0.28),
                    Color.white.opacity(0.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: 120)
            .blur(radius: 10)
            .offset(x: shineOffset)
            .mask(
                Text(shineMaskAttributedText)
                    .font(.system(size: fontSize, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            )
        }
        .task(id: "\(animationTrigger)-\(isActive)") {
            guard isActive else {
                displayedText = text
                return
            }
            await animateTyping()
        }
        .task(id: "shine-\(isActive)") {
            guard isActive else {
                shineOffset = -180
                return
            }

            await runShineLoop()
        }
        .onChange(of: text) { _, newText in
            displayedText = newText
        }
    }

    private var baseAttributedText: AttributedString {
        makeAttributedText(for: displayedText, shineMaskOnly: false)
    }

    private var shineMaskAttributedText: AttributedString {
        makeAttributedText(for: displayedText, shineMaskOnly: true)
    }

    private func makeAttributedText(for source: String, shineMaskOnly: Bool) -> AttributedString {
        var attributed = AttributedString(source)
        attributed.foregroundColor = shineMaskOnly ? .clear : Color(red: 0.12, green: 0.20, blue: 0.17)

        let highlightPhrases: [(String, Color)] = [
            ("Дни подряд", AppPalette.orange),
            ("Дней подряд", AppPalette.orange),
            ("дней подряд", AppPalette.orange),
            ("держи серию", AppPalette.orange),
            ("Сохраняй серию", AppPalette.orange),
            ("серию", AppPalette.orange),
            ("серию.", AppPalette.orange),
            ("серия", AppPalette.orange),
            ("streak", AppPalette.orange),
            ("Streak", AppPalette.orange),
            ("days in a row", AppPalette.orange),
            ("Days in a row", AppPalette.orange),
            ("series", AppPalette.orange),
            ("Series", AppPalette.orange),
            ("วันต่อเนื่อง", AppPalette.orange),
            ("สตรีค", AppPalette.orange),
            ("Запиши", AppPalette.green),
            ("запиши", AppPalette.green),
            ("Сделай запись", AppPalette.green),
            ("сделай запись", AppPalette.green),
            ("сделаешь запись", AppPalette.green),
            ("сделал запись", AppPalette.green),
            ("без записи", AppPalette.green),
            ("делаем записи", AppPalette.green),
            ("Делаем записи", AppPalette.green),
            ("делать записи", AppPalette.green),
            ("записи", AppPalette.green),
            ("запись", AppPalette.green),
            ("записью", AppPalette.green),
            ("записал", AppPalette.green),
            ("записать", AppPalette.green),
            ("entry", AppPalette.green),
            ("Entry", AppPalette.green),
            ("entries", AppPalette.green),
            ("Entries", AppPalette.green),
            ("log", AppPalette.green),
            ("Log", AppPalette.green),
            ("logging", AppPalette.green),
            ("Add an entry", AppPalette.green),
            ("add an entry", AppPalette.green),
            ("เพิ่มรายการ", AppPalette.green),
            ("บันทึก", AppPalette.green),
            ("รายการ", AppPalette.green),
            ("Картину", AppPalette.red),
            ("Картине", AppPalette.red),
            ("Картина", AppPalette.red),
            ("Картины", AppPalette.red),
            ("КАРТИНА", AppPalette.red),
            ("Picture", AppPalette.red),
            ("picture", AppPalette.red),
            ("PICTURE", AppPalette.red),
            ("Big Picture", AppPalette.red),
            ("การ์ด", AppPalette.red)
        ]

        for (phrase, color) in highlightPhrases {
            highlightOccurrences(
                of: phrase,
                in: source,
                attributed: &attributed,
                color: shineMaskOnly ? .white : color
            )
        }

        return attributed
    }

    private func highlightOccurrences(
        of phrase: String,
        in source: String,
        attributed: inout AttributedString,
        color: Color
    ) {
        var searchStart = source.startIndex

        while searchStart < source.endIndex,
              let range = source.range(of: phrase, range: searchStart..<source.endIndex) {
            if let attributedRange = Range(range, in: attributed) {
                attributed[attributedRange].foregroundColor = color
            }

            searchStart = range.upperBound
        }
    }

    private func animateTyping() async {
        displayedText = ""

        for character in text {
            guard Task.isCancelled == false else { return }
            displayedText.append(character)
            try? await Task.sleep(for: .milliseconds(millisecondsPerCharacter))
        }
    }

    private func runShineLoop() async {
        while !Task.isCancelled {
            await MainActor.run {
                shineOffset = -180
                withAnimation(.linear(duration: 5.8)) {
                    shineOffset = 220
                }
            }

            try? await Task.sleep(for: .milliseconds(5_800))
        }
    }
}

struct IgguCoachOverlayCard: View {
    let text: String
    let animationTrigger: Int
    let copy: AppCopy
    var textSize: CGFloat = 20
    var millisecondsPerCharacter: UInt64 = 52

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(copy.igguLabel)
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundStyle(AppPalette.orange.opacity(0.78))
                .tracking(1.2)

            AnimatedIgguMessageText(
                text: text,
                animationTrigger: animationTrigger,
                fontSize: textSize,
                millisecondsPerCharacter: millisecondsPerCharacter
            )
            .layoutPriority(1)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.vertical, 22)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(Color.white)
        )
        .overlay(
            ZStack(alignment: .bottomTrailing) {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .stroke(Color.white.opacity(0.94), lineWidth: 1)

                IguanaReplyMark()
                    .frame(width: 30, height: 30)
                    .padding(.trailing, 20)
                    .padding(.bottom, 18)
            }
        )
        .shadow(color: Color.white.opacity(0.90), radius: 20, x: 0, y: 0)
        .shadow(color: AppPalette.orange.opacity(0.26), radius: 30, x: 0, y: 10)
        .shadow(color: AppPalette.orange.opacity(0.14), radius: 48, x: 0, y: 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

struct IguanaReplyMark: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.22, green: 0.62, blue: 0.38))

            Circle()
                .fill(Color(red: 0.72, green: 0.92, blue: 0.58))
                .frame(width: 16, height: 16)
                .offset(x: 2, y: 3)

            HStack(spacing: 7) {
                Circle()
                    .fill(Color.black.opacity(0.75))
                    .frame(width: 3, height: 3)
                Circle()
                    .fill(Color.black.opacity(0.75))
                    .frame(width: 3, height: 3)
            }
            .offset(y: -4)

            Circle()
                .fill(Color.black.opacity(0.55))
                .frame(width: 2.5, height: 2.5)
                .offset(x: 2, y: 5)
        }
    }
}
