// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import FirebaseFirestore
import FlutterMacOS
import XCTest

@testable import cloud_firestore

private final class CountingWriter: FirestoreMessagesPigeonCodecWriter {
  private(set) var calls = 0

  override func writeValue(_ value: Any) {
    calls += 1
    super.writeValue(value)
  }
}

final class SnapshotWriterTests: XCTestCase {
  private let metadata = InternalSnapshotMetadata(hasPendingWrites: false, isFromCache: true)

  func testNestedFieldsDoNotReenterThePigeonWriter() {
    // Count dispatches instead of asserting a machine-dependent time budget.
    func calls(for data: [String?: Any?]) -> Int {
      let writer = CountingWriter(data: NSMutableData())
      writer.writeValue(InternalDocumentSnapshot(path: "items/a", data: data, metadata: metadata))
      return writer.calls
    }

    let fields: [String: Any] = [
      "name": "é", "count": 42, "flag": true, "score": 0.5,
      "missing": NSNull(), "created": Timestamp(seconds: 123, nanoseconds: 456),
    ]
    XCTAssertEqual(calls(for: ["nested": fields]), calls(for: [:]))
  }

  func testQueryRoundTripPreservesDocumentsChangesAndMetadata() throws {
    let codec = FlutterStandardMethodCodec(readerWriter: FirestoreMessagesPigeonCodecReaderWriter())
    let timestamp = Timestamp(seconds: 123, nanoseconds: 456)
    let fields: [String: Any] = [
      "created": timestamp, "name": "🍎", "values": [1, NSNull(), true] as [Any],
      "point": GeoPoint(latitude: 12.5, longitude: -23.25),
    ]
    let doc = InternalDocumentSnapshot(
      path: "items/a", data: ["nested": fields, "limit": Int64.max], metadata: metadata)
    let missing = InternalDocumentSnapshot(path: "items/b", data: nil, metadata: metadata)
    let snapshot = InternalQuerySnapshot(
      documents: [doc],
      documentChanges: [
        InternalDocumentChange(type: .added, document: doc, oldIndex: -1, newIndex: 0),
        InternalDocumentChange(type: .removed, document: missing, oldIndex: 0, newIndex: -1),
      ],
      metadata: metadata)
    let encoded = codec.encodeSuccessEnvelope(snapshot)
    let decoded = try XCTUnwrap(codec.decodeEnvelope(encoded) as? InternalQuerySnapshot)
    XCTAssertEqual(decoded, snapshot)
  }

  func testNestedNonFiniteNumbersKeepFirestoreTags() {
    let cases: [(Double, FirestoreDataType)] = [
      (.nan, .nan), (.infinity, .infinity), (-.infinity, .negativeInfinity),
    ]
    for (number, tag) in cases {
      let data = NSMutableData()
      let writer = FirestoreMessagesPigeonCodecWriter(data: data)
      // A single key keeps the encoded number at the end regardless of map order.
      writer.writeValue(["nested": ["value": number]])
      XCTAssertEqual((data as Data).last, tag.rawValue)
    }
  }
}
