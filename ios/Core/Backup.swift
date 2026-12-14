import Foundation

#if canImport(CryptoKit)
  import CryptoKit
#elseif canImport(Crypto)
  import Crypto
#endif

#if canImport(CryptoKit) || canImport(Crypto)
  enum Backup {
    private static let header = Data("Giorno-v1".utf8)

    static func seal(_ journal: Journal) throws -> (bytes: Data, code: String) {
      let key = SymmetricKey(size: .bits256)
      let code = key.withUnsafeBytes { Data($0).base64EncodedString() }
      let box = try AES.GCM.seal(journal.encoded(), using: key, authenticating: header)
      guard let combined = box.combined else { throw JournalError.invalid }
      return (header + combined, code)
    }

    static func open(_ bytes: Data, code: String) throws -> Journal {
      guard bytes.count <= Journal.limit + 128, bytes.starts(with: header),
        let raw = Data(base64Encoded: code.trimmingCharacters(in: .whitespacesAndNewlines)),
        raw.count == 32
      else { throw JournalError.invalid }
      let box = try AES.GCM.SealedBox(combined: bytes.dropFirst(header.count))
      return try Journal.decode(
        AES.GCM.open(box, using: SymmetricKey(data: raw), authenticating: header))
    }
  }
#endif
