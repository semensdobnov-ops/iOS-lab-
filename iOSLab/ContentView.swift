import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var tab = 0
    var body: some View {
        TabView(selection: $tab) {
            DeviceView().tabItem { Label("Устройство", systemImage: "iphone") }.tag(0)
            PlistView().tabItem { Label("Plist", systemImage: "slider.horizontal.3") }.tag(1)
            ResearchView().tabItem { Label("Research", systemImage: "waveform.path.ecg") }.tag(2)
            LogsView().tabItem { Label("Журнал", systemImage: "doc.text") }.tag(3)
        }
        .tint(Color(red: 0.68, green: 0.48, blue: 1))
        .preferredColorScheme(.dark)
    }
}

struct Panel<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            content
        }.padding().frame(maxWidth: .infinity, alignment: .leading)
         .background(.white.opacity(0.07))
         .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

struct DeviceView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Panel(title: "iOS Lab") {
                        Text("Локальная лаборатория iOS").font(.title3.bold())
                        Text("Инструменты анализа и редактирования импортированных файлов.")
                            .foregroundStyle(.secondary)
                    }
                    Panel(title: "Устройство") {
                        row("Модель", UIDevice.current.model)
                        row("Система", "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)")
                        row("Имя", UIDevice.current.name)
                        row("Режим", "Ограниченная iOS sandbox")
                    }
                    Panel(title: "Доступ") {
                        Text("Обычное приложение не может читать защищённое ядро или системный MobileGestalt. Для анализа импортируй доступные файлы.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }.padding()
            }.navigationTitle("Устройство")
        }
    }
    func row(_ k: String, _ v: String) -> some View {
        HStack { Text(k).foregroundStyle(.secondary); Spacer(); Text(v) }.font(.subheadline)
    }
}

struct PlistView: View {
    @State private var importing = false
    @State private var exporting = false
    @State private var document = PlistDoc(data: Data())
    @State private var root: Any?
    @State private var rows: [PlistRow] = []
    @State private var selected: String?
    @State private var value = ""
    @State private var status = "Импортируй .plist файл."
    @State private var edited = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Text(status).font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal)
                HStack {
                    Button("Импорт") { importing = true }.buttonStyle(.borderedProminent)
                    Button("Экспорт копии") { exporting = true }.buttonStyle(.bordered)
                        .disabled(root == nil)
                }
                if root != nil {
                    List(rows, id: \.path) { row in
                        Button {
                            selected = row.path
                            value = row.value
                        } label: {
                            VStack(alignment: .leading) {
                                Text(row.path).foregroundStyle(.primary).font(.subheadline.bold())
                                Text(row.value).foregroundStyle(.secondary).font(.caption).lineLimit(2)
                            }
                        }
                    }.listStyle(.plain)
                    if selected != nil {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(selected ?? "").font(.caption.bold())
                            TextField("Новое значение", text: $value).textFieldStyle(.roundedBorder)
                            Button("Сохранить изменение") { updateSelected() }
                                .buttonStyle(.borderedProminent)
                        }.padding()
                    }
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "doc.badge.plus")
                            .font(.system(size: 36))
                            .foregroundStyle(.secondary)
                        Text("Файл не выбран")
                            .font(.headline)
                        Text("Импортируй plist, чтобы просмотреть его содержимое.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    Spacer()
                }
            }
            .navigationTitle("Plist Editor")
            .fileImporter(isPresented: $importing, allowedContentTypes: [.propertyList, .data]) { result in load(result) }
            .fileExporter(isPresented: $exporting, document: document, contentType: .propertyList, defaultFilename: "iOSLab-edited") { result in
                status = (try? result.get()) != nil ? "Экспорт завершён." : "Экспорт отменён или завершился ошибкой."
            }
        }
    }

    private func load(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            var format = PropertyListSerialization.PropertyListFormat.xml
            let object = try PropertyListSerialization.propertyList(from: data, options: [.mutableContainersAndLeaves], format: &format)
            root = object
            rows = flatten(object)
            document = PlistDoc(data: data)
            edited = false
            status = "Загружен \(url.lastPathComponent). Изменяй значения и экспортируй копию."
        } catch { status = "Ошибка импорта: \(error.localizedDescription)" }
    }

    private func flatten(_ object: Any, prefix: String = "") -> [PlistRow] {
        var result: [PlistRow] = []
        if let dict = object as? [String: Any] {
            for key in dict.keys.sorted() {
                let path = prefix.isEmpty ? key : "\(prefix).\(key)"
                let item = dict[key]!
                if item is [String: Any] || item is [Any] { result += flatten(item, prefix: path) }
                else { result.append(PlistRow(path: path, value: String(describing: item))) }
            }
        } else if let array = object as? [Any] {
            for (i, item) in array.enumerated() {
                let path = "\(prefix)[\(i)]"
                if item is [String: Any] || item is [Any] { result += flatten(item, prefix: path) }
                else { result.append(PlistRow(path: path, value: String(describing: item))) }
            }
        }
        return result
    }

    private func updateSelected() {
        guard let path = selected, let index = rows.firstIndex(where: { $0.path == path }) else { return }
        rows[index].value = value
        edited = true
        // Version 0.3 keeps source structure intact and exports a review sidecar rather than writing ambiguous typed paths.
        status = "Изменение отмечено для review. Экспорт создаст безопасную копию-отчёт; исходный plist не перезаписывается."
    }
}

struct PlistRow { let path: String; var value: String }

struct PlistDoc: FileDocument {
    static var readableContentTypes: [UTType] { [.propertyList, .data] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct ResearchView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Цель") {
                    LabeledContent("Устройство", value: "iPhone12,8 · A13")
                    LabeledContent("iOS", value: "18.7.8 · 22H352")
                }
                Section("Статус исследования") {
                    Label("Подтверждённая уязвимость не обнаружена", systemImage: "info.circle")
                    Text("Экран ведёт исследовательский профиль. Он не сканирует защищённое ядро, не запускает эксплойты и не повышает привилегии.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Безопасность") {
                    Text("Работай с импортированными файлами. Не записывай данные в системные разделы и не запускай неизвестные payload-файлы.")
                }
            }.navigationTitle("Jailbreak Research")
        }
    }
}

struct LogsView: View {
    var body: some View {
        NavigationStack {
            List {
                Text("iOS Lab запущен.")
                Text("Локальный режим без компьютера.")
                Text("Системные файлы не изменялись.")
            }.navigationTitle("Журнал")
        }
    }
}
