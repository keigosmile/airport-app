import Foundation
import StoreKit
import Capacitor

// 「広告を消す」（買い切りの課金）をJavaScriptから使うための小さなプラグイン（StoreKit 2）。
//   product()  → { id, price, name }          商品の情報（価格はAppleが端末の国に合わせて返す）
//   status()   → { owned }                    購入済みか（Appleの記録から確認。返金されていれば false）
//   purchase() → { result, owned }            result: success / cancelled / pending / failed
//   restore()  → { owned }                    購入の復元（Appleに問い合わせて確認する）
//   addListener("changed") → { owned }        ほかの端末での購入や、承認待ちの購入が完了したとき
@objc(IAPPlugin)
public class IAPPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "IAPPlugin"
    public let jsName = "IAP"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "product", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "status", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "purchase", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "restore", returnType: CAPPluginReturnPromise)
    ]

    private static let productId = "com.keigosmile.kuukouseiha.removeads"
    private var updatesTask: Task<Void, Never>?

    override public func load() {
        // アプリの外で完了した購入（承認待ちだったもの、ほかの端末での購入）を拾う
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result {
                    await t.finish()
                    let owned = await IAPPlugin.isOwned()
                    self?.notifyListeners("changed", data: ["owned": owned])
                }
            }
        }
    }

    deinit { updatesTask?.cancel() }

    // 購入済みか。Appleの記録（取引）を見る。返金・取り消しされたものは数えない
    private static func isOwned() async -> Bool {
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == productId, t.revocationDate == nil {
                return true
            }
        }
        return false
    }

    @objc func product(_ call: CAPPluginCall) {
        Task {
            do {
                let list = try await Product.products(for: [IAPPlugin.productId])
                if let p = list.first {
                    call.resolve(["id": p.id, "price": p.displayPrice, "name": p.displayName])
                } else {
                    call.reject("商品が見つかりません")
                }
            } catch {
                call.reject("商品を取得できません: \(error.localizedDescription)")
            }
        }
    }

    @objc func status(_ call: CAPPluginCall) {
        Task {
            let owned = await IAPPlugin.isOwned()
            call.resolve(["owned": owned])
        }
    }

    @objc func purchase(_ call: CAPPluginCall) {
        Task {
            do {
                guard let p = try await Product.products(for: [IAPPlugin.productId]).first else {
                    call.reject("商品が見つかりません")
                    return
                }
                let result = try await p.purchase()
                switch result {
                case .success(let verification):
                    switch verification {
                    case .verified(let t):
                        await t.finish()
                        call.resolve(["result": "success", "owned": true])
                    case .unverified:
                        call.resolve(["result": "failed", "owned": false])
                    }
                case .userCancelled:
                    call.resolve(["result": "cancelled", "owned": false])
                case .pending:
                    call.resolve(["result": "pending", "owned": false])
                @unknown default:
                    call.resolve(["result": "failed", "owned": false])
                }
            } catch {
                call.reject("購入できませんでした: \(error.localizedDescription)")
            }
        }
    }

    @objc func restore(_ call: CAPPluginCall) {
        Task {
            do {
                try await AppStore.sync()
            } catch {
                // サインインの確認をやめた、通信できない、など。確認できた分だけ返す
            }
            let owned = await IAPPlugin.isOwned()
            call.resolve(["owned": owned])
        }
    }
}
