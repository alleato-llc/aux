Feature: Layout
  Choose which panels are on the screen, and still find something to play.

  Scenario: The first visualizer in the layout is the one to start with
    Given a library with 1 album of 3 tracks
    And the layout is "tracks / disc / player"
    Then the visualizer mode is disc

  Scenario: A layout without a list starts with one to choose from
    Given a library with 2 albums of 3 tracks each
    And the layout is "cover / spectrogram, now playing / progress, volume"
    Then the browser is open
    When I press Enter
    And I press Enter
    Then track 1 is playing
    And the browser is closed

  Scenario: Keys for the list bring it up without moving in it
    Given a library with 2 albums of 3 tracks each
    And the layout is "cover / progress"
    And I am playing track 1
    When I press j
    Then the browser is open
    And the selected track index is 0
    When I press Escape
    Then the browser is closed

  Scenario: Search from a layout without a list
    Given a library with 2 albums of 3 tracks each
    And the layout is "cover / progress"
    And I am playing track 1
    When I press /
    Then the browser is open
    And search mode is active

  Scenario: A layout with a list needs no browser
    Given a library with 2 albums of 3 tracks each
    And the layout is "library, tracks / player"
    And I am playing track 1
    When I press j
    Then the browser is closed
    And the selected track index is 1
