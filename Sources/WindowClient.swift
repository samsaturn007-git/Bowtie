import Foundation

/// One short-lived command at a time on a persistent, private pipe.
/// The client holds no accessibility objects and exits on stdin EOF.
final class WindowClient {
    private let process: Process
    private let input = Pipe()
    private let output = Pipe()
    var isRunning: Bool { process.isRunning }

    init(executable: URL = Engine.helper) throws {
        process = Engine.process(["send-cmd", "bowtie", "stream"])
        process.executableURL = executable
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        try process.run()
    }

    func close() {
        try? input.fileHandleForWriting.close()
        if process.isRunning { process.terminate() }
    }

    deinit { close() }

    func request(_ parts: [String]) throws -> Data {
        var data = try JSONEncoder().encode(parts)
        data.append(10)
        let deadline = DispatchWorkItem { [weak self] in
            if let self, self.process.isRunning { self.process.terminate() }
        }
        DispatchQueue.global().asyncAfter(deadline: .now()+4, execute: deadline)
        defer { deadline.cancel() }
        try input.fileHandleForWriting.write(contentsOf:data)
        var response = Data()
        repeat {
            let part = output.fileHandleForReading.availableData
            guard !part.isEmpty else { throw Failure("Window engine disconnected. Try the action again.") }
            response.append(part)
            guard response.count <= 16_777_216 else { throw Failure("Unexpected window response size.") }
        } while response.last != 10
        struct Reply: Decodable { let error: String? }
        if let error = try JSONDecoder().decode(Reply.self, from:response).error { throw Failure(error) }
        return response
    }
}
