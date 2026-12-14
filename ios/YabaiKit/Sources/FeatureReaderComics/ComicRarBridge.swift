import CoreModel
import Cunrar
import DataRepository
import Foundation

// UnRAR's ErrHandler is process-wide. Every native session (including test oracles
// through Unrar.swift) takes this lock. Never acquire a cache-root lock inside it.
private let nativeRarLock = AsyncMutex()
@concurrent func withNativeRarSession<T: Sendable>(_ operation: @Sendable () throws -> T) async throws -> T {
  try await nativeRarLock.withLock { try operation() }
}

// All raw UnRAR handles and callback pointers stay within a synchronous session.
struct ComicRarHeader: Sendable { let name: String; let solid: Bool; let directory: Bool }
private struct ComicRarError: Error { let code: Int32 }
private func withRar<T: Sendable>(archiveURL: URL, mode: UInt32,
  _ body: @Sendable (UnsafeMutableRawPointer) throws -> T) async throws -> T {
  try await withNativeRarSession {
    var flags = RAROpenArchiveDataEx()
    flags.OpenMode = mode
    let handle = archiveURL.path.utf8CString.withUnsafeBufferPointer { path in
      flags.ArcName = UnsafeMutablePointer(mutating: path.baseAddress)
      return RAROpenArchiveEx(&flags)
    }
    guard let handle else { throw ComicRarError(code: Int32(flags.OpenResult)) }
    defer { RARCloseArchive(handle) }
    guard flags.OpenResult == 0 else { throw ComicRarError(code: Int32(flags.OpenResult)) }
    return try body(handle)
  }
}
private func readHeader(_ handle: UnsafeMutableRawPointer) throws -> ComicRarHeader? {
  try Task.checkCancellation()
  var header = RARHeaderDataEx()
  let result = RARReadHeaderEx(handle, &header)
  if result == ERAR_END_ARCHIVE { return nil }
  guard result == ERAR_SUCCESS else { throw ComicRarError(code: result) }
  // Match Unrar.Entry.fileName's UTF-8 conversion exactly.
  let name = withUnsafePointer(to: &header.FileName.0) { String(cString: $0) }
  return ComicRarHeader(name: name, solid: header.Flags & UInt32(RHDF_SOLID) != 0,
    directory: header.Flags & UInt32(RHDF_DIRECTORY) != 0)
}
func rarHeaders(archiveURL: URL, matching entryName: String? = nil) async throws -> [ComicRarHeader] {
  // RAR_SKIP only seeks in LIST mode, including on solid archives.
  try await withRar(archiveURL: archiveURL, mode: UInt32(RAR_OM_LIST)) { handle in
    var headers: [ComicRarHeader] = []
    while let header = try readHeader(handle) {
      headers.append(header)
      if let entryName, !header.directory, textEquals(header.name, entryName) { break }
      let result = RARProcessFile(handle, RAR_SKIP, nil, nil)
      guard result == ERAR_SUCCESS else { throw ComicRarError(code: result) }
    }
    return headers
  }
}
// Used only synchronously by the C callback on this same thread; never shared across tasks.
private final class RarOutput {
  var file: FileHandle?
  let bytes = ComicArchiveEntryBuffer()
  var error: (any Error)?
}
private func withRarOutput<T>(_ handle: UnsafeMutableRawPointer,
  _ body: (RarOutput) throws -> T) throws -> T {
  let output = RarOutput()
  let context = Unmanaged.passRetained(output).toOpaque()
  defer { RARSetCallback(handle, nil, 0); Unmanaged<RarOutput>.fromOpaque(context).release() }
  RARSetCallback(handle, { message, userData, p1, p2 in
    guard message == UCM_PROCESSDATA.rawValue else { return 0 }
    guard let pointer = UnsafeRawPointer(bitPattern: userData) else { return -1 }
    let output = Unmanaged<RarOutput>.fromOpaque(pointer).takeUnretainedValue()
    do {
      try Task.checkCancellation()
      if let bytes = UnsafeRawPointer(bitPattern: p1), p2 > 0 {
        let chunk = Data(bytes: bytes, count: p2)
        if let file = output.file { try file.write(contentsOf: chunk) }
        else { try output.bytes.append(chunk) }
      }
      return 0
    } catch { output.error = error; return -1 }
  }, Int(bitPattern: context))
  return try body(output)
}
func extractRarEntry(archiveURL: URL, entryName: String) async throws -> Data? {
  try await withRar(archiveURL: archiveURL, mode: UInt32(RAR_OM_EXTRACT)) { handle in
    while let header = try readHeader(handle) {
      if !header.directory, textEquals(header.name, entryName) {
        return try withRarOutput(handle) { output in
          let result = RARProcessFile(handle, RAR_TEST, nil, nil)
          if let error = output.error { throw error }
          guard result == ERAR_SUCCESS else { throw ComicRarError(code: result) }
          return try output.bytes.finish()
        }
      }
      let result = RARProcessFile(handle, RAR_SKIP, nil, nil)
      guard result == ERAR_SUCCESS else { throw ComicRarError(code: result) }
    }
    return nil
  }
}
func extractSolidRar(archiveURL: URL, directory: URL) async throws {
  try await withRar(archiveURL: archiveURL, mode: UInt32(RAR_OM_EXTRACT)) { handle in
    try withRarOutput(handle) { output in
      while let header = try readHeader(handle) {
        if !header.directory {
          let file = directory.appendingPathComponent(header.name.sha256Hex())
          try Data().write(to: file)
          output.file = try FileHandle(forWritingTo: file)
        }
        defer { try? output.file?.close(); output.file = nil }
        let result = RARProcessFile(handle, header.directory ? RAR_SKIP : RAR_TEST, nil, nil)
        if let error = output.error { throw error }
        guard result == ERAR_SUCCESS else { throw ComicRarError(code: result) }
      }
    }
  }
}
