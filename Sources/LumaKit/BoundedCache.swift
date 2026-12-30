import Foundation

/// Single-owner LRU for the handful of frames in a viewport. Limits apply immediately.
public final class BoundedCache<Key: Hashable, Value> {
    private struct Entry {
        let value: Value
        let bytes: Int
        var tick: UInt64
    }
    private var entries: [Key: Entry] = [:]
    private let maxBytes, maxCount: Int
    private var clock: UInt64 = 0
    public private(set) var cost = 0

    public init(bytes: Int, count: Int) {
        maxBytes = max(0, bytes)
        maxCount = max(0, count)
    }

    public subscript(key: Key) -> Value? {
        guard let value = entries[key]?.value else { return nil }
        clock &+= 1
        entries[key]?.tick = clock
        return value
    }

    public func insert(_ value: Value, for key: Key, cost bytes: Int) {
        guard bytes >= 0, bytes <= maxBytes, maxCount > 0 else { return }
        cost -= entries.removeValue(forKey: key)?.bytes ?? 0
        while cost > maxBytes - bytes || entries.count >= maxCount {
            guard let oldest = entries.min(by: { $0.value.tick < $1.value.tick }) else { break }
            cost -= oldest.value.bytes
            entries.removeValue(forKey: oldest.key)
        }
        clock &+= 1
        entries[key] = Entry(value: value, bytes: bytes, tick: clock)
        cost += bytes
    }

    public func removeAll() {
        entries.removeAll(keepingCapacity: false)
        cost = 0
    }
}
