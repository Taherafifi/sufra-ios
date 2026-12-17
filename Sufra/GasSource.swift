import Foundation

/// One source for gas: the cylinder.
///
/// A cylinder bought in المشتريات already leaves the drawer as a paid purchase, and its cost
/// reaches the officers through the shares on the meals it was distributed over.
///
/// There used to be a typed monthly gas figure in الإعدادات as well. It was ignored whenever a
/// cylinder covered the period, so a figure typed into it could read as counted when it was
/// not, and he removed the field. Gas paid with no cylinder is an ordinary expense in the
/// drawer, recorded from المصروف.
///
/// Documents that still carry the old `gas` value are left untouched: the figure is treated as
/// gone. It is never an expense in the drawer and never a share on an officer.
enum GasSource {

    /// The cylinder the mess is drawing from: the first one that is neither finished nor
    /// waiting its turn. Gas on a meal comes out of this one's remaining value.
    static func active(_ doc: BattalionData) -> GasCylinder? {
        doc.gasCylinders.first { !$0.closed && !$0.waiting }
    }

    /// The cylinders bought while another was in use. They keep their whole value and no meal is
    /// charged to them until one is started.
    static func waiting(_ doc: BattalionData) -> [GasCylinder] {
        doc.gasCylinders.filter { !$0.closed && $0.waiting }
    }
}
