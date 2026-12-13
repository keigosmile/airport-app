import UIKit
import Capacitor

// Capacitor の標準の画面を継ぎ足して、自作の IAPPlugin を登録する
@objc(IAPBridgeViewController)
class IAPBridgeViewController: CAPBridgeViewController {
    override open func capacitorDidLoad() {
        bridge?.registerPluginInstance(IAPPlugin())
    }
}
