import SwiftUI
import UniformTypeIdentifiers

/// Companion UI for exporting the preference file consumed by the jailbreak tweak.
/// The IPA itself cannot change values returned by other processes.
struct VersionSpooferView: View {
    @State private var targetVersion = "18.0"
    @State private var enabled = true
    @State private var document = PlistDoc(data: Data())
    @State private var exporting = false
    @State private var status = "Профиль ещё не экспортирован."

    var body: some View {
        NavigationStack {
            Form {
                Section("Профиль подмены") {
                    HStack {
                        Text("Версия iOS")
                        Spacer()
                        TextField("18.0", text: $targetVersion)
                            .multilineTextAlignment(.trailing)
                            .keyboardType(.decimalPad)
                            .frame(maxWidth: 110)
                    }
                    Toggle("Включить после установки твика", isOn: $enabled)
                    LabeledContent("Режим", value: "Системные API")
                    LabeledContent("Настоящая версия", value: UIDevice.current.systemVersion)
                }

                Section("Что будет подменяться") {
                    Label("UIDevice.systemVersion", systemImage: "checkmark.circle")
                    Label("NSProcessInfo.operatingSystemVersion", systemImage: "checkmark.circle")
                    Label("MobileGestalt · ProductVersion", systemImage: "checkmark.circle")
                    Text("Подмена действует только в процессах, куда загружен твик. Другие способы проверки, номер сборки и серверные проверки могут показать настоящую систему.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Экспорт настроек") {
                    Button {
                        exportProfile()
                    } label: {
                        Label("Экспортировать профиль .plist", systemImage: "square.and.arrow.up")
                    }
                    .disabled(!isValidVersion(targetVersion))

                    Text(status)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Совместимость устройства") {
                    LabeledContent("Модель", value: "iPhone SE (2nd generation)")
                    LabeledContent("Идентификатор", value: "iPhone12,8")
                    LabeledContent("Чип", value: "A13 Bionic")
                    Text("На iOS 18.7.8 для этой модели сейчас не подтверждена совместимая jailbreak-среда. Поэтому профиль можно подготовить, но он не активирует подмену на обычной iOS.")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }

                Section("После появления совместимой среды") {
                    Text("Установить пакет твика, скопировать экспортированный файл в /var/mobile/Library/Preferences/com.ioslab.versionspoofer.plist и перезапустить SpringBoard и приложения. Не редактируй SystemVersion.plist.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Version Spoofer")
            .fileExporter(
                isPresented: $exporting,
                document: document,
                contentType: .propertyList,
                defaultFilename: "iOSLab-VersionSpoofer"
            ) { result in
                switch result {
                case .success:
                    status = "Профиль экспортирован. Это файл настроек, а не активатор твика."
                case .failure(let error):
                    status = "Ошибка экспорта: \(error.localizedDescription)"
                }
            }
        }
    }

    private func exportProfile() {
        let version = targetVersion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidVersion(version) else {
            status = "Введи версию в формате 18.0 или 18.0.1."
            return
        }

        let profile: [String: Any] = [
            "SchemaVersion": 1,
            "Enabled": enabled,
            "ProductVersion": version,
            "Mode": "SystemWide"
        ]

        do {
            let data = try PropertyListSerialization.data(
                fromPropertyList: profile,
                format: .xml,
                options: 0
            )
            document = PlistDoc(data: data)
            status = "Файл готов к экспорту."
            exporting = true
        } catch {
            status = "Не удалось создать профиль: \(error.localizedDescription)"
        }
    }

    private func isValidVersion(_ value: String) -> Bool {
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard (2...3).contains(parts.count) else { return false }
        return parts.allSatisfy { !$0.isEmpty && $0.allSatisfy(\.isNumber) }
    }
}
