import Foundation

// MARK: - Tiny deterministic audio synth (music bed + SFX)

@inline(__always) func lcgNoise(_ i: Int, _ seed: UInt64 = 1) -> Double {
    var x = UInt64(bitPattern: Int64(i)) &* 6364136223846793005 &+ (seed &* 1442695040888963407)
    x ^= x >> 33
    x = x &* 0xff51afd7ed558ccd
    x ^= x >> 33
    return Double(x & 0xFFFFFF) / 8388608.0 - 1.0
}

@inline(__always) func softNoise(_ i: Int, _ seed: UInt64 = 1) -> Double {
    (lcgNoise(i, seed) + lcgNoise(i - 1, seed) + lcgNoise(i - 2, seed) + lcgNoise(i - 3, seed)) / 4.0
}

struct Mixer {
    var L: [Double]
    var R: [Double]
    let sr = 44100

    init(dur: Double) {
        let n = Int(dur * 44100)
        L = [Double](repeating: 0, count: n)
        R = L
    }

    mutating func add(at: Double, dur: Double, pan: Double = 0, _ gen: (Double, Int) -> Double) {
        let i0 = max(0, Int(at * Double(sr)))
        let i1 = min(L.count, i0 + Int(dur * Double(sr)))
        if i1 <= i0 { return }
        let ang = (pan + 1) * Double.pi / 4
        let gl = cos(ang) * 1.414
        let gr = sin(ang) * 1.414
        for i in i0..<i1 {
            let x = Double(i - i0) / Double(sr)
            let v = gen(x, i)
            L[i] += v * gl
            R[i] += v * gr
        }
    }
}

func sfxClick(_ m: inout Mixer, at t: Double, amp: Double = 0.22, pitch: Double = 1700) {
    m.add(at: t, dur: 0.09) { x, i in
        let click = (sin(2 * .pi * pitch * x) * 0.45 + lcgNoise(i, 7) * 0.45) * exp(-x / 0.009)
        let thump = sin(2 * .pi * 150 * x) * exp(-x / 0.022) * 0.7
        return amp * (click + thump * 0.7)
    }
}

func sfxTick(_ m: inout Mixer, at t: Double, amp: Double = 0.12) {
    m.add(at: t, dur: 0.06) { x, i in
        (sin(2 * .pi * 900 * x) * 0.6 + softNoise(i, 3) * 0.5) * exp(-x / 0.012) * amp
    }
}

func sfxHold(_ m: inout Mixer, at t: Double, dur d: Double, amp: Double = 0.075) {
    m.add(at: t, dur: d) { x, _ in
        let p = x / d
        let f = 180 + 320 * p * p
        let env = min(1, x / 0.08) * min(1, max(0, (d - x) / 0.08))
        let v = sin(2 * .pi * f * x) * 0.7 + sin(2 * .pi * f * 1.5 * x) * 0.2
        return amp * env * v * (0.8 + 0.2 * sin(2 * .pi * 7 * x))
    }
}

func sfxWhoosh(_ m: inout Mixer, at t: Double, amp: Double = 0.16) {
    m.add(at: t, dur: 0.42) { x, i in
        let env = min(1, x / 0.03) * exp(-x / 0.13)
        let tone = sin(2 * .pi * (700 - 420 * x / 0.42) * x) * 0.35
        return amp * env * (softNoise(i, 11) * 0.8 + tone)
    }
}

func sfxChime(_ m: inout Mixer, at t: Double, amp: Double = 0.14, notes: [Double] = [1318.5, 1975.5]) {
    for (k, f) in notes.enumerated() {
        m.add(at: t + Double(k) * 0.085, dur: 1.1) { x, _ in
            let env = min(1, x / 0.004) * exp(-x / 0.28)
            let v = sin(2 * .pi * f * x) + 0.35 * sin(2 * .pi * f * 2.0 * x) * exp(-x / 0.08) + 0.2 * sin(2 * .pi * f * 2.76 * x)
            return amp * env * v * 0.6
        }
    }
}

func sfxSwell(_ m: inout Mixer, at t: Double, amp: Double = 0.09) {
    let freqs: [Double] = [220, 329.63, 440, 659.25]
    for (i, f) in freqs.enumerated() {
        m.add(at: t, dur: 1.2, pan: i % 2 == 0 ? -0.25 : 0.25) { x, _ in
            let p = min(1, x / 1.2)
            let env = sin(.pi * p)
            return amp * env * sin(2 * .pi * f * x) * 0.55
        }
    }
}

