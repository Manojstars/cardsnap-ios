import XCTest
@testable import CardSnap

final class CardParserTests: XCTestCase {

    private func line(_ text: String, height: Double = 0.04, y: Double = 0.5, confidence: Double = 0.95) -> OCRLine {
        OCRLine(text: text, height: height, y: y, confidence: confidence)
    }

    func testIndianCard() {
        let card = CardParser.parse(lines: [
            line("Priya Sharma", height: 0.09, y: 0.82),
            line("Senior Sales Manager", y: 0.74),
            line("BrightPath Technologies Pvt Ltd", height: 0.05, y: 0.66),
            line("+91 98200 12345", y: 0.40),
            line("priya.sharma@brightpath.in", y: 0.33),
            line("www.brightpath.in", y: 0.26),
            line("14 MG Road, Bengaluru 560001", y: 0.18)
        ])
        XCTAssertEqual(card.firstName, "Priya")
        XCTAssertEqual(card.lastName, "Sharma")
        XCTAssertEqual(card.jobTitle, "Senior Sales Manager")
        XCTAssertEqual(card.company, "BrightPath Technologies Pvt Ltd")
        XCTAssertEqual(card.phones, ["+919820012345"])
        XCTAssertEqual(card.emails, ["priya.sharma@brightpath.in"])
        XCTAssertTrue(card.websites.contains("www.brightpath.in"))
        XCTAssertTrue(card.address.contains("Bengaluru"))
        XCTAssertTrue(card.isSaveable)
    }

    func testTenDigitMobileGetsCountryCode() {
        XCTAssertEqual(CardParser.normalizePhone("9820012345"), "+91 9820012345")
        XCTAssertEqual(CardParser.normalizePhone("09820012345"), "+91 9820012345")
        XCTAssertEqual(CardParser.normalizePhone("+1 (415) 555-0132"), "+14155550132")
    }

    func testPhoneKeyUsesLastTenDigits() {
        XCTAssertEqual(CardParser.phoneKey("+91 98200 12345"), "9820012345")
        XCTAssertEqual(CardParser.phoneKey("09820012345"), "9820012345")
    }

    func testCompanyDerivedFromEmailDomain() {
        let card = CardParser.parse(lines: [
            line("Arjun Mehta", height: 0.09, y: 0.8),
            line("arjun@finlytics.com", y: 0.4),
            line("98110 22334", y: 0.3)
        ])
        XCTAssertEqual(card.company, "Finlytics")
        XCTAssertEqual(card.confidence["company"], .low)
    }

    func testFreeMailDoesNotBecomeCompany() {
        let card = CardParser.parse(lines: [
            line("Sara Thomas", height: 0.09, y: 0.8),
            line("sara.thomas@gmail.com", y: 0.4)
        ])
        XCTAssertNotEqual(card.company.lowercased(), "gmail")
    }

    func testGSTINDetected() {
        let card = CardParser.parse(lines: [
            line("Ravi Kumar", height: 0.09, y: 0.8),
            line("GSTIN: 29ABCDE1234F1Z5", y: 0.3),
            line("ravi@ravitraders.in", y: 0.25)
        ])
        XCTAssertEqual(card.gstin, "29ABCDE1234F1Z5")
    }

    func testVCardQR() {
        let payload = """
        BEGIN:VCARD
        VERSION:3.0
        N:Sharma;Priya;;;
        FN:Priya Sharma
        TITLE:Senior Sales Manager
        ORG:BrightPath Technologies
        TEL;TYPE=CELL:+919820012345
        EMAIL:priya.sharma@brightpath.in
        END:VCARD
        """
        let card = CardParser.parseVCard(payload)
        XCTAssertEqual(card?.firstName, "Priya")
        XCTAssertEqual(card?.lastName, "Sharma")
        XCTAssertEqual(card?.phones, ["+919820012345"])
        XCTAssertEqual(card?.confidence["phone"], .high)
    }

    func testGarbageCardIsNotSaveable() {
        let card = CardParser.parse(lines: [line("### $$$", y: 0.5), line("2026", y: 0.4)])
        XCTAssertFalse(card.isSaveable)
    }

    func testCSVExportEscapesCommas() {
        var card = ParsedCard()
        card.firstName = "Priya"; card.lastName = "Sharma"
        card.company = "BrightPath, Inc."
        card.emails = ["priya@brightpath.in"]
        let csv = ExportService.csv(for: [card])
        XCTAssertTrue(csv.contains("\"BrightPath, Inc.\""))
        XCTAssertTrue(csv.hasPrefix("First Name,Last Name"))
    }
}
