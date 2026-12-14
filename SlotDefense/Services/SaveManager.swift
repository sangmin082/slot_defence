import Foundation
import SlotDefenseCore

/// 진행 상황을 Application Support/save.json 에 저장한다 (쓰기 전 이전 파일을 .bak 으로 보관).
enum SaveManager {
    static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("SlotDefense", isDirectory: true)
    }

    static var fileURL: URL { directory.appendingPathComponent("save.json") }
    static var backupURL: URL { directory.appendingPathComponent("save.bak.json") }

    static func load() -> SaveData {
        for url in [fileURL, backupURL] {
            if let data = try? Data(contentsOf: url), let save = try? SaveData.decode(data) {
                return save
            }
        }
        return SaveData()
    }

    static func save(_ save: SaveData) {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try save.encoded()
            if FileManager.default.fileExists(atPath: fileURL.path) {
                try? FileManager.default.removeItem(at: backupURL)
                try? FileManager.default.copyItem(at: fileURL, to: backupURL)
            }
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            print("저장 실패: \(error)")
        }
    }

    static func reset() {
        try? FileManager.default.removeItem(at: fileURL)
        try? FileManager.default.removeItem(at: backupURL)
    }
}
