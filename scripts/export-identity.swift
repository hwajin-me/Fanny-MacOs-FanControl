// Writes one code signing identity from the keychain to a PKCS#12 file. Unlike
// `security export`, this leaves every other private key alone.
//   swift scripts/export-identity.swift CERTIFICATE_SHA1 OUTPUT.p12 < password
import CryptoKit
import Foundation
import Security

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}
func describe(_ status: OSStatus) -> String {
    SecCopyErrorMessageString(status, nil) as String? ?? "error \(status)"
}

let arguments = CommandLine.arguments
guard arguments.count >= 3, let password = readLine(), !password.isEmpty else {
    fail("Usage: export-identity.swift CERTIFICATE_SHA1 OUTPUT.p12 < password")
}

let query: [String: Any] = [
    kSecClass as String: kSecClassIdentity,
    kSecMatchLimit as String: kSecMatchLimitAll,
    kSecReturnRef as String: true
]
var found: CFTypeRef?
let searchStatus = SecItemCopyMatching(query as CFDictionary, &found)
guard searchStatus == errSecSuccess, let identities = found as? [SecIdentity] else { fail(describe(searchStatus)) }

let identity = identities.first { identity in
    var certificate: SecCertificate?
    guard SecIdentityCopyCertificate(identity, &certificate) == errSecSuccess, let certificate else { return false }
    let hash = Insecure.SHA1.hash(data: SecCertificateCopyData(certificate) as Data)
    return hash.map { String(format: "%02X", $0) }.joined() == arguments[1].uppercased()
}
guard let identity else { fail("The certificate is not in the keychain.") }

var parameters = SecItemImportExportKeyParameters()
parameters.version = UInt32(SEC_KEY_IMPORT_EXPORT_PARAMS_VERSION)
parameters.passphrase = Unmanaged.passRetained(password as NSString)
var exported: CFData?
let exportStatus = SecItemExport(identity, .formatPKCS12, [], &parameters, &exported)
guard exportStatus == errSecSuccess, let exported else { fail(describe(exportStatus)) }
guard FileManager.default.createFile(
    atPath: arguments[2], contents: exported as Data, attributes: [.posixPermissions: 0o600]
) else { fail("Cannot write \(arguments[2])") }
