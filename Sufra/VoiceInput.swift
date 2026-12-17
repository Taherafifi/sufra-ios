import AVFoundation
import Speech
import SwiftUI

/// Speaking a sentence into a field instead of typing it: the same job the web app's «اتكلم» button
/// does on المشتريات. The words land in the field, the parse runs on them when the sentence is
/// finished, and typing never has to touch this.
///
/// Nothing here runs until he presses the mic, and the first press is what asks iOS for the two
/// permissions. If either is refused the button says so in Arabic instead of doing nothing.
@MainActor
final class VoiceInput: ObservableObject {
    @Published private(set) var listening = false
    @Published private(set) var problem = ""

    /// The language the sentence is spoken in. The web app listens in ar-EG and so does this.
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "ar-EG"))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var tapped = false
    private var heard = ""
    private var onWords: ((String) -> Void)?
    private var onDone: ((String) -> Void)?

    /// Arabic recognition is a device capability, not a given: without it the button is off rather
    /// than failing when he presses it.
    var available: Bool { recognizer?.isAvailable == true }

    func start(onWords: @escaping (String) -> Void, onDone: @escaping (String) -> Void) {
        guard !listening else { return }
        problem = ""
        heard = ""
        self.onWords = onWords
        self.onDone = onDone
        SFSpeechRecognizer.requestAuthorization { status in
            Task { @MainActor in
                guard status == .authorized else {
                    self.problem = "السمع مش مسموح للتطبيق. فعّله من إعدادات iOS ← سُفرة."
                    self.cleanup()
                    return
                }
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    Task { @MainActor in
                        guard granted else {
                            self.problem = "الميكروفون مش مسموح للتطبيق. فعّله من إعدادات iOS ← سُفرة."
                            self.cleanup()
                            return
                        }
                        self.begin()
                    }
                }
            }
        }
    }

    /// He pressed the mic again: the sentence is finished, so what was heard is parsed as it stands.
    func stop() {
        finish()
    }

    private func begin() {
        guard let recognizer, recognizer.isAvailable else {
            problem = "السمع العربي مش متاح على الجهاز ده."
            cleanup()
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            self.request = request

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }
            tapped = true
            engine.prepare()
            try engine.start()
            listening = true

            task = recognizer.recognitionTask(with: request) { result, error in
                Task { @MainActor in
                    if let result {
                        let text = result.bestTranscription.formattedString
                        self.heard = text
                        self.onWords?(text)
                        if result.isFinal { self.finish() }
                    }
                    if error != nil { self.finish() }
                }
            }
        } catch {
            problem = "الميكروفون ما اشتغلش. جرّب تاني، أو اكتب الجملة."
            cleanup()
        }
    }

    /// One way out of a listening session: the tap comes off, the session closes, and whatever was
    /// heard is handed over once so the form can parse it.
    private func finish() {
        let text = heard
        // the callback is taken before the teardown nils it, or the parse would never run
        let done = onDone
        cleanup()
        if !text.isEmpty { done?(text) }
    }

    private func cleanup() {
        if engine.isRunning { engine.stop() }
        if tapped {
            engine.inputNode.removeTap(onBus: 0)
            tapped = false
        }
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        onWords = nil
        onDone = nil
        listening = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
