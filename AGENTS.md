AGENTS.md — Flutter Web Cross-Stitch & Pixel Weaving Chart Designer

1. Project Overview

This project is a Flutter Web application for creating interactive cross-stitch charts and pixel weaving graph designs. Users configure their preferred measurement unit, physical canvas dimensions, single grid box size, and canvas orientation, then design on the grid using a color picker where each box holds a single solid color.

2. Core Domain Principles

2.1 Unit-Based Grid Calculation

Support selectable measurement units for canvas dimensions and single grid box size.

Calculate grid columns and rows dynamically from the configured horizontal length, vertical length, and single grid box size in the active unit.

Handle unit switching cleanly—converting existing physical measurements accurately between supported units or preserving the current grid dimensions as appropriate.

Handle invalid or out-of-range inputs gracefully with clear feedback, and keep fractional unit-to-box conversions consistent across the application.

2.2 Orientation Support

Support multiple canvas orientations (such as Portrait and Landscape).

Switching orientation should adapt the canvas proportions and grid dimensions smoothly while preserving or cleanly adjusting existing artwork.

2.3 Single-Color-Per-Box Rule

Each grid box represents a single stitch or weave unit and must hold only one solid color or remain unpainted.

Avoid multi-color splits, gradients, or layered colors inside a single box; painting a box replaces its current color cleanly.

3. Architecture & Code Guidelines

Separation of Concerns: Keep UI widgets focused on presentation and user interaction, while placing unit conversions, grid math, state updates, and color operations in dedicated state and logic classes.

Clean Structure: Organize the codebase logically into models, state management, UI widgets, and measurement/grid utility helpers.

Flexible Extensibility: Design data models and state logic so new tools, units, palettes, or export options can be added easily without rewriting core grid mechanics.

No Test Directory or Test Cases: Do not create or maintain a `test/` folder or write unit or widget test cases; keep the repository focused solely on the application source code.

4. Rendering & Web UX Guidelines

Efficient Grid Rendering: Render the grid using a performant, scalable approach rather than heavy per-box widget trees so grids stay smooth and responsive in web browsers regardless of chart size.

Craft-Friendly Visuals: Provide clear box borders alongside stronger counting lines at regular intervals to help users read cross-stitch and weaving patterns easily.

Interactive Web Controls:

- Support smooth pointer-based painting and clearing/erasing.
- Support zooming and panning so users can work comfortably on charts of any scale.
- Ensure responsive layouts suited for desktop and web viewports.

5. UI & Feature Guidelines

Measurement, Dimension & Orientation Controls: Provide clear controls for selecting the measurement unit, entering physical dimensions and single box size, and switching orientation.

Color Selection: Include a flexible color picker along with an active/used color palette for quick switching.

Chart Summary: Display live computed grid dimensions and physical dimensions in the active unit so users always know the exact scale of their design.

Consistent & Logical UI Copy: Ensure every user-facing string—including texts, placeholders, labels, titles, subtitles, headings, descriptions, tooltips, option names, settings names, and configuration names—is clear, logical, and uses consistent domain terminology throughout the application.

Theme Support:

- Support dynamic theming (including Light and Dark modes) across the entire application, with a clear theme toggle and/or system theme support.
- Ensure every UI component—panels, toolbars, inputs, buttons, dialogs, color pickers, and text—adapts logically and consistently to the active theme with proper contrast and readability.
- Adapt canvas and grid visuals (unpainted backgrounds, box borders, major counting lines, and selection/hover indicators) so patterns remain crisp, legible, and craft-friendly in every theme without distorting painted stitch colors.

6. Development Workflow & Quality Assurance

Keep code clean, readable, and aligned with standard Flutter and Dart lint practices.

Static Analysis & Zero-Error Standard: Run static analysis regularly and resolve all errors, warnings, and lint issues before considering any change complete. Handle edge cases, null safety, and invalid states defensively so the application runs without runtime exceptions or browser console errors.

Performance & Web Optimization: Minimize unnecessary widget rebuilds, avoid redundant allocations or expensive work during pointer, paint, and scroll events, and keep state updates, grid math, and rendering fast and responsive across charts of any scale.

Verify core interactions—including unit switching, dimension and orientation updates, painting, zooming, color picking, and theme switching—directly in a web browser.
