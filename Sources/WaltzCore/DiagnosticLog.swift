import Foundation

public enum DiagnosticLog {
    public static func reading(_ observation: Observation, width: Int, height: Int) -> String {
        let scores = observation.heartScores.map { String(format: "%.3f", $0) }.joined(separator: "/")
        return "\(width)×\(height) \(observation.scene.rawValue) 人物=\(observation.character ?? "未知") 爱心=\(observation.hearts.map(String.init) ?? "?")/3 红色覆盖率=\(scores)"
    }

    public static func export(from source: URL, to destination: URL, header: String) throws {
        guard source.resolvingSymlinksInPath() != destination.resolvingSymlinksInPath() else {
            throw CocoaError(.fileWriteFileExists)
        }
        let file = try FileHandle(forReadingFrom: source)
        defer { try? file.close() }
        let size = try file.seekToEnd()
        let start = size > 2_000_000 ? size - 2_000_000 : 0
        try file.seek(toOffset: start)
        let data = try file.readToEnd() ?? Data()
        let rows = String(decoding: data, as: UTF8.self).split(separator: "\n")
            .dropFirst(start == 0 ? 0 : 1).suffix(3000)
        guard !rows.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        try (header + "\n" + rows.joined(separator: "\n") + "\n")
            .write(to: destination, atomically: true, encoding: .utf8)
    }
}
