import SwiftUI
import UniformTypeIdentifiers
import Darwin
import CoreFoundation

struct ContentView: View {
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            DeviceView().tabItem { Label("Устройство", systemImage: "iphone") }.tag(0)
            PlistView().tabItem { Label("Plist", systemImage: "slider.horizontal.3") }.tag(1)
            ResearchView().tabItem { Label("Research", systemImage: "waveform.path.ecg") }.tag(2)
            LogsView().tabItem { Label("Журнал", systemImage: "doc.text") }.tag(3)
            VersionSpooferView().tabItem { Label("Версия iOS", systemImage: "app.badge.checkmark") }.tag(4)
        }
        .tint(Color(red: 0.68, green: 0.48, blue: 1))
        .preferredColorScheme(.dark)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
    }
}

struct Panel<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            content
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

// MARK: - Device identity

private struct HardwareIdentity {
    let name: String
    let identifier: String
    let chip: String

    static var current: HardwareIdentity {
        let identifier = machineIdentifier()
        switch identifier {
        case "iPhone12,8":
            return HardwareIdentity(
                name: "iPhone SE (2nd generation)",
                identifier: identifier,
                chip: "A13 Bionic"
            )
        case "iPhone12,1":
            return HardwareIdentity(name: "iPhone 11", identifier: identifier, chip: "A13 Bionic")
        case "iPhone12,3":
            return HardwareIdentity(name: "iPhone 11 Pro", identifier: identifier, chip: "A13 Bionic")
        case "iPhone12,5":
            return HardwareIdentity(name: "iPhone 11 Pro Max", identifier: identifier, chip: "A13 Bionic")
        default:
            return HardwareIdentity(
                name: UIDevice.current.model,
                identifier: identifier,
                chip: "Не определён"
            )
        }
    }

    private static func machineIdentifier() -> String {
        var size = 0
        guard sysctlbyname("hw.machine", nil, &size, nil, 0) == 0, size > 0 else {
            return "Неизвестно"
        }

        var machine = [CChar](repeating: 0, count: size)
        let result = machine.withUnsafeMutableBufferPointer { buffer in
            sysctlbyname("hw.machine", buffer.baseAddress, &size, nil, 0)
        }

        guard result == 0 else { return "Неизвестно" }
        return String(cString: machine)
    }
}

struct DeviceView: View {
    private var hardware: HardwareIdentity { HardwareIdentity.current }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Panel(title: "iOS Lab") {
                        Text("Локальная лаборатория iOS").font(.title3.bold())
                        Text("Инструменты анализа и редактирования импортированных файлов.")
                            .foregroundStyle(.secondary)
                        Text("Версия 0.5").font(.caption).foregroundStyle(.secondary)
                    }

                    Panel(title: "Устройство") {
                        row("Модель", hardware.name)
                        row("Идентификатор", hardware.identifier)
                        row("Процессор", hardware.chip)
                        row("Система", "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)")
                        row("Имя", UIDevice.current.name)
                        row("Режим", "Ограниченная iOS sandbox")
                    }

                    Panel(title: "Доступ") {
                        Text("Обычное приложение не может читать защищённое ядро или системный MobileGestalt. Для анализа импортируй доступные файлы.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding()
            }
            .navigationTitle("Устройство")
        }
    }

    private func row(_ key: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(key).foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value).multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
    }
}

// MARK: - Property list editor

private enum PlistPathComponent: Hashable {
    case key(String)
    case index(Int)
}

private struct PlistRow: Identifiable {
    let components: [PlistPathComponent]
    let summary: String
    let typeName: String

    var id: String {
        guard !components.isEmpty else { return "root" }
        return components.map {
            switch $0 {
            case .key(let key): return "k:\(key)"
            case .index(let index): return "i:\(index)"
            }
        }.joined(separator: "/")
    }

    var depth: Int { components.count }

    var path: String {
        guard !components.isEmpty else { return "Корень" }
        return components.map {
            switch $0 {
            case .key(let key):
                return key.replacingOccurrences(of: ".", with: "\\.")
            case .index(let index):
                return "[\(index)]"
            }
        }.joined(separator: ".")
    }
}

