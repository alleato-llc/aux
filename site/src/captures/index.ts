export interface Capture {
  columns: number;
  /** Milliseconds between frames. */
  every: number;
  /** The first frame, a piece of HTML for each line. */
  screen: string[];
  /** For each frame, the lines that differ from the one before. Empty if it is still. */
  changes: Record<string, string>[];
}

const files = import.meta.glob<Capture>("./*.json", { import: "default", eager: true });

/** Every picture in this folder, by its file's name. */
export const captures: Record<string, Capture> = Object.fromEntries(
  Object.entries(files).map(([path, capture]) => [path.slice(2, -5), capture]),
);
