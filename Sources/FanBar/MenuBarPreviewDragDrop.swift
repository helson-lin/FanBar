import SwiftUI
import UniformTypeIdentifiers

/// VoiceOver traits for a selectable preview reading or the menu bar defaults slot.
struct MenuBarPreviewInteractiveAccessibility: ViewModifier {
    let isInteractive: Bool
    let label: String
    let isSelected: Bool
    let action: () -> Void

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityAddTraits(traits)
            .accessibilityAction {
                guard isInteractive else { return }
                action()
            }
            .accessibilityHidden(!isInteractive)
    }

    private var traits: AccessibilityTraits {
        guard isInteractive else { return [] }
        return isSelected ? [.isButton, .isSelected] : .isButton
    }
}

struct ReadingDragModifier: ViewModifier {
    let isInteractive: Bool
    let resource: MenuBarResource
    @Binding var dragging: MenuBarResource?

    func body(content: Content) -> some View {
        if isInteractive {
            content.onDrag {
                let started = resource
                dragging = started
                DragSessionCleanup.scheduleReset(
                    isStillCurrent: { dragging == started },
                    clear: { dragging = nil }
                )
                return SettingsDragPayload.itemProvider(
                    for: started,
                    prefix: SettingsDragPayload.menuBarPrefix
                )
            }
        } else {
            content
        }
    }
}

struct ColumnDropModifier: ViewModifier {
    let isInteractive: Bool
    let column: MenuBarResourceColumn
    let columnIndex: Int
    @Binding var dragging: MenuBarResource?
    @Binding var dropTarget: MenuBarPreviewDropTarget?
    let onDropResource: ((MenuBarResource, MenuBarResourceLayout.DropDestination) -> Void)?

    func body(content: Content) -> some View {
        if isInteractive {
            content.background(
                GeometryReader { proxy in
                    Color.clear
                        .contentShape(Rectangle())
                        .onDrop(
                            of: [UTType.plainText],
                            delegate: MenuBarColumnDropDelegate(
                                size: proxy.size,
                                column: column,
                                columnIndex: columnIndex,
                                dragging: $dragging,
                                dropTarget: $dropTarget,
                                onDropResource: onDropResource
                            )
                        )
                }
            )
        } else {
            content
        }
    }
}

private struct MenuBarColumnDropDelegate: DropDelegate {
    let size: CGSize
    let column: MenuBarResourceColumn
    let columnIndex: Int
    @Binding var dragging: MenuBarResource?
    @Binding var dropTarget: MenuBarPreviewDropTarget?
    let onDropResource: ((MenuBarResource, MenuBarResourceLayout.DropDestination) -> Void)?

    func validateDrop(info: DropInfo) -> Bool {
        dragging != nil || info.hasItemsConforming(to: [UTType.plainText])
    }

    func dropExited(info _: DropInfo) {
        if dropTarget?.columnIndex == columnIndex {
            dropTarget = nil
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        guard let dragged = dragging else { return DropProposal(operation: .move) }
        if let dest = MenuBarLayoutDragGeometry.destination(
            location: info.location,
            in: size,
            targetColumn: column,
            targetIndex: columnIndex,
            dragged: dragged
        ) {
            dropTarget = MenuBarPreviewDropTarget(columnIndex: columnIndex, destination: dest)
        } else {
            dropTarget = nil
        }
        return DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        let location = info.location
        if let dragged = dragging {
            defer {
                dragging = nil
                dropTarget = nil
            }
            guard let dest = MenuBarLayoutDragGeometry.destination(
                location: location,
                in: size,
                targetColumn: column,
                targetIndex: columnIndex,
                dragged: dragged
            ) else { return false }
            onDropResource?(dragged, dest)
            return true
        }
        let targetColumn = column
        let targetIndex = columnIndex
        let targetSize = size
        let dropHandler = onDropResource
        return SettingsDragPayload.load(
            from: info.itemProviders(for: [UTType.plainText]),
            prefix: SettingsDragPayload.menuBarPrefix,
            as: MenuBarResource.self
        ) { loaded in
            dragging = nil
            dropTarget = nil
            guard let loaded,
                  let dest = MenuBarLayoutDragGeometry.destination(
                      location: location,
                      in: targetSize,
                      targetColumn: targetColumn,
                      targetIndex: targetIndex,
                      dragged: loaded
                  ) else { return }
            dropHandler?(loaded, dest)
        }
    }
}

struct StripBackgroundDropModifier: ViewModifier {
    let isInteractive: Bool
    let columnCount: Int
    @Binding var isTargeted: Bool
    @Binding var dragging: MenuBarResource?
    @Binding var dropTarget: MenuBarPreviewDropTarget?
    let onDropResource: ((MenuBarResource, MenuBarResourceLayout.DropDestination) -> Void)?

    func body(content: Content) -> some View {
        if isInteractive {
            content.onDrop(
                of: [UTType.plainText],
                delegate: MenuBarStripDropDelegate(
                    columnCount: columnCount,
                    isTargeted: $isTargeted,
                    dragging: $dragging,
                    dropTarget: $dropTarget,
                    onDropResource: onDropResource
                )
            )
        } else {
            content
        }
    }
}

private struct MenuBarStripDropDelegate: DropDelegate {
    let columnCount: Int
    @Binding var isTargeted: Bool
    @Binding var dragging: MenuBarResource?
    @Binding var dropTarget: MenuBarPreviewDropTarget?
    let onDropResource: ((MenuBarResource, MenuBarResourceLayout.DropDestination) -> Void)?

    func validateDrop(info: DropInfo) -> Bool {
        dragging != nil || info.hasItemsConforming(to: [UTType.plainText])
    }

    func dropEntered(info _: DropInfo) {
        isTargeted = true
        dropTarget = nil
    }

    func dropUpdated(info _: DropInfo) -> DropProposal? {
        isTargeted = true
        dropTarget = nil
        return DropProposal(operation: .move)
    }

    func dropExited(info _: DropInfo) {
        isTargeted = false
    }

    func performDrop(info: DropInfo) -> Bool {
        isTargeted = false
        if let dragged = dragging {
            dragging = nil
            dropTarget = nil
            onDropResource?(dragged, .before(columnIndex: columnCount))
            return true
        }
        let targetIndex = columnCount
        let dropHandler = onDropResource
        return SettingsDragPayload.load(
            from: info.itemProviders(for: [UTType.plainText]),
            prefix: SettingsDragPayload.menuBarPrefix,
            as: MenuBarResource.self
        ) { loaded in
            dragging = nil
            dropTarget = nil
            guard let loaded else { return }
            dropHandler?(loaded, .before(columnIndex: targetIndex))
        }
    }
}