private enum PlistEditableType: String, CaseIterable, Identifiable {
    case string = "Строка"
    case integer = "Целое число"
    case real = "Дробное число"
    case boolean = "Boolean"
    case dictionary = "Словарь"
    case array = "Массив"

    var id: String { rawValue }
}

private enum PlistEditorError: LocalizedError {
    case invalidRoot
    case invalidInteger
    case invalidReal
    case duplicateKey
    case emptyKey
    case unsupportedValue
    case invalidPath

    var errorDescription: String? {
        switch self {
        case .invalidRoot: return "Корнем plist должен быть словарь или массив."
        case .invalidInteger: return "Введи корректное целое число."
        case .invalidReal: return "Введи корректное дробное число."
        case .duplicateKey: return "Такой ключ уже существует."
        case .emptyKey: return "Имя ключа не может быть пустым."
        case .unsupportedValue: return "Этот тип данных нельзя изменить в редакторе."
        case .invalidPath: return "Элемент больше не существует."
        }
    }
}

private struct PlistRowLabel: View {
    let row: PlistRow
    let isSelected: Bool
    let isExpanded: Bool

    private var isContainer: Bool {
        row.typeName == "Словарь" || row.typeName == "Массив"
    }

    private var symbol: String {
        if row.typeName == "Словарь" { return "folder" }
        if row.typeName == "Массив" { return "list.bullet" }
        if row.typeName == "Дата" { return "calendar" }
        if row.typeName.hasPrefix("Данные") { return "doc.zipper" }
        if row.typeName == "Boolean" { return "switch.2" }
        return "text.alignleft"
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).foregroundStyle(.purple)
            VStack(alignment: .leading, spacing: 3) {
                Text(row.path)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text("\(row.typeName) · \(row.summary)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            if isContainer {
                Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            } else if isSelected {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.purple)
            }
        }
        .padding(.vertical, 9)
        .padding(.leading, CGFloat(row.depth) * 12)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isSelected ? Color.purple.opacity(0.18) : Color.white.opacity(0.045))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

struct PlistView: View {
    @State private var importing = false
    @State private var exporting = false
    @State private var document = PlistDoc(data: Data())
    @State private var root: Any?
    @State private var rows: [PlistRow] = []
    @State private var selectedPath: [PlistPathComponent]?
    @State private var expandedPaths: Set<String> = ["root"]
    @State private var searchText = ""

    @State private var editType: PlistEditableType = .string
    @State private var editText = ""
    @State private var editBoolean = false

    @State private var newChildKey = ""
    @State private var newChildType: PlistEditableType = .string
    @State private var newChildText = ""
    @State private var newChildBoolean = false

    @State private var plistFormat: PropertyListSerialization.PropertyListFormat = .xml
    @State private var exportName = "iOSLab-edited"
    @State private var status = "Импортируй .plist файл."

    var body: some View {
        NavigationStack {
            editorLayout
                .navigationTitle("Plist Editor")
                .sheet(isPresented: $importing) {
                    PlistDocumentPicker { result in
                        importing = false
                        if let result {
                            load(result)
                        }
                    }
                }
                .fileExporter(isPresented: $exporting, document: document, contentType: .propertyList, defaultFilename: exportName) { result in
                    handleExport(result)
                }
        }
    }

    private var editorLayout: some View {
        VStack(spacing: 10) {
            actionButtons
            statusLabel
            fileContent
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
    }

    private var actionButtons: some View {
        HStack(spacing: 10) {
            Button { importing = true } label: {
                Label("Импорт", systemImage: "square.and.arrow.down")
            }
            .buttonStyle(.borderedProminent)

            Button { exporting = true } label: {
                Label("Экспорт .plist", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(.bordered)
            .disabled(root == nil)
        }
        .padding(.horizontal)
    }

    private var statusLabel: some View {
        Text(status)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)
    }

    @ViewBuilder
    private var fileContent: some View {
        if root != nil {
            treeContent
        } else {
            emptyContent
        }
    }

    private var treeContent: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Поиск по ключам и значениям", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityLabel("Очистить поиск")
                }
            }
            .padding(10)
            .background(.white.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal)

