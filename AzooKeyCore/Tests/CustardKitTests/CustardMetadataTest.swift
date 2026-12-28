@testable import CustardKit
import Testing

struct CustardMetadataTest {
    @Test func decode() {
        do {
            let target = """
            {
                "custard_version": "1.0",
                "display_name": "٩(๑`^´๑)۶",
            }
            """
            #expect(CustardMetadata.quickDecode(target: target) == .init(custard_version: .v1_0, display_name: "٩(๑`^´๑)۶"))
        }
    }

    @Test func encode() {
        do {
            let target = CustardMetadata(custard_version: .v1_0, display_name: "unknown")
            #expect(target.quickEncodeDecode() == target)
        }
        do {
            let target = CustardMetadata(custard_version: .v1_0, display_name: "unhappy")
            #expect(target.quickEncodeDecode() == target)
        }
    }

}
