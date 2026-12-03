import SwiftUI

/// List of saved salary splits with add, edit and delete.
struct IncomeTemplatesSheet: View {
    let jars: [TransferSheet.JarOption]
    let onDone: () -> Void

    @State private var templates = IncomeTemplateStore.all()
    @State private var editing: IncomeTemplate?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(templates) { template in
                        Button {
                            editing = template
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(template.name)
                                    .font(.system(size: 16))
                                    .foregroundStyle(Theme.ink)
                                Text(summary(template))
                                    .font(.system(size: 12))
                                    .foregroundStyle(Theme.secondary)
                                    .lineLimit(2)
                            }
                            .padding(.vertical, 2)
                        }
                        .listRowBackground(Theme.bg)
                    }
                    .onDelete { offsets in
                        for i in offsets { IncomeTemplateStore.delete(id: templates[i].id) }
                        templates = IncomeTemplateStore.all()
                    }
                    Button {
                        editing = IncomeTemplate(name: "")
                    } label: {
                        Label("New template", systemImage: "plus")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.accent)
                    }
                    .listRowBackground(Theme.bg)
                } footer: {
                    Text("A template fills the form in one tap. Write a percent of the salary (5%) or an amount (3000) for each jar, and pick a jar for the rest.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondary)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Templates")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { onDone() }
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.ink)
                }
            }
            .sheet(item: $editing) { template in
                IncomeTemplateEditor(template: template, jars: jars) { saved in
                    IncomeTemplateStore.upsert(saved)
                    templates = IncomeTemplateStore.all()
                    editing = nil
                } onCancel: {
                    editing = nil
                }
            }
        }
    }

    private func summary(_ template: IncomeTemplate) -> String {
        var parts = jars.compactMap { jar -> String? in
            guard jar.id != template.restJarId, let line = template.lines[jar.id],
                  IncomeTemplate.parse(line) != nil else { return nil }
            return "\(jar.name) \(line)"
        }
        if let rest = jars.first(where: { $0.id == template.restJarId }) {
            parts.append(String(localized: "rest → \(rest.name)"))
        }
        return parts.joined(separator: ", ")
    }
}

struct IncomeTemplateEditor: View {
    @State var template: IncomeTemplate
    let jars: [TransferSheet.JarOption]
    let onSave: (IncomeTemplate) -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Template name", text: $template.name)
                        .font(.system(size: 16))
                        .listRowBackground(Theme.bg)
                }
                Section {
                    ForEach(jars) { jar in
                        HStack {
                            Text(jar.name)
                                .font(.system(size: 16))
                                .foregroundStyle(Theme.ink)
                            Spacer()
                            if jar.id == template.restJarId {
                                Text("rest")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(Theme.accent)
                            } else {
                                TextField("0 or 5%", text: binding(for: jar.id))
                                    .font(Theme.serif(17))
                                    .keyboardType(.numbersAndPunctuation)
                                    .multilineTextAlignment(.trailing)
                                    .frame(maxWidth: 120)
                            }
                        }
                        .listRowBackground(Theme.bg)
                    }
                } header: {
                    Text("Jars")
                }
                Section {
                    Picker("The rest goes to", selection: $template.restJarId) {
                        Text("Nowhere").tag(UUID?.none)
                        ForEach(jars) { jar in
                            Text(jar.name).tag(UUID?.some(jar.id))
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(Theme.ink)
                    .listRowBackground(Theme.bg)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Template")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDoneButton()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onCancel() }
                        .foregroundStyle(Theme.secondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        template.name = template.name.trimmingCharacters(in: .whitespaces)
                        onSave(template)
                        Haptics.success()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.ink)
                    .disabled(template.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func binding(for id: UUID) -> Binding<String> {
        Binding(get: { template.lines[id] ?? "" },
                set: { template.lines[id] = $0.isEmpty ? nil : $0 })
    }
}
