import SwiftUI

struct SettingsView: View {
    @AppStorage("geminiApiKey") private var apiKey: String = ""
    @AppStorage("demoMode") private var demoMode: Bool = false
    @Environment(\.dismiss) private var dismiss

    @State private var draftKey: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Gemini API Key") {
                    SecureField("Paste API key", text: $draftKey)
                    Button("Save Key") {
                        apiKey = draftKey.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                    .buttonStyle(.borderedProminent)
                }
                Section("Demo") {
                    Toggle("Demo Preview Mode", isOn: $demoMode)
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .onAppear { draftKey = apiKey }
    }
}