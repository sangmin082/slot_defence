import Foundation
import SlotDefenseCore

/// iCloud 키-값 저장소로 기기 사이에 진행 상황을 맞춘다.
/// 로그인한 Apple 계정의 iCloud 를 쓰며, 서버·회원가입은 없다. iCloud 를 끈 기기에서는 조용히 아무것도 안 한다.
@MainActor
final class CloudSync {
    static let shared = CloudSync()
    private let store = NSUbiquitousKeyValueStore.default
    private let key = "save.v1"
    private var observer: NSObjectProtocol?
    /// 원격 저장이 바뀌었을 때 (합친 저장을 넘긴다)
    var onRemoteChange: ((SaveData) -> Void)?
    private var pending: SaveData?
    private var flushScheduled = false

    var isAvailable: Bool { FileManager.default.ubiquityIdentityToken != nil }

    func start() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: store, queue: .main
        ) { [weak self] note in
            let reason = note.userInfo?[NSUbiquitousKeyValueStoreChangeReasonKey] as? Int
            MainActor.assumeIsolated {
                guard let self, reason != NSUbiquitousKeyValueStoreQuotaViolationChange,
                      let remote = self.remote() else { return }
                self.onRemoteChange?(remote)
            }
        }
        store.synchronize()
    }

    /// iCloud 에 있는 저장 (없거나 못 읽으면 nil)
    func remote() -> SaveData? {
        guard let data = store.data(forKey: key) else { return nil }
        return try? SaveData.decode(data)
    }

    /// 로컬 저장을 iCloud 에 올린다. 잦은 저장을 1초에 한 번으로 묶는다.
    func push(_ save: SaveData) {
        pending = save
        guard !flushScheduled else { return }
        flushScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.flush()
        }
    }

    /// 앱이 백그라운드로 갈 때 바로 올린다
    func flush() {
        flushScheduled = false
        guard let save = pending else { return }
        pending = nil
        // 그 사이 다른 기기가 올린 것이 있으면 합쳐서 올린다
        let merged = remote().map { save.merged(with: $0) } ?? save
        guard let data = try? merged.encoded(), data.count < 900_000 else { return }
        store.set(data, forKey: key)
        store.synchronize()
        if merged != save { onRemoteChange?(merged) }
    }
}
