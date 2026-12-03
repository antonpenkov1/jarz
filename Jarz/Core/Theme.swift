import SwiftUI

/// Boutique-minimal design system: warm paper background, ink text,
/// serif numerals, hairline separators, a single green accent.
/// Every color has a light (paper) and dark (night) variant; UIColor
/// dynamic providers keep UIKit appearance APIs (tab bar) dynamic too.
enum Theme {
    static let bgUI = dynamicUI(light: (0.970, 0.965, 0.948), dark: (0.082, 0.080, 0.074))
    static let inkUI = dynamicUI(light: (0.090, 0.088, 0.080), dark: (0.925, 0.915, 0.885))
    static let hairlineUI = dynamicUI(light: (0.862, 0.850, 0.812), dark: (0.205, 0.200, 0.185))

    static let bg = Color(bgUI)
    static let ink = Color(inkUI)
    static let hairline = Color(hairlineUI)
    static let secondary = Color(dynamicUI(light: (0.52, 0.51, 0.47), dark: (0.60, 0.59, 0.55)))
    static let accent = Color(dynamicUI(light: (0.10, 0.42, 0.30), dark: (0.38, 0.66, 0.51)))
    static let negative = Color(dynamicUI(light: (0.72, 0.22, 0.20), dark: (0.87, 0.45, 0.42)))

    static func serif(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    private static func dynamicUI(
        light: (CGFloat, CGFloat, CGFloat), dark: (CGFloat, CGFloat, CGFloat)
    ) -> UIColor {
        UIColor { trait in
            let rgb = trait.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1)
        }
    }
}

/// App-wide appearance preference, applied in RootView and picked in Settings.
enum AppearanceMode: String, CaseIterable {
    case system, light, dark

    static let storageKey = "appearance"

    var uiStyle: UIUserInterfaceStyle {
        switch self {
        case .system: return .unspecified
        case .light: return .light
        case .dark: return .dark
        }
    }

    /// Overrides the trait on the app's windows. More reliable than
    /// `preferredColorScheme`, which never resets back to system (nil).
    func apply() {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .forEach { $0.overrideUserInterfaceStyle = uiStyle }
    }

    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

struct Hairline: View {
    var body: some View {
        Rectangle().fill(Theme.hairline).frame(height: 1)
    }
}

/// Small-caps tracked label used for section headers.
struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(LocalizedStringKey(text))
            .textCase(.uppercase)
            .font(.system(size: 12, weight: .semibold))
            .tracking(2.4)
            .foregroundStyle(Theme.secondary)
    }
}

struct AmountText: View {
    let text: String
    var size: CGFloat = 17
    var color: Color = Theme.ink
    var body: some View {
        Text(text)
            .font(Theme.serif(size))
            .foregroundStyle(color)
    }
}

struct CapsuleButton: View {
    let title: String
    var disabled: Bool = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(LocalizedStringKey(title))
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.bg)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Capsule().fill(Theme.ink))
        }
        .disabled(disabled)
        .opacity(disabled ? 0.35 : 1)
    }
}

/// Tracks software-keyboard visibility. Used instead of the native keyboard
/// toolbar (`ToolbarItemGroup(placement: .keyboard)`), which unreliably
/// disappears inside a TabView.
private final class KeyboardObserver: ObservableObject {
    @Published var isVisible = false
    private var tokens: [NSObjectProtocol] = []

    init() {
        let center = NotificationCenter.default
        tokens.append(center.addObserver(
            forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.isVisible = true })
        tokens.append(center.addObserver(
            forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.isVisible = false })
    }

    deinit { tokens.forEach(NotificationCenter.default.removeObserver) }
}

private struct KeyboardDoneBar: ViewModifier {
    @StateObject private var keyboard = KeyboardObserver()

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if keyboard.isVisible {
                HStack {
                    Spacer()
                    Button("Done") {
                        UIApplication.shared.sendAction(
                            #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .background(Theme.bg)
                .overlay(alignment: .top) { Hairline() }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: keyboard.isVisible)
    }
}

extension View {
    /// "Done" bar pinned above the keyboard; attach once per screen that has text fields.
    func keyboardDoneButton() -> some View {
        modifier(KeyboardDoneBar())
    }
}

/// Bottom toast with an Undo action, boutique style. Auto-hides after 4s.
struct UndoToast: ViewModifier {
    @Binding var isPresented: Bool
    let onUndo: () -> Void

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if isPresented {
                HStack(spacing: 16) {
                    Text("Deleted")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.bg)
                    Button {
                        onUndo()
                        isPresented = false
                    } label: {
                        Text("Undo")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.bg)
                            .underline()
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 13)
                .background(Capsule().fill(Theme.ink))
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task {
                    try? await Task.sleep(for: .seconds(4))
                    isPresented = false
                }
            }
        }
        .animation(.easeOut(duration: 0.25), value: isPresented)
    }
}

extension View {
    func undoToast(isPresented: Binding<Bool>, onUndo: @escaping () -> Void) -> some View {
        modifier(UndoToast(isPresented: isPresented, onUndo: onUndo))
    }
}

enum Haptics {
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

/// UIKit share sheet — SwiftUI's ShareLink needs the payload up front,
/// this one lets us build the file on tap.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// Quick-amount chips for expense forms; each tap adds to the current value.
struct AmountChips: View {
    let onAdd: (Decimal) -> Void
    private static let values: [Int] = [100, 500, 1000]

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Self.values, id: \.self) { value in
                Button {
                    onAdd(Decimal(value))
                } label: {
                    Text("+\(value)")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Capsule().stroke(Theme.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// 2pt progress line used instead of a stock progress bar.
struct ProgressLine: View {
    let progress: Double
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle().fill(Theme.hairline)
                Rectangle().fill(Theme.accent)
                    .frame(width: geo.size.width * min(max(progress, 0), 1))
            }
        }
        .frame(height: 2)
    }
}

/// Quick #tag chips under a note field. Tapping a chip adds the tag to the
/// note or removes it again.
struct TagChips: View {
    @Binding var note: String
    let tags: [String]

    var body: some View {
        if !tags.isEmpty {
            let active = Set(Tags.extract(note))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(tags, id: \.self) { tag in
                        let isOn = active.contains(tag)
                        Button {
                            note = Tags.toggle(tag, in: note)
                            Haptics.tap()
                        } label: {
                            Text(tag)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(isOn ? Theme.bg : Theme.accent)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(isOn ? Theme.accent : Color.clear))
                                .overlay(Capsule().stroke(Theme.accent, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 1)
            }
        }
    }
}

extension Tags {
    /// The note with its #tags tinted in the accent color.
    static func attributed(_ note: String) -> AttributedString {
        var result = AttributedString(note)
        let tags = Set(extract(note))
        var searchStart = result.startIndex
        while let hash = result[searchStart...].characters.firstIndex(of: "#") {
            var end = result.index(afterCharacter: hash)
            while end < result.endIndex,
                  let ch = result.characters[end].unicodeScalars.first,
                  CharacterSet.alphanumerics.contains(ch) || ch == "_" || ch == "-" {
                end = result.index(afterCharacter: end)
            }
            if tags.contains(String(result.characters[hash..<end]).lowercased()) {
                result[hash..<end].foregroundColor = Theme.accent
            }
            searchStart = end
            if searchStart >= result.endIndex { break }
        }
        return result
    }
}
