//
//  RoomCode.swift
//  globiq
//
//  Created by Andreas Lidzba on 09.01.26.
//



// Services/RoomCode.swift
import Foundation
import CryptoKit

/// Generate a 6-char room code (A–Z, 2–7; avoids ambiguous chars).
public func makeRoomCode() -> String {
    let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ")
    return String((0..<6).map { _ in alphabet.randomElement()! })
}

/// Sanitize user input and validate length.
public func normalizeRoomCode(_ raw: String) -> String? {
    let allowed = CharacterSet(charactersIn: "ABCDEFGHJKLMNPQRSTUVWXYZ")
    let upper = raw.uppercased().filter { String($0).rangeOfCharacter(from: allowed) != nil }
    guard upper.count == 6 else { return nil }
    return upper
}

/// Derive a UInt32 playerGroup from a room code (stable across devices).
public func playerGroup(from code: String) -> UInt32 {
    let digest = SHA256.hash(data: Data(code.utf8))
    let v = digest.withUnsafeBytes { $0.load(as: UInt32.self) }
    return v & 0x7FFF_FFFF // keep positive
}

/// Optional queue name (iOS 16+) to further isolate the matchmaking queue.
public func queueName(from code: String) -> String { "globiq-\(code.uppercased())" }

/// Deterministic game seed from the code (use for location/shuffle parity).
public func deterministicSeed(from code: String) -> UInt64 {
    UInt64(playerGroup(from: code))
}
