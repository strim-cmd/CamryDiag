import Foundation

protocol VehicleProfileStoring: Sendable {
    func load() throws -> VehicleProfile?
    func save(_ profile: VehicleProfile) throws
    func delete() throws
}
