Feature: Visualizer
  Visualizer mode switching in the TUI music player.

  Scenario: Default visualizer is spectrum
    Given a library with 1 album of 3 tracks
    Then the visualizer mode is spectrum

  # --- Cycling: spectrum → disc → oscilloscope → spectrum ---

  Scenario: Cycle visualizer from spectrum to disc
    Given a library with 1 album of 3 tracks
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
