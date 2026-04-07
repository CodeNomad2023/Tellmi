import SwiftUI
import UIKit

struct EditableTitleView: View {
    @State private var isEditing = false
    @State private var draftText: String
    @FocusState private var isFocused: Bool

    let text: String
    let font: Font
    let onCommit: (String) -> Void

    init(text: String, font: Font = .headline, onCommit: @escaping (String) -> Void) {
        self.text = text
        self.font = font
        self.onCommit = onCommit
        _draftText = State(initialValue: text)
    }

    var body: some View {
        Group {
            if isEditing {
                TextField("Name", text: $draftText)
                    .font(font)
                    .focused($isFocused)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { commit() }
                    .onAppear {
                        DispatchQueue.main.async {
                            isFocused = true
                            UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil)
                        }
                    }
                    .onChange(of: isFocused) { _, focused in
                        if focused {
                            DispatchQueue.main.async {
                                UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil)
                            }
                        } else {
                            commit()
                        }
                    }
            } else {
                Text(text)
                    .font(font)
                    .foregroundColor(.primary)
                    .onTapGesture {
                        draftText = text
                        isEditing = true
                        isFocused = true
                    }
            }
        }
        .onChange(of: text) { _, newValue in
            if !isEditing { draftText = newValue }
        }
    }

    private func commit() {
        let cleaned = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleaned.isEmpty, cleaned != text {
            onCommit(cleaned)
        }
        draftText = text
        isEditing = false
        isFocused = false
    }
}
