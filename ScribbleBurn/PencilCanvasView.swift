//
//  PencilCanvasView.swift
//  ScribbleBurn
//
//  A thin SwiftUI wrapper around PKCanvasView so SwiftUI can drive PencilKit.
//  Supports Apple Pencil AND finger drawing. Owns no animation of its own —
//  the parent applies mode-specific exit effects (opacity / blur / offset / scale)
//  and then clears the bound drawing.
//

import SwiftUI
import PencilKit

struct PencilCanvasView: UIViewRepresentable {
    /// Bound to the parent so the parent can clear the drawing after a burn.
    @Binding var drawing: PKDrawing

    /// When true, touches draw. When false, the drawing gesture is disabled so
    /// drags scroll the page instead — this is what lets longer entries be
    /// scrolled through with a finger.
    var isWriting: Bool = true

    // Drives the pen color so ink stays legible in both light and night modes.
    @Environment(\.colorScheme) private var colorScheme

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = GrowingCanvasView()

        // Configure before assigning the delegate so the initial drawing assignment
        // doesn't echo back through canvasViewDrawingDidChange.
        canvas.drawingPolicy = .anyInput
        canvas.tool = PKInkingTool(.pen, color: UIColor(Theme.ink), width: 4)
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        // Vertical scrolling lets the page extend past the visible card so longer
        // writing can keep going. Horizontal stays pinned to the card width.
        canvas.alwaysBounceVertical = true
        canvas.alwaysBounceHorizontal = false
        canvas.showsVerticalScrollIndicator = true
        canvas.showsHorizontalScrollIndicator = false
        canvas.minimumZoomScale = 1
        canvas.maximumZoomScale = 1
        canvas.drawing = drawing

        canvas.delegate = context.coordinator
        return canvas
    }

    func updateUIView(_ uiView: PKCanvasView, context: Context) {
        // Keep the coordinator's reference fresh, but never write to @State here.
        context.coordinator.parent = self

        // Toggle drawing vs. scrolling. With the drawing gesture off, the
        // canvas's own pan gesture takes over and finger drags scroll the page.
        uiView.drawingGestureRecognizer.isEnabled = isWriting

        // Keep the pen color matched to the active appearance so ink reads as
        // warm parchment at night and soft near-black by day. Existing strokes
        // keep their baked color; only newly drawn ink uses the resolved tone.
        let style: UIUserInterfaceStyle = colorScheme == .dark ? .dark : .light
        let penColor = UIColor(Theme.ink).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
        if (uiView.tool as? PKInkingTool)?.color != penColor {
            uiView.tool = PKInkingTool(.pen, color: penColor, width: 4)
        }

        // Only push into PencilKit when the bound drawing actually differs —
        // and guard the delegate so its synchronous callback doesn't write back
        // into @State during this view update.
        if uiView.drawing != drawing {
            context.coordinator.isApplyingProgrammaticUpdate = true
            uiView.drawing = drawing
            context.coordinator.isApplyingProgrammaticUpdate = false

            // When the page is cleared (e.g. after a burn), spring back to the
            // top so the next rumination starts on a fresh, scrolled-up page.
            if drawing.bounds.isNull || drawing.bounds.isEmpty {
                uiView.setContentOffset(.zero, animated: false)
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: PencilCanvasView
        /// True while updateUIView is pushing a new drawing into PKCanvasView.
        /// We use it to ignore the delegate echo that would otherwise mutate
        /// SwiftUI state from inside the view-update pass.
        var isApplyingProgrammaticUpdate = false

        init(_ parent: PencilCanvasView) {
            self.parent = parent
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            // Ignore callbacks triggered by our own programmatic drawing assignment.
            guard !isApplyingProgrammaticUpdate else { return }

            // Grow the scrollable page if the writing is approaching the bottom.
            canvasView.setNeedsLayout()

            // User-input changes: write back outside the current call stack so we
            // never mutate SwiftUI state while another view update may be in flight.
            let newDrawing = canvasView.drawing
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if self.parent.drawing != newDrawing {
                    self.parent.drawing = newDrawing
                }
            }
        }
    }
}

// MARK: - Growing canvas

/// A PKCanvasView (itself a UIScrollView) whose scrollable content height grows
/// as the writing extends downward, so the user can scroll past the visible
/// card and keep writing longer entries. Width stays pinned to the visible
/// width so there's never any horizontal scroll.
final class GrowingCanvasView: PKCanvasView {
    /// Writable breathing room kept below the lowest stroke — there's always
    /// at least this much blank page to keep going into.
    private let trailingSpace: CGFloat = 320

    override func layoutSubviews() {
        super.layoutSubviews()

        let width = bounds.width
        guard width > 0 else { return }

        let drawingBottom = drawing.bounds.isNull ? 0 : drawing.bounds.maxY
        let height = max(bounds.height, drawingBottom + trailingSpace)
        let target = CGSize(width: width, height: height)

        // Guard against re-triggering layout in a loop; only assign on change.
        if contentSize != target {
            contentSize = target
        }
    }
}
