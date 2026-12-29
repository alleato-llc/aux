Feature: Visualizer
  Visualizer mode switching in the TUI music player.

  Scenario: Default visualizer is spectrogram
    Given a library with 1 album of 3 tracks
    Then the visualizer mode is spectrogram

  # --- Cycling: spectrogram → disc → oscilloscope → spectrum → spectrogram ---

  Scenario: Cycle visualizer from spectrum to spectrogram
    Given a library with 1 album of 3 tracks
    And the visualizer is set to spectrum
    When I press v
    Then the visualizer mode is spectrogram

  Scenario: Cycle visualizer from spectrogram to disc
    Given a library with 1 album of 3 tracks
    And the visualizer is set to spectrogram
    When I press v
    Then the visualizer mode is disc

  Scenario: Cycle visualizer from disc to oscilloscope
    Given a library with 1 album of 3 tracks
    And the visualizer is set to disc
    When I press v
    Then the visualizer mode is oscilloscope

  Scenario: Cycle visualizer from oscilloscope back to spectrum
    Given a library with 1 album of 3 tracks
    And the visualizer is set to oscilloscope
    When I press v
    Then the visualizer mode is spectrum

  # --- Full window ---

  Scenario: Give the visualizer the whole window and take it back
    Given a library with 1 album of 3 tracks
    When I press f
    Then the visualizer fills the window
    When I press Escape
    Then the visualizer is in its panel

  Scenario: Keys for the lists do nothing while they are hidden
    Given a library with 1 album of 3 tracks
    And I am focused on the track list
    When I press f
    And I press j
    And I press Enter
    Then the selected track index is 0
    And nothing is playing