func sfxPop(_ m: inout Mixer, at t: Double, amp: Double = 0.11) {
    m.add(at: t, dur: 0.12) { x, _ in
        let f = 500 + 500 * min(1, x / 0.06)
        return amp * exp(-x / 0.03) * sin(2 * .pi * f * x)
    }
}

func writeWav(L: [Double], R: [Double], to path: String) {
    let sr = 44100
    let n = min(L.count, R.count)
    var samples = [Int16](repeating: 0, count: n * 2)
    for i in 0..<n {
        samples[i * 2] = Int16(max(-1, min(1, L[i])) * 32767)
        samples[i * 2 + 1] = Int16(max(-1, min(1, R[i])) * 32767)
    }
    var data = Data(capacity: 44 + n * 4)
    func u32(_ v: UInt32) { var x = v.littleEndian; data.append(Data(bytes: &x, count: 4)) }
    func u16(_ v: UInt16) { var x = v.littleEndian; data.append(Data(bytes: &x, count: 2)) }
    data.append("RIFF".data(using: .ascii)!)
    u32(UInt32(36 + n * 4))
    data.append("WAVEfmt ".data(using: .ascii)!)
    u32(16); u16(1); u16(2); u32(UInt32(sr)); u32(UInt32(sr * 4)); u16(4); u16(16)
    data.append("data".data(using: .ascii)!)
    u32(UInt32(n * 4))
    samples.withUnsafeBufferPointer { p in
        data.append(UnsafeBufferPointer(start: UnsafeRawPointer(p.baseAddress!).assumingMemoryBound(to: UInt8.self), count: n * 4))
    }
    try! data.write(to: URL(fileURLWithPath: path))
    print("wrote \(path)")
}

