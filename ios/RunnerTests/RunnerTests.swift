import Foundation
import Testing

@testable import Runner

struct RunnerTests {

  @Test func excludesModelDirectoryFromBackup() throws {
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }

    try DeviceStorage.excludeFromBackup(directory.path)

    let values = try URL(fileURLWithPath: directory.path)
      .resourceValues(forKeys: [.isExcludedFromBackupKey])
    #expect(values.isExcludedFromBackup == true)
  }

}
