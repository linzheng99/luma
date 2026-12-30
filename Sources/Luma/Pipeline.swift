import AppKit
import LumaKit

/// All mutable state and the caches live on the main thread. Only ImageIO work
/// crosses the queue boundary. Completed work is checked again after dispatch.
@MainActor final class Pipeline {
    private static func queue(_ name: String, _ priority: QualityOfService, _ concurrency: Int) -> OperationQueue {
        let q = OperationQueue()
        q.name = "Luma." + name
        q.qualityOfService = priority
        q.maxConcurrentOperationCount = concurrency
        return q
    }

    private let foreground = queue("Preview", .userInitiated, 2)
    private let tiles = queue("Thumbnails", .userInitiated, 2)
    private let prefetch = queue("Neighbors", .utility, 1)
    private let sampling = queue("Color", .userInitiated, 1)
    private let thumbs = BoundedCache<URL, Frame>(bytes: 56 << 20, count: 240)
    private let neighbors = BoundedCache<URL, Frame>(bytes: 44 << 20, count: 6)
    private var pending: [URL: (Operation, Int)] = [:]
    private var warm: [URL: Operation] = [:]
    private var broken: Set<URL> = []
    private var version = UUID()
    var cachedBytes: Int { thumbs.cost + neighbors.cost }
    var pendingCount: Int { pending.count }
    var warmingCount: Int { warm.count }

    func clear() {
        version = UUID()
        [foreground, tiles, prefetch, sampling].forEach { $0.cancelAllOperations() }
        pending.removeAll()
        warm.removeAll()
        thumbs.removeAll()
        neighbors.removeAll()
        broken.removeAll()
    }

    private func enqueue<T>(_ queue: OperationQueue, task: @escaping () throws -> T,
                            completion: @escaping (Result<T,Error>) -> Void) -> Operation {
        let marker = version
        let operation = BlockOperation()
        operation.addExecutionBlock { [weak self, weak operation] in
            guard let op = operation, !op.isCancelled else { return }
            let result = autoreleasepool { Result(catching: task) }
            guard !op.isCancelled else { return }
            DispatchQueue.main.async { [weak self] in
                guard !op.isCancelled, self?.version == marker else { return }
                completion(result)
            }
        }
        queue.addOperation(operation)
        return operation
    }

    func load(_ url: URL, limit: Int, done: @escaping (Result<Frame,Error>) -> Void) -> Operation {
        warm.removeValue(forKey: url)?.cancel()
        return enqueue(foreground, task: { try ImageDecoder.read(url, limit: limit) }, completion: done)
    }

    func proxy(_ url: URL) -> Frame? { neighbors[url] ?? thumbs[url] }

    func warmUp(_ list: [URL]) {
        let wanted = Set(list)
        for url in Array(warm.keys) where !wanted.contains(url) { warm.removeValue(forKey: url)?.cancel() }
        for url in list where warm[url] == nil && neighbors[url] == nil && !broken.contains(url) {
            warm[url] = enqueue(prefetch, task: { try ImageDecoder.read(url, limit: 1408) }) { [weak self] result in
                guard let self else { return }
                self.warm.removeValue(forKey: url)
                if case let .success(frame) = result { self.neighbors.insert(frame, for: url, cost: frame.cost) }
            }
        }
    }

    func keepThumbnails(_ urls: Set<URL>) {
        for key in Array(pending.keys) where !urls.contains(key) {
            pending.removeValue(forKey: key)?.0.cancel()
        }
    }

    func failed(_ url: URL) -> Bool { broken.contains(url) }

    func thumb(_ url: URL, limit: Int, ready: @escaping () -> Void) -> Frame? {
        let frame = thumbs[url]
        if let f = frame, f.resolution + 1 >= min(f.info.longest, limit) { return f }
        if broken.contains(url) || (pending[url]?.1 ?? 0) >= limit { return frame }
        pending[url]?.0.cancel()
        let operation = enqueue(tiles, task: { try ImageDecoder.read(url, limit: limit) }) { [weak self] result in
            guard let self else { return }
            self.pending.removeValue(forKey: url)
            switch result {
            case .success(let frame): self.thumbs.insert(frame, for: url, cost: frame.cost)
            case .failure: self.broken.insert(url)
            }
            ready()
        }
        pending[url] = (operation, limit)
        return frame
    }

    func sample(_ url: URL, at p: CGPoint, done: @escaping (Result<Pixel, Error>) -> Void) {
        sampling.cancelAllOperations()
        _ = enqueue(sampling, task: { try ImageDecoder.sample(url, at: p) }, completion: done)
    }
}
