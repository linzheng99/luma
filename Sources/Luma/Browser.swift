import AppKit
import LumaKit

@MainActor final class Browser {
    enum Change { case opened, expanded, selected, layout }
    private(set) var state = Selection()
    private(set) var directory: URL?
    private(set) var scanning = false
    private(set) var warning: String?
    private(set) var needsAccess = false
    var changed: (Change) -> Void = { _ in }
    private var ticket = UUID()
    private let scanner: OperationQueue = {
        let q = OperationQueue()
        q.qualityOfService = .userInitiated
        q.maxConcurrentOperationCount = 2
        q.name = "Luma.Folder"
        return q
    }()

    func open(_ items: [URL]) {
        let local = items.filter(\.isFileURL)
        guard let first = local.first else { return }
        let isFolder = local.count == 1 && (first.hasDirectoryPath || (try? first.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true)
        var seen: Set<String> = []
        let images = isFolder ? [] : local.filter { Folder.accepts($0) && seen.insert($0.path).inserted }
        guard isFolder || !images.isEmpty else {
            warning = "请选择支持的图片或文件夹"
            changed(.expanded)
            return
        }
        begin(images, in: isFolder ? first : (images.count == 1 ? first.deletingLastPathComponent() : nil))
    }

    private func begin(_ initial: [URL], in folder: URL?) {
        ticket = UUID()
        scanner.cancelAllOperations()
        directory = folder
        scanning = folder != nil
        warning = nil
        needsAccess = false
        state.open(initial)
        changed(.opened)
        guard let folder else { return }
        let tag = ticket
        let operation = BlockOperation()
        operation.addExecutionBlock { [weak operation, weak self] in
            guard operation?.isCancelled == false else { return }
            let result = Result { try Folder.scan(folder) }
            guard operation?.isCancelled == false else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.ticket == tag else { return }
                self.scanning = false
                switch result {
                case .success(var list):
                    // A directly opened hidden file remains viewable, without exposing other hidden files.
                    if let requested = initial.first, !list.contains(requested) {
                        if let i = list.firstIndex(where: { $0.path == requested.path }) { list[i] = requested }
                        else { list.insert(requested, at: 0) }
                    }
                    self.state.expand(list)
                    if list.isEmpty { self.warning = "这个文件夹内没有可预览的图片" }
                case .failure:
                    self.needsAccess = true
                    self.warning = "无法浏览相邻图片，请重新选择文件夹"
                }
                self.changed(.expanded)
            }
        }
        scanner.addOperation(operation)
    }

    func reload() {
        if let directory {
            let retained = state.current.flatMap { FileManager.default.fileExists(atPath: $0.path) ? [$0] : nil } ?? []
            begin(retained, in: directory)
        } else if let url = state.current {
            let files = state.files.filter { FileManager.default.fileExists(atPath: $0.path) }
            begin(files, in: nil)
            if let i = files.firstIndex(of: url) { select(i) }
        }
    }

    func clear() { begin([], in: nil) }

    func show(_ mode: DisplayMode) {
        guard mode != state.mode, !state.files.isEmpty else { return }
        state.show(mode)
        if state.mode == mode { changed(.layout) }
    }

    func select(_ index: Int) {
        guard state.files.indices.contains(index), index != state.index else { return }
        state.select(index)
        changed(.selected)
    }

    func step(_ amount: Int) {
        let previous = state.index
        state.step(amount)
        if state.index != previous { changed(.selected) }
    }

    func swap() { state.swap(); changed(.layout) }
}
