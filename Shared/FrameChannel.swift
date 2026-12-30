import Foundation

/// Sends and receives whole frames over a pair of streams, such as those of a Bluetooth L2CAP channel.
/// Use it from the main thread only.
public final class FrameChannel: NSObject, StreamDelegate {
    public var onFrame: (Data) -> Void = { _ in }
    /// Called once, when the channel can no longer be used.
    public var onClose: () -> Void = {}

    private let input: InputStream
    private let output: OutputStream
    private var reader = FrameReader()
    private var waiting = Data()
    private var open = true
    /// Keeps the owner of the streams alive, because closing it would end them.
    private let owner: AnyObject?

    public init(input: InputStream, output: OutputStream, owner: AnyObject? = nil) {
        self.input = input; self.output = output; self.owner = owner
        super.init()
        for stream in [input, output] as [Stream] {
            stream.delegate = self
            stream.schedule(in: .main, forMode: .common)
            stream.open()
        }
    }

    public func send(_ body: Data) {
        waiting.append(Wire.frame(body))
        write()
    }

    public func close() {
        guard open else { return }
        open = false
        for stream in [input, output] as [Stream] {
            stream.delegate = nil
            stream.close()
            stream.remove(from: .main, forMode: .common)
        }
        onClose()
    }

    public func stream(_ stream: Stream, handle event: Stream.Event) {
        switch event {
        case .hasBytesAvailable: read()
        case .hasSpaceAvailable: write()
        case .errorOccurred, .endEncountered: close()
        default: break
        }
    }

    private func read() {
        var chunk = [UInt8](repeating: 0, count: 65_536)
        while open, input.hasBytesAvailable {
            let count = input.read(&chunk, maxLength: chunk.count)
            guard count > 0 else { if count < 0 { close() }; return }
            do {
                for frame in try reader.add(Data(chunk[0..<count])) where open { onFrame(frame) }
            } catch { close() }
        }
    }

    private func write() {
        while open, !waiting.isEmpty, output.hasSpaceAvailable {
            let part = [UInt8](waiting.prefix(16_384))
            let count = output.write(part, maxLength: part.count)
            guard count > 0 else { if count < 0 { close() }; return }
            waiting = Data(waiting.dropFirst(count))
        }
    }
}
