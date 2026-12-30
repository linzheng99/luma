import Foundation

public enum Folder {
    public static let extensions: Set<String> = [
        "jpg", "jpeg", "jpe", "jfif", "png", "webp", "heic", "heif", "avif",
        "gif", "tif", "tiff", "bmp", "ico", "icns", "jp2", "jpf", "jpx"
    ]
    public static func accepts(_ file: URL) -> Bool {
        extensions.contains(file.pathExtension.lowercased())
    }

    public static func scan(_ directory: URL) throws -> [URL] {
        let entries = try FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles])
        return entries.compactMap { file -> (String, URL)? in
            guard accepts(file), (try? file.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true else { return nil }
            // Preserve the caller's spelling (e.g. /var vs /private/var).
            let name = file.lastPathComponent
            return (name, directory.appendingPathComponent(name, isDirectory: false))
        }.sorted {
            let order = $0.0.localizedStandardCompare($1.0)
            return order == .orderedSame ? $0.0 < $1.0 : order == .orderedAscending
        }.map(\.1)
    }
}
