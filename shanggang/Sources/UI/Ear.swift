struct EarError: LocalizedError { var text: String; var errorDescription: String? { text } }
import AVFoundation
import Speech

// 听你说一句话，变成字。能在手机里认就不上传；停一下就当说完了
@MainActor @Observable final class Ear {
    var text = ""
    var on = false
    var trouble = ""
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var req: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var hush: Task<Void, Never>?
    @ObservationIgnored private var asking = false

    func start() {
        guard !on, !asking else { return }
        text = ""; trouble = ""; asking = true
        Task { @MainActor in
            let ok = await Self.allowed(); asking = false
            guard ok else { trouble = "没有打开麦克风或者语音识别。去手机的「设置」里打开，或者直接打字。"; return }
            listen()
        }
    }
    // 两个都要点了允许才行
    nonisolated private static func allowed() async -> Bool {
        let a = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in SFSpeechRecognizer.requestAuthorization { @Sendable s in c.resume(returning: s == .authorized) } }
        guard a else { return false }
        return await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in AVAudioApplication.requestRecordPermission { @Sendable b in c.resume(returning: b) } }
    }
    private func listen() {
        guard let r = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN")), r.isAvailable else { trouble = "现在听不了，直接打字吧。"; return }
        do {
            let s = AVAudioSession.sharedInstance()
            try s.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker, .allowBluetoothA2DP]); try s.setActive(true, options: .notifyOthersOnDeactivation)
            let q = SFSpeechAudioBufferRecognitionRequest(); q.shouldReportPartialResults = true; q.taskHint = .dictation; q.requiresOnDeviceRecognition = r.supportsOnDeviceRecognition
            q.contextualStrings = ["膝盖", "半小时", "只有哑铃", "没有器械", "肩膀", "没睡好"]
            let e = AVAudioEngine(), f = e.inputNode.outputFormat(forBus: 0)
            guard f.sampleRate > 0, f.channelCount > 0 else { throw EarError(text: "没有麦克风") }
            Self.tap(e.inputNode, f, q); e.prepare(); try e.start()
            engine = e; req = q; on = true; wait(6)
            task = r.recognitionTask(with: q) { @Sendable [weak self] res, err in
                let t = res?.bestTranscription.formattedString, end = res?.isFinal ?? false || err != nil
                Task { @MainActor in self?.heard(t, end) }
            }
        } catch { close(); trouble = "麦克风打不开，直接打字吧。" }
    }
    nonisolated private static func tap(_ n: AVAudioInputNode, _ f: AVAudioFormat, _ q: SFSpeechAudioBufferRecognitionRequest) { n.installTap(onBus: 0, bufferSize: 1024, format: f) { @Sendable b, _ in q.append(b) } }
    private func heard(_ t: String?, _ end: Bool) {
        guard on else { return }
        if let t, !t.isEmpty, t != text { text = t; wait(1.6) }
        if end { stop() }
    }
    private func wait(_ s: Double) { hush?.cancel(); hush = Task { @MainActor [weak self] in try? await Task.sleep(for: .seconds(s)); if !Task.isCancelled { self?.stop() } } }
    func stop() { guard on else { return }; close(); if text.isEmpty { trouble = "没听到声音，再说一次，或者打字。" }; on = false }
    private func close() {
        hush?.cancel(); hush = nil; req?.endAudio(); task?.cancel(); task = nil; req = nil
        if let e = engine { e.stop(); e.inputNode.removeTap(onBus: 0) }; engine = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation); Feel.prepare()
    }
}