func synthAudio(portrait: Bool, outPath: String) {
    let dur = portrait ? 40.0 : 50.0
    var m = Mixer(dur: dur + 0.5)

    // ---- music bed ----
    let chords: [[Double]] = [
        [55.0, 110.0, 164.81, 196.0, 261.63],   // Am7
        [43.65, 87.31, 130.81, 164.81, 220.0],  // Fmaj7
        [65.41, 130.81, 164.81, 196.0, 246.94], // Cmaj7
        [49.0, 98.0, 146.83, 164.81, 196.0],    // G6
    ]
    var ci = 0
    var st = 0.0
    while st < dur {
        let chord = chords[ci % 4]
        let cd = 4.0
        for (vi, f) in chord.enumerated() {
            let amp = vi == 0 ? 0.085 : 0.030
            m.add(at: st, dur: cd, pan: vi % 2 == 0 ? -0.15 : 0.15) { x, _ in
                let env = min(1, x / 0.9) * min(1, max(0, (cd - x) / 1.0))
                let trem = 0.85 + 0.15 * sin(2 * .pi * 0.11 * x + Double(vi))
                let s = sin(2 * .pi * f * x) + 0.25 * sin(2 * .pi * f * 1.0012 * x) + 0.12 * sin(2 * .pi * f * 2 * x)
                return amp * env * trem * s
            }
        }
        let arp: [Double] = [chord[2] * 2, chord[3] * 2, chord[4] * 2, chord[3] * 2]
        var k = 0.0
        while k < cd - 0.01 {
            let seq = Int(k / 0.5) % arp.count
            let f = arp[seq]
            let bt = st + k
            if bt > 1.5 && bt < dur - 1.5 {
                m.add(at: bt, dur: 0.45, pan: seq % 2 == 0 ? 0.3 : -0.3) { x, _ in
                    let env = min(1, x / 0.006) * exp(-x / 0.11)
                    return 0.030 * env * (sin(2 * .pi * f * x) + 0.35 * sin(2 * .pi * f * 2 * x))
                }
            }
            k += 0.5
        }
        ci += 1
        st += 4.0
    }

    // music global fades
    let n = m.L.count
    let sr = 44100
    for i in 0..<n {
        let t = Double(i) / Double(sr)
        let fi = min(1, t / 0.8)
        let fo = min(1, max(0, (dur - t) / 2.6))
        let g = fi * fo
        m.L[i] *= g
        m.R[i] *= g
    }

    // ---- SFX ----
    if portrait {
        sfxClick(&m, at: 0.85); sfxClick(&m, at: 3.45); sfxClick(&m, at: 4.15); sfxClick(&m, at: 4.8)
        sfxClick(&m, at: 7.28, amp: 0.24, pitch: 1200)
        sfxHold(&m, at: 7.36, dur: 1.78, amp: 0.07)
        sfxTick(&m, at: 9.16, amp: 0.1)
        sfxWhoosh(&m, at: 9.22)
        sfxChime(&m, at: 9.34, amp: 0.13)
        sfxSwell(&m, at: 10.0)
        sfxChime(&m, at: 10.32, amp: 0.12)
        sfxClick(&m, at: 12.4, amp: 0.18)
        sfxClick(&m, at: 14.42, amp: 0.2, pitch: 1200)
        sfxHold(&m, at: 14.5, dur: 1.86, amp: 0.055)
        sfxTick(&m, at: 16.38, amp: 0.1)
        sfxWhoosh(&m, at: 16.42, amp: 0.14)
        sfxPop(&m, at: 16.95)
        sfxClick(&m, at: 17.55)
        sfxWhoosh(&m, at: 17.68)
        sfxChime(&m, at: 17.98, amp: 0.13)
        sfxClick(&m, at: 22.15)
        sfxWhoosh(&m, at: 22.3)
        sfxChime(&m, at: 22.68, amp: 0.13)
        sfxTick(&m, at: 28.6, amp: 0.13)
        sfxPop(&m, at: 29.5)
        sfxPop(&m, at: 31.3)
        sfxWhoosh(&m, at: 33.12, amp: 0.12)
        sfxChime(&m, at: 33.42, amp: 0.12)
        sfxSwell(&m, at: 35.0)
        sfxChime(&m, at: 35.34, amp: 0.12)
        sfxPop(&m, at: 36.35)
    } else {
        sfxClick(&m, at: 1.05); sfxClick(&m, at: 4.5); sfxClick(&m, at: 5.3); sfxClick(&m, at: 6.05)
        sfxClick(&m, at: 9.3, amp: 0.24, pitch: 1200)
        sfxHold(&m, at: 9.38, dur: 1.86, amp: 0.07)
        sfxTick(&m, at: 11.24, amp: 0.1)
        sfxWhoosh(&m, at: 11.28)
        sfxChime(&m, at: 11.4, amp: 0.13)
        sfxSwell(&m, at: 13.0)
        sfxChime(&m, at: 13.34, amp: 0.12)
        sfxClick(&m, at: 15.75, amp: 0.18)
        sfxClick(&m, at: 18.75, amp: 0.2, pitch: 1200)
        sfxHold(&m, at: 18.84, dur: 3.48, amp: 0.05)
        sfxTick(&m, at: 22.36, amp: 0.09)
        sfxClick(&m, at: 20.05)
        sfxWhoosh(&m, at: 20.2)
        sfxChime(&m, at: 20.62, amp: 0.13)
        sfxClick(&m, at: 26.0)
        sfxWhoosh(&m, at: 26.15)
        sfxChime(&m, at: 26.48, amp: 0.13)
        sfxPop(&m, at: 28.25)
        sfxPop(&m, at: 28.4)
        sfxTick(&m, at: 34.2, amp: 0.13)
        sfxPop(&m, at: 35.45)
        sfxPop(&m, at: 38.35)
        sfxPop(&m, at: 40.35)
        sfxSwell(&m, at: 43.0)
        sfxChime(&m, at: 43.34, amp: 0.12)
        sfxPop(&m, at: 45.0)
        sfxTick(&m, at: 45.6, amp: 0.1)
    }

    // trim to dur
    let total = Int(dur * Double(sr))
    var L = Array(m.L.prefix(total))
    var R = Array(m.R.prefix(total))

    // normalize
    var peak: Double = 0
    for i in 0..<total {
        peak = max(peak, abs(L[i]), abs(R[i]))
    }
    if peak > 0.001 {
        let g = 0.86 / peak
        for i in 0..<total {
            L[i] *= g
            R[i] *= g
        }
    }
    // final edge fades
    let fadeN = Int(0.05 * Double(sr))
    for i in 0..<fadeN {
        let g = Double(i) / Double(fadeN)
        L[i] *= g; R[i] *= g
        let j = total - 1 - i
        L[j] *= g; R[j] *= g
    }
    writeWav(L: L, R: R, to: outPath)
}