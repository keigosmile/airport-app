import UIKit
import Capacitor

// Capacitor の標準の画面を継ぎ足して、自作の KVSPlugin を登録する
@objc(KVSBridgeViewController)
class KVSBridgeViewController: CAPBridgeViewController {
    override open func capacitorDidLoad() {
        bridge?.registerPluginInstance(KVSPlugin())
    }
}
