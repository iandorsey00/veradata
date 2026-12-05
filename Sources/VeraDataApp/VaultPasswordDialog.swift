import AppKit
import VeraDataCore

/// A native modal shared by New Encrypted Vault, Save Vault As, and Unlock.
@MainActor
final class VaultPasswordDialog: NSObject, NSTextFieldDelegate {
    private let creating: Bool
    private let alert = NSAlert()
    private let password = NSSecureTextField()
    private let confirmation = NSSecureTextField()
    private let feedback = NSTextField(wrappingLabelWithString: "")
    private let width: CGFloat = 440

    init(creating: Bool, filename: String) {
        self.creating = creating
        super.init()

        alert.messageText = VeraText.text(creating ? "Set Vault Password" : "Unlock Vault")
        alert.informativeText = filename
        alert.addButton(withTitle: VeraText.text(creating ? "Encrypt Vault" : "Unlock"))
        alert.addButton(withTitle: VeraText.text("Cancel"))

        let inputs = NSStackView()
        inputs.orientation = .vertical
        inputs.alignment = .leading
        inputs.spacing = 6

        if creating {
            let guidance = NSTextField(wrappingLabelWithString: VeraText.text(
                "Use at least 12 characters and save the password somewhere safe. VeraData cannot recover it."
            ))
            guidance.textColor = .secondaryLabelColor
            guidance.preferredMaxLayoutWidth = width
            inputs.addArrangedSubview(guidance)
            guidance.widthAnchor.constraint(equalTo: inputs.widthAnchor).isActive = true
            inputs.setCustomSpacing(16, after: guidance)
        }
        addField(password, label: "Vault password", to: inputs)
        if creating {
            inputs.setCustomSpacing(14, after: password)
            addField(confirmation, label: "Confirm password", to: inputs)

            feedback.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            feedback.preferredMaxLayoutWidth = width
            inputs.addArrangedSubview(feedback)
            feedback.widthAnchor.constraint(equalTo: inputs.widthAnchor).isActive = true
            feedback.heightAnchor.constraint(equalToConstant: 34).isActive = true
            inputs.setCustomSpacing(10, after: confirmation)
        }

        // NSAlert sizes the accessory from its frame. Give both secure fields
        // the same explicit width and let their vertical stack determine height.
        updateValidation()
        inputs.widthAnchor.constraint(equalToConstant: width).isActive = true
        inputs.frame = NSRect(x: 0, y: 0, width: width, height: inputs.fittingSize.height)
        alert.accessoryView = inputs
        alert.layout()
        alert.window.initialFirstResponder = password
        password.nextKeyView = creating ? confirmation : alert.buttons[0]
        if creating { confirmation.nextKeyView = alert.buttons[0] }
        updateValidation()
    }

    func run() -> String? {
        defer {
            password.stringValue = ""
            confirmation.stringValue = ""
        }
        guard alert.runModal() == .alertFirstButtonReturn,
              validationMessage == nil else { return nil }
        return password.stringValue
    }

    private func addField(_ field: NSSecureTextField, label: String, to stack: NSStackView) {
        let title = NSTextField(labelWithString: VeraText.text(label))
        title.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        field.controlSize = .large
        field.font = .systemFont(ofSize: 15)
        field.delegate = self
        field.setAccessibilityLabel(VeraText.text(label))
        stack.addArrangedSubview(title)
        stack.addArrangedSubview(field)
        field.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        field.heightAnchor.constraint(equalToConstant: 30).isActive = true
    }

    private var validationMessage: String? {
        if !creating { return password.stringValue.isEmpty ? "" : nil }
        if password.stringValue.isEmpty { return "Enter a password to continue." }
        if password.stringValue.count < 12 {
            return "Use a vault password with at least 12 characters."
        }
        if confirmation.stringValue.isEmpty { return "Re-enter your password to confirm it." }
        if password.stringValue != confirmation.stringValue {
            return "The vault passwords do not match."
        }
        return nil
    }

    func controlTextDidChange(_ notification: Notification) {
        updateValidation()
    }

    private func updateValidation() {
        let message = validationMessage
        alert.buttons[0].isEnabled = message == nil
        if creating {
            feedback.stringValue = VeraText.text(message ?? "Passwords match.")
            feedback.textColor = message != nil && !confirmation.stringValue.isEmpty ? .systemRed : .secondaryLabelColor
        }
    }
}
