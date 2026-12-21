import Darwin
import Testing
@testable import MacPulse

@Suite("SystemMemoryReader")
struct SystemMemoryReaderTests {
    @Test("RAM đã dùng = App (active+inactive+speculative−purgeable) + Wired + Compressor")
    func usedBytesFormula() {
        var stats = vm_statistics64_data_t()
        stats.active_count = 100
        stats.inactive_count = 50
        stats.speculative_count = 10
        stats.purgeable_count = 20
        stats.wire_count = 30
        stats.compressor_page_count = 40

        #expect(SystemMemoryReader.usedBytes(from: stats, pageSize: 16_384) == 210 * 16_384)
    }

    @Test("Purgeable lớn hơn App Memory thì bão hoà ở 0 phần App, không âm")
    func purgeableSaturatesAtZero() {
        var stats = vm_statistics64_data_t()
        stats.active_count = 10
        stats.purgeable_count = 999
        stats.wire_count = 5
        stats.compressor_page_count = 7

        #expect(SystemMemoryReader.usedBytes(from: stats, pageSize: 4096) == 12 * 4096)
    }

    @Test("Page size 0 không tính tràn và trả nil")
    func invalidPageSizeIsNil() {
        let stats = vm_statistics64_data_t()
        #expect(SystemMemoryReader.usedBytes(from: stats, pageSize: 0) == nil)
    }
}
