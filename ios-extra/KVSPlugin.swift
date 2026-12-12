import Foundation
import Capacitor

// iCloud のキーバリュー保存（NSUbiquitousKeyValueStore）をJavaScriptから使うための小さなプラグイン。
// 空港制覇の記録（小さなJSON）を、端末ごとのキーでiCloudに置く。
@objc(KVSPlugin)
public class KVSPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "KVSPlugin"
    public let jsName = "KVS"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "all", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "set", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "remove", returnType: CAPPluginReturnPromise)
    ]

    private var store: NSUbiquitousKeyValueStore { NSUbiquitousKeyValueStore.default }

    override public func load() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(storeChanged(_:)),
            name: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: store
        )
        store.synchronize()
    }

    @objc private func storeChanged(_ notification: Notification) {
        notifyListeners("change", data: [:])
    }

    // iCloudに入っている「文字列の値」をすべて返す（{ items: { キー: 値 } }）
    @objc func all(_ call: CAPPluginCall) {
        store.synchronize()
        var items: [String: String] = [:]
        for (key, value) in store.dictionaryRepresentation {
            if let s = value as? String { items[key] = s }
        }
        // iCloudにサインインしていて、このアプリでiCloudが使える状態か（nil なら使えない）
        let available = FileManager.default.ubiquityIdentityToken != nil
        call.resolve(["items": items, "available": available])
    }

    @objc func set(_ call: CAPPluginCall) {
        guard let key = call.getString("key"), let value = call.getString("value") else {
            call.reject("key と value が必要です")
            return
        }
        store.set(value, forKey: key)
        let ok = store.synchronize()
        call.resolve(["ok": ok, "available": FileManager.default.ubiquityIdentityToken != nil])
    }

    @objc func remove(_ call: CAPPluginCall) {
        guard let key = call.getString("key") else {
            call.reject("key が必要です")
            return
        }
        store.removeObject(forKey: key)
        store.synchronize()
        call.resolve()
    }
}
