import SwiftUI

/// Trạng thái hộp thoại Force Quit: xác nhận trước, sau đó là kết quả thực tế.
/// Không tự kích hoạt từ cảnh báo; chỉ mở từ menu của một dòng app GUI.
enum ForceQuitPrompt: Equatable, Identifiable {
    case confirm(ForceQuitTarget)
    case outcome(ForceQuitOutcome, ForceQuitTarget)

    var id: String {
        switch self {
        case .confirm(let target):
            return "confirm-\(target.pid)-\(target.instanceID.startTimeTicks ?? 0)"
        case .outcome(let outcome, let target):
            return "outcome-\(outcome.title)-\(target.pid)-\(target.instanceID.startTimeTicks ?? 0)"
        }
    }

    var title: String {
        switch self {
        case .confirm(let target):
            return "Force quit \(target.name)?"
        case .outcome(let outcome, _):
            return outcome.title
        }
    }

    var message: String {
        switch self {
        case .confirm(let target):
            return "Unsaved changes in \(target.name) may be lost.\nThis action applies to the selected \(target.name) instance."
        case .outcome(let outcome, let target):
            return outcome.message(for: target)
        }
    }
}

extension View {
    /// Hộp xác nhận/kết quả Force Quit dùng chung cho app và preview.
    func forceQuitAlert(
        prompt: Binding<ForceQuitPrompt?>,
        onConfirm: @escaping (ForceQuitTarget) -> Void
    ) -> some View {
        modifier(ForceQuitAlertModifier(prompt: prompt, onConfirm: onConfirm))
    }
}

private struct ForceQuitAlertModifier: ViewModifier {
    @Binding var prompt: ForceQuitPrompt?
    let onConfirm: (ForceQuitTarget) -> Void

    func body(content: Content) -> some View {
        content.alert(
            prompt?.title ?? "",
            isPresented: Binding(
                get: { prompt != nil },
                set: { shown in if !shown { prompt = nil } }
            ),
            presenting: prompt
        ) { prompt in
            switch prompt {
            case .confirm(let target):
                Button("Cancel", role: .cancel) {
                    self.prompt = nil
                }
                Button("Force Quit", role: .destructive) {
                    self.prompt = nil
                    onConfirm(target)
                }
            case .outcome:
                Button("OK", role: .cancel) {
                    self.prompt = nil
                }
            }
        } message: { prompt in
            Text(prompt.message)
        }
    }
}