            HStack {
                Text(searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                     ? "\(rows.count) элементов"
                     : "\(displayedRows.count) строк в результатах")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if !searchText.isEmpty {
                    Button("Сбросить") { searchText = "" }
                        .font(.caption)
                }
            }
            .padding(.horizontal)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 7) {
                    ForEach(displayedRows) { row in
                        VStack(alignment: .leading, spacing: 8) {
                            plistRowButton(row)
                            if let root,
                               selectedPath == row.components,
                               let selected = value(at: row.components, in: root) {
                                selectedEditor(path: row.components, value: selected)
                            }
                        }
                    }
                    if displayedRows.isEmpty {
                        Text("Совпадений не найдено.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 24)
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var displayedRows: [PlistRow] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidates = query.isEmpty ? rows : rows.filter {
            $0.path.localizedCaseInsensitiveContains(query) ||
            $0.summary.localizedCaseInsensitiveContains(query) ||
            $0.typeName.localizedCaseInsensitiveContains(query)
        }

        guard !query.isEmpty else {
            return rows.filter { isVisible($0, expanded: expandedPaths) }
        }

        var requiredIDs = Set<String>()
        var searchExpanded = expandedPaths

        for row in candidates {
            requiredIDs.insert(row.id)
            if !row.components.isEmpty {
                for depth in 0..<row.components.count {
                    let ancestor = Array(row.components.prefix(depth))
                    let ancestorID = pathID(ancestor)
                    requiredIDs.insert(ancestorID)
                    searchExpanded.insert(ancestorID)
                }
            }
        }

        return rows.filter {
            requiredIDs.contains($0.id) && isVisible($0, expanded: searchExpanded)
        }
    }

    private func isVisible(_ row: PlistRow, expanded: Set<String>) -> Bool {
        guard !row.components.isEmpty else { return true }
        for depth in 0..<row.components.count {
            let ancestor = Array(row.components.prefix(depth))
            if !expanded.contains(pathID(ancestor)) { return false }
        }
        return true
    }

    private func pathID(_ components: [PlistPathComponent]) -> String {
        guard !components.isEmpty else { return "root" }
        return components.map {
            switch $0 {
            case .key(let key): return "k:\(key)"
            case .index(let index): return "i:\(index)"
            }
        }.joined(separator: "/")
    }

    private func plistRowButton(_ row: PlistRow) -> some View {
        Button { select(row) } label: {
            PlistRowLabel(
                row: row,
                isSelected: selectedPath == row.components,
                isExpanded: expandedPaths.contains(row.id)
            )
        }
        .buttonStyle(.plain)
    }

    private var emptyContent: some View {
        VStack(spacing: 10) {
            Image(systemName: "doc.badge.plus")
                .font(.system(size: 36))
                .foregroundStyle(.secondary)
            Text("Файл не выбран").font(.headline)
            Text("Импортируй plist, чтобы просмотреть и редактировать его содержимое.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private func handleExport(_ result: Result<URL, Error>) {
        switch result {
        case .success:
            status = "Экспорт завершён. Исходный файл не изменён."
        case .failure(let error):
            status = "Ошибка экспорта: \(error.localizedDescription)"
        }
    }

    @ViewBuilder
    private func selectedEditor(path: [PlistPathComponent], value: Any) -> some View {
        if let type = editableType(for: value) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Редактирование значения").font(.headline)
                Text(displayPath(path)).font(.caption).foregroundStyle(.secondary)

                Picker("Тип данных", selection: $editType) {
                    Text(PlistEditableType.string.rawValue).tag(PlistEditableType.string)
                    Text(PlistEditableType.integer.rawValue).tag(PlistEditableType.integer)
                    Text(PlistEditableType.real.rawValue).tag(PlistEditableType.real)
                    Text(PlistEditableType.boolean.rawValue).tag(PlistEditableType.boolean)
                }
                .pickerStyle(.menu)

                if editType == .boolean {
                    Toggle("Значение", isOn: $editBoolean)
                } else {
                    TextField("Значение", text: $editText)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(editType == .integer ? .numberPad :
                                        editType == .real ? .decimalPad : .default)
                }

                HStack {
                    Button("Сохранить") { saveSelectedValue(path: path) }
                        .buttonStyle(.borderedProminent)
                    Button("Удалить") { deleteSelected(path: path) }
                        .buttonStyle(.bordered)
                        .tint(.red)
                        .disabled(path.isEmpty)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 16))
        } else if let dictionary = value as? [String: Any] {
            containerEditor(path: path, isDictionary: true, count: dictionary.count)
        } else if let array = value as? [Any] {
            containerEditor(path: path, isDictionary: false, count: array.count)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text("Просмотр значения").font(.headline)
                Text(displayPath(path)).font(.caption).foregroundStyle(.secondary)
                Text(summary(for: value)).font(.subheadline)
                Text("Этот тип пока доступен только для просмотра.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("Удалить") { deleteSelected(path: path) }
                    .buttonStyle(.bordered)
                    .tint(.red)
                    .disabled(path.isEmpty)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private func containerEditor(
        path: [PlistPathComponent],
        isDictionary: Bool,
        count: Int
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(isDictionary ? "Словарь · \(count) элементов" : "Массив · \(count) элементов")
                .font(.headline)
            Text(displayPath(path)).font(.caption).foregroundStyle(.secondary)

            if isDictionary {
                TextField("Имя нового ключа", text: $newChildKey)
                    .textFieldStyle(.roundedBorder)
            }

            Picker("Тип нового элемента", selection: $newChildType) {
                ForEach(PlistEditableType.allCases) { type in
                    Text(type.rawValue).tag(type)
                }
            }
            .pickerStyle(.menu)

            if newChildType == .boolean {
                Toggle("Значение", isOn: $newChildBoolean)
            } else if newChildType != .dictionary && newChildType != .array {
                TextField("Значение нового элемента", text: $newChildText)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(newChildType == .integer ? .numberPad :
                                    newChildType == .real ? .decimalPad : .default)
            }

            Button("Добавить элемент") { addChild(to: path, isDictionary: isDictionary) }
                .buttonStyle(.borderedProminent)

            if !path.isEmpty {
                Button("Удалить этот контейнер") { deleteSelected(path: path) }
                    .buttonStyle(.bordered)
                    .tint(.red)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func load(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let access = url.startAccessingSecurityScopedResource()
            defer {
                if access { url.stopAccessingSecurityScopedResource() }
            }

            let data = try Data(contentsOf: url)
            var format = PropertyListSerialization.PropertyListFormat.xml
            let object = try PropertyListSerialization.propertyList(
                from: data,
                options: [.mutableContainersAndLeaves],
                format: &format
            )

            guard object is [String: Any] || object is [Any] else {
                throw PlistEditorError.invalidRoot
            }

            root = object
            expandedPaths = ["root"]
            searchText = ""
            rows = flatten(object)
            selectedPath = []
            plistFormat = format
            document = PlistDoc(data: data)
            exportName = url.deletingPathExtension().lastPathComponent + "-edited"
            status = "Открыт \(url.lastPathComponent). Изменения можно сохранить в отдельный файл."
            selectRoot(object)
        } catch {
            status = "Ошибка импорта: \(error.localizedDescription)"
        }
    }

    private func selectRoot(_ object: Any) {
        if let type = editableType(for: object) {
            editType = type
            editText = valueText(object)
            editBoolean = (object as? NSNumber)?.boolValue ?? false
        }
    }

    private func select(_ row: PlistRow) {
        selectedPath = row.components
        guard let root, let value = value(at: row.components, in: root) else { return }

        let isContainer = value is [String: Any] || value is [Any]
        if isContainer {
            if expandedPaths.contains(row.id) {
                expandedPaths.remove(row.id)
            } else {
                expandedPaths.insert(row.id)
            }
        }

        if let type = editableType(for: value) {
            editType = type
            editText = valueText(value)
            editBoolean = (value as? NSNumber)?.boolValue ?? false
        }
        newChildKey = ""
        newChildText = ""
        newChildBoolean = false
        newChildType = .string
    }

    private func flatten(
        _ object: Any,
        path: [PlistPathComponent] = []
    ) -> [PlistRow] {
        var result = [PlistRow(
            components: path,
            summary: summary(for: object),
            typeName: typeName(for: object)
        )]

        if let dictionary = object as? [String: Any] {
            for key in dictionary.keys.sorted() {
                guard let child = dictionary[key] else { continue }
                result += flatten(child, path: path + [.key(key)])
            }
        } else if let array = object as? [Any] {
            for (index, child) in array.enumerated() {
                result += flatten(child, path: path + [.index(index)])
            }
        }

        return result
    }

    private func typeName(for value: Any) -> String {
        if value is [String: Any] { return "Словарь" }
        if value is [Any] { return "Массив" }
        if value is String { return "Строка" }
        if let number = value as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return "Boolean" }
            let encoding = String(cString: number.objCType)
            return ["f", "d"].contains(encoding) ? "Дробное число" : "Целое число"
        }
        if value is Date { return "Дата" }
        if let data = value as? Data { return "Данные · \(data.count) байт" }
        return "Неизвестный тип"
    }

    private func summary(for value: Any) -> String {
        if let dictionary = value as? [String: Any] { return "\(dictionary.count) ключей" }
        if let array = value as? [Any] { return "\(array.count) элементов" }
        if let string = value as? String { return string.isEmpty ? "Пустая строка" : string }
        if let number = value as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                return number.boolValue ? "true" : "false"
            }
            return number.stringValue
        }
        if let date = value as? Date {
            return DateFormatter.localizedString(from: date, dateStyle: .medium, timeStyle: .short)
        }
        if let data = value as? Data { return "\(data.count) байт" }
        return String(describing: value)
    }

    private func editableType(for value: Any) -> PlistEditableType? {
        if value is String { return .string }
        if let number = value as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return .boolean }
            let encoding = String(cString: number.objCType)
            return ["f", "d"].contains(encoding) ? .real : .integer
        }
        return nil
    }

    private func valueText(_ value: Any) -> String {
        if let string = value as? String { return string }
        if let number = value as? NSNumber { return number.stringValue }
        return String(describing: value)
    }

    private func displayPath(_ path: [PlistPathComponent]) -> String {
        guard !path.isEmpty else { return "Корень" }
        return path.map {
            switch $0 {
            case .key(let key): return key
            case .index(let index): return "[\(index)]"
            }
        }.joined(separator: ".")
    }

    private func value(
        at path: [PlistPathComponent],
        in object: Any
    ) -> Any? {
        guard let first = path.first else { return object }
        let remaining = Array(path.dropFirst())

        switch first {
        case .key(let key):
            guard let dictionary = object as? [String: Any],
                  let child = dictionary[key] else { return nil }
            return value(at: remaining, in: child)
        case .index(let index):
            guard let array = object as? [Any], array.indices.contains(index) else { return nil }
            return value(at: remaining, in: array[index])
        }
    }

    private func replacing(
        _ object: Any,
        at path: [PlistPathComponent],
        with newValue: Any
    ) throws -> Any {
        guard let first = path.first else { return newValue }
        let remaining = Array(path.dropFirst())

        switch first {
        case .key(let key):
            guard var dictionary = object as? [String: Any],
                  let child = dictionary[key] else { throw PlistEditorError.invalidPath }
            dictionary[key] = try replacing(child, at: remaining, with: newValue)
            return dictionary
        case .index(let index):
            guard var array = object as? [Any], array.indices.contains(index) else {
                throw PlistEditorError.invalidPath
            }
            array[index] = try replacing(array[index], at: remaining, with: newValue)
            return array
        }
    }

    private func makeValue(
        type: PlistEditableType,
        text: String,
        boolean: Bool
    ) throws -> Any {
        switch type {
        case .string:
            return text
        case .integer:
            guard let number = Int(text.trimmingCharacters(in: .whitespacesAndNewlines)) else {
                throw PlistEditorError.invalidInteger
            }
            return number
        case .real:
            guard let number = Double(text.trimmingCharacters(in: .whitespacesAndNewlines)),
                  number.isFinite else {
                throw PlistEditorError.invalidReal
            }
            return number
        case .boolean:
            return boolean
        case .dictionary:
            return [String: Any]()
        case .array:
            return [Any]()
        }
    }

    private func saveSelectedValue(path: [PlistPathComponent]) {
        guard let root, editType == .string || editType == .integer ||
                editType == .real || editType == .boolean else { return }
        do {
            let newValue = try makeValue(type: editType, text: editText, boolean: editBoolean)
            let updated = try replacing(root, at: path, with: newValue)
            commit(updated, message: "Изменение сохранено в памяти. Экспортируй копию plist.")
        } catch {
            status = "Не удалось сохранить значение: \(error.localizedDescription)"
        }
    }

    private func addChild(to path: [PlistPathComponent], isDictionary: Bool) {
        guard let root, let parent = value(at: path, in: root) else { return }

        do {
            let newValue = try makeValue(
                type: newChildType,
                text: newChildText,
                boolean: newChildBoolean
            )
            let updatedParent: Any

            if isDictionary, var dictionary = parent as? [String: Any] {
                let key = newChildKey.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !key.isEmpty else { throw PlistEditorError.emptyKey }
                guard dictionary[key] == nil else { throw PlistEditorError.duplicateKey }
                dictionary[key] = newValue
                updatedParent = dictionary
            } else if !isDictionary, var array = parent as? [Any] {
                array.append(newValue)
                updatedParent = array
            } else {
                throw PlistEditorError.invalidPath
            }

            let updated = try replacing(root, at: path, with: updatedParent)
            commit(updated, message: "Элемент добавлен. Экспортируй копию plist.")
            selectedPath = path
            newChildKey = ""
            newChildText = ""
            newChildBoolean = false
        } catch {
            status = "Не удалось добавить элемент: \(error.localizedDescription)"
        }
    }

    private func deleteSelected(path: [PlistPathComponent]) {
        guard !path.isEmpty, let root else {
            status = "Корневой объект удалить нельзя."
            return
        }

        let parentPath = Array(path.dropLast())
        guard let last = path.last,
              let parent = value(at: parentPath, in: root) else {
            status = PlistEditorError.invalidPath.localizedDescription ?? "Неверный путь."
            return
        }

        do {
            let updatedParent: Any
            switch last {
            case .key(let key):
                guard var dictionary = parent as? [String: Any] else {
                    throw PlistEditorError.invalidPath
                }
                dictionary.removeValue(forKey: key)
                updatedParent = dictionary
            case .index(let index):
                guard var array = parent as? [Any], array.indices.contains(index) else {
                    throw PlistEditorError.invalidPath
                }
                array.remove(at: index)
                updatedParent = array
            }

            let updated = try replacing(root, at: parentPath, with: updatedParent)
            commit(updated, message: "Элемент удалён. Экспортируй копию plist.")
            selectedPath = parentPath
        } catch {
            status = "Не удалось удалить элемент: \(error.localizedDescription)"
        }
    }

    private func commit(_ updatedRoot: Any, message: String) {
        do {
            let data = try PropertyListSerialization.data(
                fromPropertyList: updatedRoot,
                format: plistFormat,
                options: 0
            )
            root = updatedRoot
            rows = flatten(updatedRoot)
            document = PlistDoc(data: data)
            status = message
        } catch {
            status = "Ошибка формирования plist: \(error.localizedDescription)"
        }
    }
}


/// Системный выбор документов. asCopy: true передаёт приложению локальную копию,
/// поэтому чтение не зависит от временного security-scoped URL провайдера.
private struct PlistDocumentPicker: UIViewControllerRepresentable {
    let onPick: (Result<URL, Error>?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: [.propertyList, .data],
            asCopy: true
        )
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }

    func updateUIViewController(
        _ controller: UIDocumentPickerViewController,
        context: Context
    ) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: (Result<URL, Error>?) -> Void

        init(onPick: @escaping (Result<URL, Error>?) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(
            _ controller: UIDocumentPickerViewController,
            didPickDocumentsAt urls: [URL]
        ) {
            guard let url = urls.first else {
                onPick(nil)
                return
            }
            onPick(.success(url))
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onPick(nil)
        }
    }
}

struct PlistDoc: FileDocument {
    static var readableContentTypes: [UTType] { [.propertyList, .data] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// MARK: - Research and logs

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
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Безопасность") {
                    Text("Работай с импортированными файлами. Не записывай данные в системные разделы и не запускай неизвестные payload-файлы.")
                }
            }
            .navigationTitle("Jailbreak Research")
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
            }
            .navigationTitle("Журнал")
        }
    }
}
