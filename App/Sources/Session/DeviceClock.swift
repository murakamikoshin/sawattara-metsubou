import Foundation
import LocalAuthentication
import MetsubouCore

enum DeviceClock {
    private static let timebase: mach_timebase_info_data_t = {
        var t = mach_timebase_info_data_t()
        mach_timebase_info(&t)
        return t
    }()

    /// 端末が眠っていても進み、時計の設定を変えてもずれない秒数
    static var mono: Double {
        Double(mach_continuous_time()) * Double(timebase.numer) / Double(timebase.denom) / 1_000_000_000
    }

    static var now: ClockReading { ClockReading(mono: mono, bootID: bootID) }

    /// 起動ごとに変わるID。読めない端末では nil(そのときは mono の逆戻りで再起動を見分ける)
    static let bootID: String? = {
        var size = 0
        guard sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0, size > 1 else { return nil }
        var buf = [CChar](repeating: 0, count: size)
        guard sysctlbyname("kern.bootsessionuuid", &buf, &size, nil, 0) == 0 else { return nil }
        let s = String(cString: buf)
        return s.isEmpty ? nil : s
    }()

    /// Face ID / Touch ID を使っている端末は、ロックするとすぐ鍵がかかる(パスコードだけの端末は、かかるまでの時間を延ばせる)
    static var locksAtOnce: Bool {
        let c = LAContext()
        var e: NSError?
        if c.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &e) { return true }
        return e?.code == LAError.biometryLockout.rawValue
    }

    static var hasPasscode: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }
}
