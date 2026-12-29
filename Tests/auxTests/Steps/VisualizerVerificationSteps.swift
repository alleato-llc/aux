import AuxLib
import PickleKit
import Testing

/// Then steps for visualizer verification.
struct VisualizerVerificationSteps: StepDefinitions {
    init() {}

    /// Then the visualizer mode is spectrum
    let thenVisualizerSpectrum = StepDefinition.then(
        #"the visualizer mode is spectrum"#
    ) { _ in
        let state = AuxTestContext.shared.ensureState()
        #expect(state.visualizerMode == .spectrum,
            "Expected spectrum mode, got \(state.visualizerMode)")
    }

    /// Then the visualizer mode is oscilloscope
    let thenVisualizerOscilloscope = StepDefinition.then(
        #"the visualizer mode is oscilloscope"#
    ) { _ in
        let state = AuxTestContext.shared.ensureState()
        #expect(state.visualizerMode == .oscilloscope,
            "Expected oscilloscope mode, got \(state.visualizerMode)")
    }

    /// Then the visualizer mode is disc
    let thenVisualizerDisc = StepDefinition.then(
        #"the visualizer mode is disc"#
    ) { _ in
        let state = AuxTestContext.shared.ensureState()
        #expect(state.visualizerMode == .disc,
            "Expected disc mode, got \(state.visualizerMode)")
    }

    /// Then the visualizer mode is spectrogram
    let thenVisualizerSpectrogram = StepDefinition.then(
        #"the visualizer mode is spectrogram"#
    ) { _ in
        let state = AuxTestContext.shared.ensureState()
        #expect(state.visualizerMode == .spectrogram)
    }

    /// Then the visualizer fills the window
    let thenVisualizerExpanded = StepDefinition.then(
        #"the visualizer fills the window"#
    ) { _ in
        #expect(AuxTestContext.shared.ensureState().isVisualizerExpanded)
    }

    /// Then the visualizer is in its panel
    let thenVisualizerInPanel = StepDefinition.then(
        #"the visualizer is in its panel"#
    ) { _ in
        #expect(!AuxTestContext.shared.ensureState().isVisualizerExpanded)
    }
}
