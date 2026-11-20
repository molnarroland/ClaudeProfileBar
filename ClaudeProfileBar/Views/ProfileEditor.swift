import SwiftUI

/// Sheet for adding a profile or changing its name, type and icon.
/// The folders are shown but can't be edited: they're named once, when the profile is added.
struct ProfileEditor: View {
    enum Mode: Identifiable {
        case add(ProfileKind)
        case edit(Profile)

        var id: String {
            switch self {
            case .add(let kind):     "add-\(kind.rawValue)"
            case .edit(let profile): profile.id
            }
        }
    }

    let mode: Mode
    /// Saves the profile. Throwing keeps the sheet open and shows the error.
    let save: (_ name: String, _ kind: ProfileKind, _ symbol: String) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var kind: ProfileKind
    @State private var symbol: String
    @State private var error: String?

    init(mode: Mode, save: @escaping (_ name: String, _ kind: ProfileKind, _ symbol: String) throws -> Void) {
        self.mode = mode
        self.save = save
        switch mode {
        case .add(let kind):
            _name = State(initialValue: "")
            _kind = State(initialValue: kind)
            _symbol = State(initialValue: kind.defaultSymbol)
        case .edit(let profile):
            _name = State(initialValue: profile.name)
            _kind = State(initialValue: profile.kind)
            _symbol = State(initialValue: profile.symbol)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Form {
                Section {
                    TextField("Name", text: $name, prompt: Text("Side project"))
                    Picker("Type", selection: $kind) {
                        ForEach(ProfileKind.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section("Icon") {
                    iconGrid
                    TextField("SF Symbol", text: $symbol)
                    if !symbolIsValid {
                        Text("No SF Symbol has this name.")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
                Section {
                    LabeledContent("Desktop") { Text(folders.desktop).monospaced() }
                    LabeledContent("Code") { Text(folders.code).monospaced() }
                } header: {
                    Text("Folders")
                } footer: {
                    Text(foldersFooter)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let error {
                    Text(error)
                        .foregroundStyle(.red)
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save", action: commit)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
            }
            .padding([.horizontal, .bottom], 20)
        }
        .frame(width: 400)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Pieces

    private var iconGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 6), spacing: 5) {
            ForEach(Profile.suggestedSymbols, id: \.self) { candidate in
                let selected = candidate == symbol
                Button { symbol = candidate } label: {
                    Image(systemName: candidate)
                        .frame(width: 30, height: 30)
                        .foregroundStyle(selected ? kind.tint : .primary)
                        .background(selected ? kind.tint.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(candidate)
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: Logic

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var symbolIsValid: Bool { Profile.isValidSymbol(symbol) }

    private var canSave: Bool { !trimmedName.isEmpty && symbolIsValid }

    /// Existing folders when editing; the names a new profile would get when adding.
    private var folders: (desktop: String, code: String) {
        switch mode {
        case .edit(let profile):
            return (profile.desktopFolderName, profile.displayCodeConfigPath)
        case .add:
            guard let preview = Profile.new(name: trimmedName, kind: kind, symbol: symbol) else { return ("–", "–") }
            return (preview.desktopFolderName, preview.displayCodeConfigPath)
        }
    }

    private var foldersFooter: String {
        switch mode {
        case .edit: "Folders keep their names when you rename a profile, so its sign-ins stay."
        case .add:  "Named after the profile. Folders left by a removed profile with the same name are reused."
        }
    }

    private func commit() {
        do {
            try save(trimmedName, kind, symbol)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

#Preview("Add") {
    ProfileEditor(mode: .add(.personal)) { _, _, _ in }
}

#Preview("Edit") {
    ProfileEditor(mode: .edit(PreviewData.sideProject)) { _, _, _ in }
}
